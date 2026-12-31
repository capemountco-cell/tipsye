import ActivityKit
import Foundation
import Observation
import Security
import UIKit
import WidgetKit

@MainActor enum Haptic {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
}

/// The one place app state lives. Every change is saved to disk before anything else happens.
@MainActor @Observable
final class AppStore {
    static let shared = AppStore()

    enum SyncState: Equatable { case idle, syncing, failed(String) }

    private(set) var data = AppData()
    private(set) var session: Session?
    private(set) var syncState = SyncState.idle
    /// Shown when something went wrong with the saved file.
    var storageProblem: String?

    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private var activityWork: Task<Void, Never>?
    @ObservationIgnored private var pendingSync: Task<Void, Never>?

    var prefs: Preferences { data.preferences }
    /// Kept between redraws so its date lookups stay warm; rebuilt when settings or the time zone change.
    var calendar: EarningsCalendar {
        let key = "\(prefs.weekStart)|\(prefs.dayStartHour)|\(Calendar.current.identifier)|\(TimeZone.current.identifier)"
        if let kept = keptCalendar, kept.key == key { return kept.value }
        let fresh = EarningsCalendar(prefs)
        keptCalendar = (key, fresh)
        return fresh
    }
    @ObservationIgnored private var keptCalendar: (key: String, value: EarningsCalendar)?

    init(fileURL: URL? = nil) {
        let folder = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        self.fileURL = fileURL ?? folder.appendingPathComponent("tipsy.json")
        load()
        session = Keychain.read()
    }

    // MARK: Disk

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        do {
            data = try JSONDecoder().decode(AppData.self, from: Data(contentsOf: fileURL))
        } catch {
            // Never write over a file we couldn't read: set it aside so it can be recovered.
            let aside = fileURL.deletingLastPathComponent().appendingPathComponent("tipsy-unreadable-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: fileURL, to: aside)
            storageProblem = "Your saved records couldn’t be opened. The file was kept as \(aside.lastPathComponent). If you use backup, sign in to restore."
        }
    }

    private func persist() {
        do { try JSONEncoder().encode(data).write(to: fileURL, options: .atomic) }
        catch { storageProblem = "Couldn’t save to this iPhone. Free up some space and try again." }
    }

    /// Runs a change, then saves it and brings widgets, the Live Activity and backup up to date.
    @discardableResult
    func update<T>(_ change: (inout AppData) -> T) -> T {
        let result = change(&data)
        persist()
        publish()
        scheduleSync()
        return result
    }

    /// For drafts that nothing outside the screen depends on.
    func savePool(_ pool: TipPool) {
        guard pool != data.pool else { return }
        data.pool = pool
        persist()
    }

    // MARK: Shift actions

    func startShift(workplaceId: UUID? = nil, at now: Date = Date()) {
        update { $0.startShift(workplaceId: workplaceId, now: now) }
        refreshActivity(startIfNeeded: true)
    }

    func log(_ kind: TipKind, cents: Int, at now: Date = Date()) {
        update { $0.logTip(kind, cents: cents, now: now) }
    }

    /// Ends the running shift with the reviewed numbers.
    func complete(_ shift: Shift) {
        update { $0.active = nil; $0.save(shift) }
        endActivity(shift)
    }

    func discardShift() {
        update { $0.active = nil }
        endActivity(nil)
    }

    func handle(_ command: ShiftCommand, at date: Date) async {
        switch command {
        case .start: startShift(at: date)
        case .log(let kind, let cents): log(kind, cents: cents, at: date)
        case .finish: if let shift = update({ $0.finishShift(now: date) }) { endActivity(shift) }
        }
        await activityWork?.value
    }

    func becameActive() {
        let queued = SharedContainer.drain()
        if !queued.isEmpty { Task { for q in queued { await handle(q.command, at: q.date) } } }
        publish()
        refreshActivity(startIfNeeded: true)
        scheduleSync(after: 0)
    }

    // MARK: Widgets and Live Activity

