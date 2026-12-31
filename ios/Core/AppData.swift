import Foundation

/// Everything Tipsy keeps on the phone, plus the rules for changing it.
public struct AppData: Codable, Equatable {
    public var allShifts: [Shift] = []
    public var allWorkplaces: [Workplace] = []
    public var allPaychecks: [Paycheck] = []
    public private(set) var preferences = Preferences()
    public private(set) var preferencesUpdatedAt = Date(timeIntervalSince1970: 0)
    public var active: ActiveShift?
    public var pool = TipPool()
    public var hasOnboarded = false

    // Sync bookkeeping
    public var dirty: Set<UUID> = []
    public var preferencesDirty = false
    public var cursors: [String: Date] = [:]
    public var ownerUserId: String?
    public var lastSyncedAt: Date?

    public init() {}

    public var shifts: [Shift] { allShifts.filter { $0.deletedAt == nil }.sorted { $0.startedAt > $1.startedAt } }
    public var workplaces: [Workplace] {
        allWorkplaces.filter { $0.deletedAt == nil }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
    public var paychecks: [Paycheck] { allPaychecks.filter { $0.deletedAt == nil }.sorted { $0.periodEnd > $1.periodEnd } }

    public func workplace(_ id: UUID?) -> Workplace? { id.flatMap { id in allWorkplaces.first { $0.id == id } } }

    // MARK: Records

    public mutating func save(_ s: Shift, now: Date = Date()) {
        var s = s
        s.notes = Self.clamp(s.notes, 4000)
        s.minutes = min(Shift.maxMinutes, max(0, s.minutes))
        put(s, \.allShifts, now)
    }
    public mutating func save(_ w: Workplace, now: Date = Date()) {
        var w = w
        w.name = Self.clamp(w.name.trimmingCharacters(in: .whitespacesAndNewlines), 120)
        w.role = Self.clamp(w.role.trimmingCharacters(in: .whitespacesAndNewlines), 120)
        guard !w.name.isEmpty else { return }
        put(w, \.allWorkplaces, now)
    }
    public mutating func save(_ p: Paycheck, now: Date = Date()) {
        var p = p
        p.notes = Self.clamp(p.notes, 4000)
        put(p, \.allPaychecks, now)
    }

    public mutating func deleteShift(_ id: UUID, now: Date = Date()) { bury(id, \.allShifts, now) }
    public mutating func deletePaycheck(_ id: UUID, now: Date = Date()) { bury(id, \.allPaychecks, now) }
    /// Past shifts keep pointing at a deleted workplace, so their history still shows its name.
    public mutating func deleteWorkplace(_ id: UUID, now: Date = Date()) {
        bury(id, \.allWorkplaces, now)
        if preferences.defaultWorkplaceId == id { updatePreferences(now: now) { $0.defaultWorkplaceId = nil } }
    }

    public mutating func updatePreferences(now: Date = Date(), _ change: (inout Preferences) -> Void) {
        let before = preferences
        change(&preferences)
        guard preferences != before else { return }
        preferencesUpdatedAt = Self.wholeMilliseconds(now)
        preferencesDirty = true
    }

    private mutating func put<R: SyncRecord>(_ record: R, _ path: WritableKeyPath<AppData, [R]>, _ now: Date) {
        var record = record
        record.updatedAt = Self.wholeMilliseconds(now)
        dirty.insert(record.id)
        if let i = self[keyPath: path].firstIndex(where: { $0.id == record.id }) { self[keyPath: path][i] = record }
        else { self[keyPath: path].append(record) }
    }
    private mutating func bury<R: SyncRecord>(_ id: UUID, _ path: WritableKeyPath<AppData, [R]>, _ now: Date) {
        guard var record = self[keyPath: path].first(where: { $0.id == id }) else { return }
        record.deletedAt = now
        put(record, path, now)
    }
    /// Edit times travel to the server in milliseconds, so keep them that way locally too.
    private static func wholeMilliseconds(_ d: Date) -> Date {
        Date(timeIntervalSince1970: (d.timeIntervalSince1970 * 1000).rounded() / 1000)
    }
    private static func clamp(_ s: String, _ max: Int) -> String {
        s.unicodeScalars.count <= max ? s : String(String.UnicodeScalarView(s.unicodeScalars.prefix(max)))
    }

    // MARK: Running shift

    public mutating func startShift(workplaceId: UUID? = nil, now: Date = Date()) {
        guard active == nil else { return }
        let fallback = preferences.defaultWorkplaceId ?? (workplaces.count == 1 ? workplaces[0].id : nil)
        active = ActiveShift(startedAt: now, workplaceId: workplaceId ?? fallback)
    }
    public mutating func logTip(_ kind: TipKind, cents: Int, now: Date = Date()) {
        guard cents > 0, active != nil else { return }
        active?.entries.append(TipEntry(kind: kind, cents: cents, date: now))
    }
    @discardableResult
    public mutating func finishShift(now: Date = Date()) -> Shift? {
        guard let shift = active?.finished(at: now) else { return nil }
        active = nil
        save(shift, now: now)
        return shift
    }

    // MARK: Sync

    public struct Changes {
        public var shifts: [Shift] = [], workplaces: [Workplace] = [], paychecks: [Paycheck] = []
        public var preferences: (value: Preferences, updatedAt: Date)?
        public var cursors: [String: Date] = [:]
        public init() {}
    }

    public var pending: Changes {
        var c = Changes()
        c.shifts = allShifts.filter { dirty.contains($0.id) }
        c.workplaces = allWorkplaces.filter { dirty.contains($0.id) }
        c.paychecks = allPaychecks.filter { dirty.contains($0.id) }
        if preferencesDirty { c.preferences = (preferences, preferencesUpdatedAt) }
        return c
    }

    /// Clears the "needs upload" mark, unless the record was edited while the upload was running.
    public mutating func markPushed(_ c: Changes) {
        settle(c.shifts, \.allShifts)
        settle(c.workplaces, \.allWorkplaces)
        settle(c.paychecks, \.allPaychecks)
        if let p = c.preferences, p.updatedAt == preferencesUpdatedAt { preferencesDirty = false }
    }
    private mutating func settle<R: SyncRecord>(_ sent: [R], _ path: WritableKeyPath<AppData, [R]>) {
        let current = Dictionary(self[keyPath: path].map { ($0.id, $0.updatedAt) }, uniquingKeysWith: { a, _ in a })
        for r in sent where current[r.id] == r.updatedAt { dirty.remove(r.id) }
    }

    /// Takes rows from the server. The newest edit wins.
    public mutating func merge(_ c: Changes, now: Date = Date()) {
        take(c.shifts, \.allShifts)
        take(c.workplaces, \.allWorkplaces)
        take(c.paychecks, \.allPaychecks)
        if let p = c.preferences, p.updatedAt > preferencesUpdatedAt {
            preferences = p.value
            preferencesUpdatedAt = p.updatedAt
            preferencesDirty = false
        }
        cursors.merge(c.cursors) { _, new in new }
        lastSyncedAt = now
    }
    private mutating func take<R: SyncRecord>(_ rows: [R], _ path: WritableKeyPath<AppData, [R]>) {
        guard !rows.isEmpty else { return }
        var list = self[keyPath: path]
        var index = Dictionary(list.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
        for r in rows {
            if let i = index[r.id] {
                if r.updatedAt > list[i].updatedAt { list[i] = r; dirty.remove(r.id) }
            } else {
                index[r.id] = list.count
                list.append(r)
            }
        }
        self[keyPath: path] = list
    }

    /// Forgets the link to an account, so everything uploads again on the next sign-in.
    public mutating func detachAccount() {
        ownerUserId = nil
        cursors = [:]
        lastSyncedAt = nil
        dirty = Set(allShifts.map(\.id) + allWorkplaces.map(\.id) + allPaychecks.map(\.id))
        preferencesDirty = preferencesUpdatedAt.timeIntervalSince1970 > 0
    }
}
