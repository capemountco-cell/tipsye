import XCTest
#if canImport(TipsyCore)
@testable import TipsyCore
#else
@testable import Tipsy
#endif

/// Round trip against the real backend. Off unless TIPSY_LIVE_EMAIL and TIPSY_LIVE_PASSWORD are set.
final class LiveSyncTests: XCTestCase {
    func testTwoPhonesStayInStep() async throws {
        let env = ProcessInfo.processInfo.environment
        guard let email = env["TIPSY_LIVE_EMAIL"], let password = env["TIPSY_LIVE_PASSWORD"] else { throw XCTSkip("No live account set") }
        let cloud = Cloud.atom
        let session = try await cloud.signUp(email: email, password: password)
        do { _ = try await cloud.signUp(email: email, password: password); XCTFail("Duplicate sign-up passed") }
        catch { XCTAssertTrue(error.localizedDescription.contains("already"), error.localizedDescription) }
        do { _ = try await cloud.signIn(email: email, password: "wrong-one"); XCTFail("Wrong password passed") }
        catch { XCTAssertTrue(error.localizedDescription.contains("match"), error.localizedDescription) }

        func sync(_ d: inout AppData) async throws {
            let sent = d.pending
            try await cloud.push(sent, session)
            d.markPushed(sent)
            d.merge(try await cloud.pull(since: d.cursors, session))
        }
        var a = AppData(), b = AppData()
        let bar = Workplace(name: "Bar", hourlyWageCents: 1500)
        a.save(bar)
        a.updatePreferences { $0.weekStart = 1 }
        for i in 0..<620 { a.save(Shift(startedAt: Date(timeIntervalSince1970: Double(i) * 1e5), minutes: 60, cashCents: i, workplaceId: i % 2 == 0 ? bar.id : nil)) }
        var check = Paycheck(frequency: .monthly, periodStart: Date(), periodEnd: Date())
        check.adjustmentCents = -250
        a.save(check)
        try await sync(&a)
        XCTAssertTrue(a.dirty.isEmpty)
        try await sync(&b)
        XCTAssertEqual(b.shifts.count, 620)
        XCTAssertEqual(b.shifts.reduce(0) { $0 + $1.cashCents }, a.shifts.reduce(0) { $0 + $1.cashCents })
        XCTAssertEqual(b.workplaces.first?.hourlyWageCents, 1500)
        XCTAssertEqual(b.paychecks.first?.adjustmentCents, -250)
        XCTAssertEqual(b.preferences.weekStart, 1)

        // Edit on B, delete on B; an older edit on A must lose.
        var edited = b.shifts[0]
        a.save(edited)
        edited.cashCents = 77_777
        edited.workplaceId = nil
        b.save(edited, now: Date().addingTimeInterval(1))
        b.deleteShift(b.shifts[1].id, now: Date().addingTimeInterval(1))
        try await sync(&b)
        try await sync(&a)
        try await sync(&b)
        XCTAssertEqual(a.shifts.count, 619)
        XCTAssertEqual(a.shifts.first { $0.id == edited.id }?.cashCents, 77_777)
        XCTAssertNil(a.shifts.first { $0.id == edited.id }?.workplaceId)
        XCTAssertEqual(b.shifts.first { $0.id == edited.id }?.cashCents, 77_777)

        try await cloud.deleteEverything(session)
        let left = try await cloud.pull(since: [:], session)
        XCTAssertTrue(left.shifts.isEmpty && left.workplaces.isEmpty && left.preferences == nil)
        await cloud.signOut(session)
    }
}