    private func publish() {
        let cal = calendar, now = Date()
        let night = cal.night(of: now)
        let week = cal.period(.week, containing: night)
        let tonight = Totals(cal.shifts(data.shifts, in: DateInterval(start: night, end: cal.add(days: 1, to: night))))
        var snapshot = WidgetSnapshot(tonightNetCents: tonight.netCents, tonightHourlyCents: tonight.hourlyCents,
                                      weekNetCents: Totals(cal.shifts(data.shifts, in: week)).netCents + (data.active?.netCents ?? 0),
                                      nightEnds: cal.nightEnd(of: now),
                                      weekEnds: cal.nightEnd(of: cal.add(days: -1, to: week.end).addingTimeInterval(12 * 3600)))
        if let a = data.active {
            snapshot.active = .init(netCents: a.netCents, timerStart: a.timerStart,
                                    pausedSeconds: a.isOnBreak ? a.workedSeconds(at: now) : nil,
                                    workplace: data.workplace(a.workplaceId)?.name)
        }
        if snapshot != SharedContainer.readSnapshot() {
            SharedContainer.write(snapshot)
            WidgetCenter.shared.reloadAllTimelines()
        }
        refreshActivity(startIfNeeded: false)
    }

    private func enqueueActivity(_ work: @escaping @MainActor () async -> Void) {
        let previous = activityWork
        activityWork = Task { await previous?.value; await work() }
    }

    private func refreshActivity(startIfNeeded: Bool) {
        guard let a = data.active else { return }
        let workplace = data.workplace(a.workplaceId)?.name
        enqueueActivity {
            let now = Date()
            var state = ShiftAttributes.ContentState(
                netCents: a.netCents, tipsCents: a.tipsCents, tipOutCents: a.total(.tipOut), hourlyCents: a.hourlyCents(at: now),
                timerStart: a.timerStart, pausedSeconds: a.isOnBreak ? a.workedSeconds(at: now) : nil)
            let running = Activity<ShiftAttributes>.activities.filter { $0.activityState == .active || $0.activityState == .stale }
            if running.isEmpty {
                guard startIfNeeded, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
                // Clear the previous shift's summary card out of the way.
                for old in Activity<ShiftAttributes>.activities { await old.end(nil, dismissalPolicy: .immediate) }
                _ = try? Activity.request(attributes: ShiftAttributes(workplace: workplace), content: .init(state: state, staleDate: nil))
            }
            for activity in running {
                let shown = activity.content.state
                state.kind = shown.kind
                // A repeat of what is already shown must not cancel a "finish?" question just asked.
                state.confirmingFinish = shown.confirmingFinish && shown.netCents == state.netCents
                await activity.update(.init(state: state, staleDate: nil))
            }
        }
    }

    private func endActivity(_ shift: Shift?) {
        enqueueActivity {
            for activity in Activity<ShiftAttributes>.activities {
                guard let shift else { await activity.end(nil, dismissalPolicy: .immediate); continue }
                guard activity.activityState == .active || activity.activityState == .stale else { continue }
                let state = ShiftAttributes.ContentState(
                    netCents: shift.netCents, tipsCents: shift.tipsCents, tipOutCents: shift.tipOutCents,
                    hourlyCents: shift.hourlyCents, timerStart: shift.startedAt, finishedMinutes: shift.minutes)
                await activity.end(.init(state: state, staleDate: nil), dismissalPolicy: .after(Date().addingTimeInterval(15 * 60)))
            }
        }
    }

    // MARK: Account and backup

    func signIn(email: String, password: String, creating: Bool) async throws {
        let elsewhere = CloudError(message: "This iPhone holds records from another account. Sign in to that one, or erase this iPhone’s records in Preferences first.")
        if creating && data.ownerUserId != nil { throw elsewhere }
        let s = creating ? try await Cloud.atom.signUp(email: email, password: password)
                         : try await Cloud.atom.signIn(email: email, password: password)
        if let owner = data.ownerUserId, owner != s.userId {
            await Cloud.atom.signOut(s)
            throw elsewhere
        }
        setSession(s)
        data.ownerUserId = s.userId
        persist()
        await syncNow()
    }

    func signOut() async {
        if let s = session { await Cloud.atom.signOut(s) }
        setSession(nil)
        syncState = .idle
    }

    func deleteCloudData() async throws {
        guard let s = session else { return }
        guard syncState != .syncing else { throw CloudError(message: "A backup is running. Try again in a moment.") }
        syncState = .syncing
        defer { if syncState == .syncing { syncState = .idle } }
        let fresh = try await Cloud.atom.refreshed(s)
        setSession(fresh)
        try await Cloud.atom.deleteEverything(fresh)
        data.detachAccount()
        persist()
        await signOut()
    }

