import Foundation

public struct Totals: Equatable {
    public var cashCents = 0, cardCents = 0, tipOutCents = 0, minutes = 0, shifts = 0
    public var declaredCashCents = 0
    private var timedNetCents = 0
    public init() {}
    public init<S: Sequence>(_ shifts: S) where S.Element == Shift { for s in shifts { add(s) } }

    public mutating func add(_ s: Shift) {
        cashCents += s.cashCents
        cardCents += s.cardCents
        tipOutCents += s.tipOutCents
        declaredCashCents += s.declaredCashCents
        minutes += s.minutes
        shifts += 1
        if s.minutes > 0 { timedNetCents += s.netCents }
    }
    public var tipsCents: Int { cashCents + cardCents }
    public var netCents: Int { tipsCents - tipOutCents }
    public var hourlyCents: Int? { Rate.hourly(cents: timedNetCents, minutes: minutes) }
}

public enum PeriodKind: String, CaseIterable, Identifiable, Sendable {
    case week, month, year
    public var id: String { rawValue }
    public var title: String { rawValue.capitalized }
}

/// Calendar maths with a "night" that rolls over at 4 AM rather than midnight.
public struct EarningsCalendar {
    public let calendar: Calendar
    public let dayStartHour: Int
    /// Calendar maths is slow next to a lookup, and every screen asks about the same shifts again and again.
    private final class Cache { var nights: [Date: Date] = [:] }
    private let cache = Cache()

    public init(_ prefs: Preferences = Preferences(), calendar: Calendar = .current) {
        var c = calendar
        c.firstWeekday = prefs.weekStart
        self.calendar = c
        dayStartHour = prefs.dayStartHour
    }

    public func night(of date: Date) -> Date {
        let day = calendar.startOfDay(for: date)
        return calendar.component(.hour, from: date) < dayStartHour ? add(days: -1, to: day) : day
    }

    /// The moment the night containing `date` ends.
    public func nightEnd(of date: Date) -> Date {
        let next = add(days: 1, to: night(of: date))
        return calendar.date(bySettingHour: dayStartHour, minute: 0, second: 0, of: next) ?? next
    }

    public func add(days: Int, to day: Date) -> Date { calendar.date(byAdding: .day, value: days, to: day) ?? day }

    /// Half-open range of nights: start is included, end is not.
    public func period(_ kind: PeriodKind, containing night: Date) -> DateInterval {
        let unit: Calendar.Component = kind == .week ? .weekOfYear : kind == .month ? .month : .year
        return calendar.dateInterval(of: unit, for: night) ?? DateInterval(start: night, duration: 86_400)
    }

    public func shift(_ kind: PeriodKind, from night: Date, by value: Int) -> Date {
        let unit: Calendar.Component = kind == .week ? .weekOfYear : kind == .month ? .month : .year
        return calendar.date(byAdding: unit, value: value, to: period(kind, containing: night).start) ?? night
    }

    private func cachedNight(of date: Date) -> Date {
        if let known = cache.nights[date] { return known }
        let n = night(of: date)
        if cache.nights.count > 20_000 { cache.nights = [:] }
        cache.nights[date] = n
        return n
    }

    public func shifts(_ all: [Shift], in range: DateInterval) -> [Shift] {
        all.filter { let n = cachedNight(of: $0.startedAt); return n >= range.start && n < range.end }
    }

    public struct Bucket: Identifiable, Equatable {
        public let start: Date
        public let totals: Totals
        public var id: Date { start }
    }

    /// One bucket per day, or per month for a year. Empty buckets are kept so gaps show.
    public func buckets(_ all: [Shift], kind: PeriodKind, containing night: Date) -> [Bucket] {
        let range = period(kind, containing: night)
        let all = shifts(all, in: range)
        var out: [Bucket] = []
        var cursor = range.start
        while cursor < range.end {
            let next = calendar.date(byAdding: kind == .year ? .month : .day, value: 1, to: cursor) ?? range.end
            out.append(Bucket(start: cursor, totals: Totals(shifts(all, in: DateInterval(start: cursor, end: next)))))
            cursor = next
        }
        return out
    }

    /// Weekday (1...7) with the highest average take-home, once there is enough history to say so.
    public func bestWeekday(_ all: [Shift]) -> (weekday: Int, averageCents: Int)? {
        let groups = Dictionary(grouping: all) { calendar.component(.weekday, from: cachedNight(of: $0.startedAt)) }
        guard all.count >= 3, groups.count >= 2 else { return nil }
        return groups.map { (weekday: $0.key, averageCents: Totals($0.value).netCents / $0.value.count) }
            .max { ($0.averageCents, -$0.weekday) < ($1.averageCents, -$1.weekday) }
    }

    // MARK: Pay periods (inclusive days)

    public func payPeriodEnd(from start: Date, _ f: PayFrequency) -> Date {
        let start = calendar.startOfDay(for: start)
        switch f {
        case .weekly: return add(days: 6, to: start)
        case .biweekly, .custom: return add(days: 13, to: start)
        case .monthly: return add(days: -1, to: calendar.date(byAdding: .month, value: 1, to: start) ?? start)
        case .semimonthly:
            let month = period(.month, containing: start)
            let fifteenth = add(days: 14, to: month.start)
            return start <= fifteenth ? fifteenth : add(days: -1, to: month.end)
        }
    }

    /// The most recent pay period that has fully ended before `today`.
    public func lastPayPeriod(_ f: PayFrequency, today: Date, previousEnd: Date? = nil) -> (start: Date, end: Date) {
        let today = night(of: today)
        // Continue from the last saved check when there is one, so real pay dates stay aligned.
        if let previousEnd, f != .custom {
            let start = add(days: 1, to: calendar.startOfDay(for: previousEnd))
            let end = payPeriodEnd(from: start, f)
            if start <= today { return (start, end) }
        }
        switch f {
        case .weekly, .biweekly, .custom:
            let week = period(.week, containing: today).start
            return (add(days: f == .weekly ? -7 : -14, to: week), add(days: -1, to: week))
        case .monthly:
            let month = period(.month, containing: today).start
            return (calendar.date(byAdding: .month, value: -1, to: month) ?? month, add(days: -1, to: month))
        case .semimonthly:
            let month = period(.month, containing: today).start
            let sixteenth = add(days: 15, to: month)
            if today >= sixteenth { return (month, add(days: 14, to: month)) }
            let previous = calendar.date(byAdding: .month, value: -1, to: month) ?? month
            return (add(days: 15, to: previous), add(days: -1, to: month))
        }
    }

    public func shifts(_ all: [Shift], from start: Date, through end: Date, workplace: UUID?) -> [Shift] {
        let s = calendar.startOfDay(for: start), e = add(days: 1, to: calendar.startOfDay(for: end))
        guard s < e else { return [] }
        return shifts(all, in: DateInterval(start: s, end: e)).filter { workplace == nil || $0.workplaceId == workplace }
    }
}
