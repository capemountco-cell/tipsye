import XCTest
#if canImport(TipsyCore)
@testable import TipsyCore
#else
@testable import Tipsy
#endif

final class CoreTests: XCTestCase {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        return c
    }()
    func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 18, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }
    var ec: EarningsCalendar { EarningsCalendar(Preferences(), calendar: cal) }

    // MARK: Money

    func testMoneyFormatting() {
        XCTAssertEqual(Money.string(0), "$0")
        XCTAssertEqual(Money.string(123_456), "$1,234.56")
        XCTAssertEqual(Money.string(-1250), "−$12.50")
        XCTAssertEqual(Money.string(1999, showCents: false), "$20")
        XCTAssertEqual(Money.compact(123_400), "$1.2k")
        XCTAssertEqual(Money.compact(99_960), "$1k")
        XCTAssertEqual(Money.plain(-5), "-0.05")
    }

    func testKeypad() {
        var a = AmountInput()
        XCTAssertEqual(a.display, "$0")
        a.append(digit: 0); a.append(digit: 2); a.append(digit: 0)
        XCTAssertEqual(a.cents, 2000)
        a.appendDot(); a.appendDot(); a.append(digit: 5)
        XCTAssertEqual(a.cents, 2050)
        a.append(digit: 5); a.append(digit: 9)
        XCTAssertEqual(a.cents, 2055)
        XCTAssertEqual(a.display, "$20.55")
        a.deleteLast(); a.deleteLast(); a.deleteLast()
        XCTAssertEqual(a.cents, 2000)
        a.add(cents: 500)
        XCTAssertEqual(a.cents, 2500)
        for _ in 0..<20 { a.append(digit: 9) }
        XCTAssertLessThanOrEqual(a.cents, AmountInput.maxCents)
    }

    // MARK: Shifts

    func testShiftMaths() {
        let s = Shift(startedAt: date(2026, 6, 5), minutes: 390, cashCents: 12_000, cardCents: 18_050, tipOutCents: 4_050)
        XCTAssertEqual(s.tipsCents, 30_050)
        XCTAssertEqual(s.netCents, 26_000)
        XCTAssertEqual(s.hourlyCents, 4_000)
        XCTAssertNil(Shift(startedAt: Date(), minutes: 0, cashCents: 100).hourlyCents)
        XCTAssertNil(Shift(startedAt: Date(), minutes: 14, cashCents: 100).hourlyCents)
    }

    func testRunningShiftWithBreak() {
        var d = AppData()
        let start = date(2026, 6, 5, 18)
        d.startShift(now: start)
        d.logTip(.cash, cents: 6_000, now: start)
        d.logTip(.card, cents: 10_000, now: start)
        d.logTip(.tipOut, cents: 1_000, now: start)
        d.logTip(.cash, cents: 0, now: start)
        XCTAssertEqual(d.active?.entries.count, 3)
        d.active?.toggleBreak(at: date(2026, 6, 5, 20))
        XCTAssertEqual(d.active?.workedSeconds(at: date(2026, 6, 5, 21)), 7200)
        d.active?.toggleBreak(at: date(2026, 6, 5, 20, 30))
        let shift = d.finishShift(now: date(2026, 6, 5, 23, 30))
        XCTAssertEqual(shift?.minutes, 300)
        XCTAssertEqual(shift?.netCents, 15_000)
        XCTAssertEqual(shift?.hourlyCents, 3_000)
        XCTAssertNil(d.active)
        XCTAssertEqual(d.shifts.count, 1)
        XCTAssertNil(d.finishShift())
    }

    func testFinishWhileOnBreakDoesNotCountBreak() {
        var a = ActiveShift(startedAt: date(2026, 6, 5, 18))
        a.toggleBreak(at: date(2026, 6, 5, 19))
        XCTAssertEqual(a.finished(at: date(2026, 6, 5, 22)).minutes, 60)
    }

    func testStartingTwiceKeepsTheFirstShift() {
        var d = AppData()
        d.startShift(now: date(2026, 6, 5))
        d.startShift(now: date(2026, 6, 6))
        XCTAssertEqual(d.active?.startedAt, date(2026, 6, 5))
    }

    // MARK: Calendar

    func testAfterMidnightBelongsToTheNightBefore() {
        XCTAssertEqual(ec.night(of: date(2026, 6, 6, 1)), cal.startOfDay(for: date(2026, 6, 5)))
        XCTAssertEqual(ec.night(of: date(2026, 6, 6, 4)), cal.startOfDay(for: date(2026, 6, 6)))
        XCTAssertEqual(ec.nightEnd(of: date(2026, 6, 5, 23)), date(2026, 6, 6, 4))
        // Clocks spring forward at 2 AM on this day.
        XCTAssertEqual(ec.night(of: date(2026, 3, 8, 4)), cal.startOfDay(for: date(2026, 3, 8)))
    }

    func testWeekStartAndBuckets() {
        let sunday = Shift(startedAt: date(2026, 6, 7), minutes: 60, cashCents: 100)
        let monday = Shift(startedAt: date(2026, 6, 8), minutes: 60, cashCents: 200)
        let week = ec.buckets([sunday, monday], kind: .week, containing: date(2026, 6, 8))
        XCTAssertEqual(week.count, 7)
        XCTAssertEqual(week.map(\.totals.netCents), [200, 0, 0, 0, 0, 0, 0])
        var p = Preferences()
        p.weekStart = 1
        let us = EarningsCalendar(p, calendar: cal).buckets([sunday, monday], kind: .week, containing: date(2026, 6, 8))
        XCTAssertEqual(us.map(\.totals.netCents), [100, 200, 0, 0, 0, 0, 0])
        XCTAssertEqual(ec.buckets([sunday], kind: .month, containing: date(2026, 6, 8)).count, 30)
        XCTAssertEqual(ec.buckets([sunday], kind: .year, containing: date(2026, 6, 8)).count, 12)
    }

    func testAverageHourlyIgnoresUntimedShifts() {
        let t = Totals([Shift(startedAt: Date(), minutes: 60, cashCents: 3_000), Shift(startedAt: Date(), minutes: 0, cashCents: 9_000)])
        XCTAssertEqual(t.netCents, 12_000)
        XCTAssertEqual(t.hourlyCents, 3_000)
    }

    func testNoHourlyRateForAVeryShortTotal() {
        XCTAssertNil(Totals([Shift(startedAt: Date(), minutes: 1, cashCents: 3_000)]).hourlyCents)
        XCTAssertEqual(Totals([Shift(startedAt: Date(), minutes: 15, cashCents: 3_000)]).hourlyCents, 12_000)
    }

    // MARK: Tip pool

    func testEqualSplitAddsUpToThePenny() {
        var p = TipPool()
        p.totalCents = 10_000
        p.addMember()
        XCTAssertEqual(p.shares, [3334, 3333, 3333])
        XCTAssertEqual(p.myShareCents, 3334)
        XCTAssertEqual(p.othersCents, 6666)
    }

    func testHoursSplit() {
        var p = TipPool()
        p.mode = .hours
        p.totalCents = 30_001
        p.members[0].minutes = 480
        p.members[1].minutes = 240
        XCTAssertEqual(p.shares, [20_001, 10_000])
        p.members[0].minutes = 0
        p.members[1].minutes = 0
        XCTAssertEqual(p.shares, [0, 0])
        p.members = []
        XCTAssertEqual(p.shares, [])
    }

    func testNewTeammateNamesDoNotRepeat() {
        var p = TipPool()
        p.addMember()
        p.members.remove(at: 1)
        p.addMember()
        XCTAssertEqual(Set(p.members.map(\.name)).count, p.members.count)
    }

    // MARK: Paycheck

    func testPaycheckDifference() {
        var c = Paycheck(frequency: .weekly, periodStart: date(2026, 6, 1), periodEnd: date(2026, 6, 7))
        c.cardCents = 80_000
        c.cashReportedCents = 20_000
        c.tipOutCents = 15_000
        c.adjustmentCents = -1_000
        c.actualCents = 78_000
        XCTAssertEqual(c.expectedCents, 84_000)
        XCTAssertEqual(c.missingCents, 6_000)
        XCTAssertEqual(c.status, .short)
        c.includeCash = false
        XCTAssertEqual(c.expectedCents, 64_000)
        XCTAssertEqual(c.status, .over)
        c.actualCents = 63_950
        XCTAssertEqual(c.status, .matches)
    }

    func testPayPeriods() {
        let day = { (m: Int, d: Int) in self.cal.startOfDay(for: self.date(2026, m, d)) }
        XCTAssertEqual(ec.payPeriodEnd(from: day(6, 1), .weekly), day(6, 7))
        XCTAssertEqual(ec.payPeriodEnd(from: day(6, 1), .biweekly), day(6, 14))
        XCTAssertEqual(ec.payPeriodEnd(from: day(2, 1), .monthly), day(2, 28))
        XCTAssertEqual(ec.payPeriodEnd(from: day(2, 1), .semimonthly), day(2, 15))
        XCTAssertEqual(ec.payPeriodEnd(from: day(2, 16), .semimonthly), day(2, 28))
        // Wednesday 10 June
        var p = ec.lastPayPeriod(.weekly, today: date(2026, 6, 10))
        XCTAssertEqual([p.start, p.end], [day(6, 1), day(6, 7)])
        p = ec.lastPayPeriod(.semimonthly, today: date(2026, 6, 10))
        XCTAssertEqual([p.start, p.end], [day(5, 16), day(5, 31)])
        p = ec.lastPayPeriod(.semimonthly, today: date(2026, 6, 16))
        XCTAssertEqual([p.start, p.end], [day(6, 1), day(6, 15)])
        p = ec.lastPayPeriod(.monthly, today: date(2026, 6, 10))
        XCTAssertEqual([p.start, p.end], [day(5, 1), day(5, 31)])
        p = ec.lastPayPeriod(.biweekly, today: date(2026, 6, 10), previousEnd: day(5, 24))
        XCTAssertEqual([p.start, p.end], [day(5, 25), day(6, 7)])
    }

    func testPeriodShiftsAreInclusiveAndFilterByWorkplace() {
        let bar = UUID()
        let all = [
            Shift(startedAt: date(2026, 6, 1), minutes: 60, cardCents: 1, workplaceId: bar),
            Shift(startedAt: date(2026, 6, 7, 23), minutes: 60, cardCents: 10, workplaceId: bar),
            Shift(startedAt: date(2026, 6, 8), minutes: 60, cardCents: 100, workplaceId: bar),
            Shift(startedAt: date(2026, 6, 3), minutes: 60, cardCents: 1000),
        ]
        let sum = { (w: UUID?) in Totals(self.ec.shifts(all, from: self.date(2026, 6, 1), through: self.date(2026, 6, 7), workplace: w)).cardCents }
        XCTAssertEqual(sum(bar), 11)
        XCTAssertEqual(sum(nil), 1011)
        XCTAssertTrue(ec.shifts(all, from: date(2026, 6, 7), through: date(2026, 6, 1), workplace: nil).isEmpty)
    }

    // MARK: Tax

    func testTaxEstimate() {
        var p = Preferences()
        p.incomeTaxPercent = 10
        let s = Shift(startedAt: date(2026, 6, 5), minutes: 60, cashCents: 50_000, cardCents: 100_000, tipOutCents: 50_000, cashDeclaredCents: 20_000)
        let year = ec.period(.year, containing: date(2026, 6, 5))
        var sum = TaxEstimator(prefs: p, calendar: cal).summary([s], in: year)
        XCTAssertEqual(sum.taxableCents, 100_000)
        XCTAssertEqual(sum.undeclaredCashCents, 30_000)
        XCTAssertEqual(sum.estimatedTaxCents, 17_650)
        p.applyTipsDeduction = true
        sum = TaxEstimator(prefs: p, calendar: cal).summary([s], in: year)
        XCTAssertEqual(sum.estimatedTaxCents, 3_000 + 7_650)
        let later = Shift(startedAt: date(2029, 6, 5), minutes: 60, cardCents: 100_000)
        sum = TaxEstimator(prefs: p, calendar: cal).summary([later], in: ec.period(.year, containing: date(2029, 6, 5)))
        XCTAssertEqual(sum.estimatedTaxCents, 17_650)
    }

    func testDeductionCapIsAnnualAndMonthsAddUp() {
        var p = Preferences()
        p.incomeTaxPercent = 10
        p.includePayrollTax = false
        p.applyTipsDeduction = true
        let all = (1...12).map { Shift(startedAt: date(2026, $0, 10), minutes: 60, cardCents: 300_000) }
        let est = TaxEstimator(prefs: p, calendar: cal)
        let year = est.summary(all, in: ec.period(.year, containing: date(2026, 5, 1))).estimatedTaxCents
        XCTAssertEqual(year, (3_600_000 - 2_500_000) / 10)
        let months = (1...12).map { est.summary(all, in: ec.period(.month, containing: date(2026, $0, 2))).estimatedTaxCents }
        XCTAssertEqual(months.reduce(0, +), year)
        XCTAssertEqual(months[0], 0)
    }

    // MARK: Export

    func testCSVEscaping() {
        let w = Workplace(name: "Joe's, \"Bar\"")
        let s = Shift(startedAt: date(2026, 6, 5), minutes: 90, cashCents: 1500, workplaceId: w.id, notes: "=SUM(A1)")
        let row = CSVExport.shifts([s], workplaces: [w], calendar: cal).components(separatedBy: "\r\n")[1]
        XCTAssertEqual(row, "2026-06-05 18:00,\"Joe's, \"\"Bar\"\"\",1.50,15.00,0.00,0.00,15.00,15.00,10.00,'=SUM(A1)")
    }

    // MARK: Data and sync rules

    func testDeletedWorkplaceKeepsShiftHistory() {
        var d = AppData()
        let w = Workplace(name: "  The Alibi ")
        d.save(w)
        d.updatePreferences { $0.defaultWorkplaceId = w.id }
        d.startShift()
        let s = d.finishShift()
        XCTAssertEqual(s?.workplaceId, w.id)
        d.deleteWorkplace(w.id)
        XCTAssertTrue(d.workplaces.isEmpty)
        XCTAssertEqual(d.workplace(s?.workplaceId)?.name, "The Alibi")
        XCTAssertNil(d.preferences.defaultWorkplaceId)
    }

    func testMergeNewestEditWins() {
        var d = AppData()
        var s = Shift(startedAt: date(2026, 6, 5), minutes: 60, cashCents: 100)
        d.save(s, now: date(2026, 6, 6))
        var c = AppData.Changes()
        s.cashCents = 1
        s.updatedAt = date(2026, 6, 5)
        c.shifts = [s]
        d.merge(c)
        XCTAssertEqual(d.shifts[0].cashCents, 100)
        XCTAssertEqual(d.dirty, [s.id])
        s.cashCents = 2
        s.updatedAt = date(2026, 6, 7)
        c.shifts = [s]
        d.merge(c)
        XCTAssertEqual(d.shifts[0].cashCents, 2)
        XCTAssertTrue(d.dirty.isEmpty)
    }

    func testEditDuringUploadStaysPending() {
        var d = AppData()
        var s = Shift(startedAt: date(2026, 6, 5), minutes: 60)
        d.save(s, now: date(2026, 6, 6))
        let sent = d.pending
        s.cashCents = 500
        d.save(s, now: date(2026, 6, 7))
        d.markPushed(sent)
        XCTAssertEqual(d.dirty, [s.id])
        d.markPushed(d.pending)
        XCTAssertTrue(d.dirty.isEmpty)
    }

    func testAppDataSurvivesARoundTrip() throws {
        var d = AppData()
        d.save(Workplace(name: "Bar", hourlyWageCents: 1500))
        d.startShift(now: date(2026, 6, 5))
        d.logTip(.card, cents: 999, now: date(2026, 6, 5))
        d.updatePreferences { $0.appearance = .daylight }
        let back = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(d))
        XCTAssertEqual(back, d)
        XCTAssertEqual(try JSONDecoder().decode(Preferences.self, from: Data("{}".utf8)), Preferences())
    }

    func testUploadRowsHaveEveryColumn() throws {
        let rows = try JSONSerialization.jsonObject(with: Cloud.rows([
            Shift(startedAt: Date(), minutes: 1), Shift(startedAt: Date(), minutes: 1, cashDeclaredCents: 5, workplaceId: UUID()),
        ])) as! [[String: Any]]
        for r in rows { XCTAssertEqual(Set(r.keys), Set(Shift.columns)) }
        XCTAssertTrue(rows[0]["workplace_id"] is NSNull)
        let p = try JSONSerialization.jsonObject(with: Cloud.rows([Paycheck(frequency: .weekly, periodStart: Date(), periodEnd: Date())])) as! [[String: Any]]
        XCTAssertEqual(Set(p[0].keys), Set(Paycheck.columns))
        let w = try JSONSerialization.jsonObject(with: Cloud.rows([Workplace(name: "x")])) as! [[String: Any]]
        XCTAssertEqual(Set(w[0].keys), Set(Workplace.columns))
    }

    func testPostgresDates() {
        let base = Cloud.parse("2026-12-31T02:49:05+00:00")!
        XCTAssertEqual(Cloud.parse("2026-12-31T02:49:05.627123+00:00")!.timeIntervalSince(base), 0.627123, accuracy: 0.00001)
        XCTAssertEqual(Cloud.parse("2026-12-31T02:49:05.5+00:00")!.timeIntervalSince(base), 0.5, accuracy: 0.00001)
        XCTAssertNil(Cloud.parse("nope"))
        for ms in stride(from: 0, to: 1000, by: 7) {
            let d = Date(timeIntervalSince1970: 1_798_685_345 + Double(ms) / 1000)
            XCTAssertEqual(Cloud.format(d), String(format: "2026-12-31T02:49:05.%03dZ", ms))
            XCTAssertEqual(Cloud.parse(Cloud.format(d))!.timeIntervalSince(d), 0, accuracy: 0.00001)
        }
    }
}
