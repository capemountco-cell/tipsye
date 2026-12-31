import Foundation

/// A planning estimate of US tax owed on tips. Not tax advice.
public struct TaxEstimator {
    public static let payrollRate = 0.0765
    public static let deductionCapCents = 2_500_000
    public static let deductionYears = 2025...2028

    public var prefs: Preferences
    public var cal: EarningsCalendar
    public init(prefs: Preferences, calendar: EarningsCalendar) {
        self.prefs = prefs
        cal = calendar
    }
    public init(prefs: Preferences, calendar: Calendar = .current) {
        self.prefs = prefs
        cal = EarningsCalendar(prefs, calendar: calendar)
    }

    public struct Summary: Equatable {
        public var totals = Totals()
        public var estimatedTaxCents = 0
        public var taxableCents: Int { max(0, totals.netCents) }
        public var undeclaredCashCents: Int { totals.cashCents - totals.declaredCashCents }
    }

    public func summary(_ all: [Shift], in range: DateInterval) -> Summary {
        let inside = cal.shifts(all, in: range)
        return Summary(totals: Totals(inside), estimatedTaxCents: tax(all, in: range))
    }

    /// The deduction is an annual cap, so a period's tax is the year-to-date tax at its end
    /// minus the year-to-date tax at its start. Periods therefore always add up to the year.
    private func tax(_ all: [Shift], in range: DateInterval) -> Int {
        var total = 0
        var cursor = range.start
        while cursor < range.end {
            let year = cal.period(.year, containing: cursor)
            let end = min(year.end, range.end)
            total += yearToDate(all, year: year, before: end) - yearToDate(all, year: year, before: cursor)
            cursor = end
        }
        return max(0, total)
    }

    private func yearToDate(_ all: [Shift], year: DateInterval, before end: Date) -> Int {
        guard end > year.start else { return 0 }
        let t = Totals(cal.shifts(all, in: DateInterval(start: year.start, end: end)))
        let taxable = max(0, t.netCents)
        var incomeBase = taxable
        if prefs.applyTipsDeduction && Self.deductionYears.contains(cal.calendar.component(.year, from: year.start)) {
            let reported = max(0, t.cardCents + t.declaredCashCents - t.tipOutCents)
            incomeBase = max(0, taxable - min(reported, Self.deductionCapCents))
        }
        let payroll = prefs.includePayrollTax ? Double(taxable) * Self.payrollRate : 0
        return Int((Double(incomeBase) * prefs.incomeTaxPercent / 100 + payroll).rounded())
    }
}

public enum CSVExport {
    public static func shifts(_ all: [Shift], workplaces: [Workplace], calendar: Calendar = .current) -> String {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        let names = Dictionary(workplaces.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
        var rows = ["Started,Workplace,Hours,Cash tips,Card tips,Tip-outs,Net,Cash declared,Per hour,Notes"]
        for s in all.sorted(by: { $0.startedAt < $1.startedAt }) {
            rows.append([
                f.string(from: s.startedAt), field(s.workplaceId.flatMap { names[$0] } ?? ""),
                String(format: "%.2f", Double(s.minutes) / 60), Money.plain(s.cashCents), Money.plain(s.cardCents),
                Money.plain(s.tipOutCents), Money.plain(s.netCents), Money.plain(s.declaredCashCents),
                s.hourlyCents.map(Money.plain) ?? "", field(s.notes),
            ].joined(separator: ","))
        }
        return rows.joined(separator: "\r\n") + "\r\n"
    }

    /// Quotes when needed and defuses text a spreadsheet would run as a formula.
    private static func field(_ raw: String) -> String {
        var s = raw
        if let first = s.first, "=+-@\t".contains(first) { s = "'" + s }
        guard s.contains(where: { ",\"\n\r".contains($0) || $0.isNewline }) else { return s }
        return "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