    func eraseThisPhone() async {
        endActivity(nil)
        await signOut()
        data = AppData()
        data.hasOnboarded = true
        persist()
        publish()
    }

    private func setSession(_ s: Session?) {
        session = s
        Keychain.write(s)
    }

    private func scheduleSync(after seconds: Double = 2) {
        guard session != nil else { return }
        pendingSync?.cancel()
        pendingSync = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            // Detached from the debounce, so a new edit can't cancel a sync that is already running.
            Task { await self?.syncNow() }
        }
    }

    func syncNow() async {
        guard let current = session, syncState != .syncing else { return }
        syncState = .syncing
        do {
            let s = try await Cloud.atom.refreshed(current)
            guard session?.userId == s.userId else { syncState = .idle; return }
            if s != current { setSession(s) }
            let sent = data.pending
            try await Cloud.atom.push(sent, s)
            let pulled = try await Cloud.atom.pull(since: data.cursors, s)
            // Signed out or erased while waiting: drop the result.
            guard session?.userId == s.userId, data.ownerUserId == s.userId else { syncState = .idle; return }
            data.markPushed(sent)
            data.merge(pulled)
            persist()
            publish()
            syncState = .idle
            if !data.dirty.isEmpty || data.preferencesDirty { scheduleSync() }
        } catch {
            if (error as? CloudError)?.signedOut == true { setSession(nil) }
            syncState = .failed(error.localizedDescription)
        }
    }

    #if DEBUG
    /// Sample season for UI tests and screenshots. Not compiled into the release build.
    func loadDemo() {
        var d = AppData()
        d.hasOnboarded = true
        let bar = Workplace(name: "The Alibi Room", role: "Bartender", hourlyWageCents: 1500)
        let cafe = Workplace(name: "Corner Coffee", role: "Barista", hourlyWageCents: 1200)
        d.save(bar); d.save(cafe)
        d.updatePreferences { $0.defaultWorkplaceId = bar.id }
        let cal = calendar
        let tonight = cal.night(of: Date())
        for back in 0..<120 where [0, 1, 3, 4, 5].contains(back % 7) {
            let morning = back % 7 == 3
            let start = cal.calendar.date(bySettingHour: morning ? 7 : 17, minute: 0, second: 0, of: cal.add(days: -back, to: tonight))!
            let wave = (back * 37) % 11
            d.save(Shift(startedAt: start, minutes: morning ? 300 : 360 + (back % 3) * 30, cashCents: 2_500 + wave * 900,
                         cardCents: morning ? 4_200 + wave * 310 : 12_000 + wave * 1_650, tipOutCents: morning ? 0 : 2_400 + wave * 250,
                         workplaceId: morning ? cafe.id : bar.id, notes: back == 0 ? "Patio was packed until ten." : ""))
        }
        let p = cal.lastPayPeriod(.biweekly, today: Date())
        var check = Paycheck(frequency: .biweekly, periodStart: p.start, periodEnd: p.end, workplaceId: bar.id)
        let t = Totals(cal.shifts(d.shifts, from: p.start, through: p.end, workplace: bar.id))
        check.cardCents = t.cardCents
        check.cashReportedCents = t.declaredCashCents
        check.tipOutCents = t.tipOutCents
        check.actualCents = check.expectedCents - 8_640
        d.save(check)
        data = d
        persist()
        publish()
    }
    func resetForTests() { data = AppData(); persist() }
    #endif
}

/// Keeps the sign-in tokens out of the plain data file.
enum Keychain {
    private static var query: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "tipsy.session", kSecAttrAccount: "atom"]
    }
    static func read() -> Session? {
        var out: CFTypeRef?
        let q = query.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 }
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return try? JSONDecoder().decode(Session.self, from: d)
    }
    static func write(_ s: Session?) {
        SecItemDelete(query as CFDictionary)
        guard let s, let d = try? JSONEncoder().encode(s) else { return }
        let q = query.merging([kSecValueData: d, kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock]) { $1 }
        SecItemAdd(q as CFDictionary, nil)
    }
}
