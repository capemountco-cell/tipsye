import Foundation

/// What the widgets need, written by the app.
struct WidgetSnapshot: Codable, Equatable {
    var tonightNetCents = 0
    var tonightHourlyCents: Int?
    var weekNetCents = 0
    /// When "tonight" and "this week" stop being true.
    var nightEnds: Date
    var weekEnds: Date
    var active: Running?

    struct Running: Codable, Equatable {
        var netCents: Int
        var timerStart: Date
        var pausedSeconds: Double?
        var workplace: String?
    }

    func rolled(to date: Date) -> WidgetSnapshot {
        var s = self
        if date >= nightEnds && active == nil { s.tonightNetCents = 0; s.tonightHourlyCents = nil }
        if date >= weekEnds { s.weekNetCents = 0 }
        return s
    }
}

/// The folder shared by the app and its widgets. Sideloading tools rename app groups when they
/// re-sign, so the real name is looked up rather than assumed.
enum SharedContainer {
    static let baseGroup = "group.app.tipsy.tracker"

    static let url: URL? = {
        let candidates = (Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? [])
            + provisionedGroups() + [baseGroup]
        let ranked = candidates.filter { $0.contains("tipsy") } + candidates.filter { !$0.contains("tipsy") }
        return ranked.lazy.compactMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }.first
    }()

    private static func provisionedGroups() -> [String] {
        guard let path = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: path),
              let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(from: data[start.lowerBound..<end.upperBound], format: nil) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any]
        else { return [] }
        return (entitlements["com.apple.security.application-groups"] as? [String] ?? []).sorted()
    }

    private static var snapshotURL: URL? { url?.appendingPathComponent("snapshot.json") }
    private static var inboxURL: URL? { url?.appendingPathComponent("inbox.json") }

    static func readSnapshot() -> WidgetSnapshot? {
        guard let u = snapshotURL, let d = try? Data(contentsOf: u) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: d)
    }
    static func write(_ s: WidgetSnapshot) {
        guard let u = snapshotURL, let d = try? JSONEncoder().encode(s) else { return }
        try? d.write(to: u, options: .atomic)
    }

    /// Button taps that ran outside the app wait here until it opens.
    static func queue(_ c: ShiftCommand) {
        guard let u = inboxURL, let d = try? JSONEncoder().encode(drainPreview() + [Queued(command: c, date: Date())]) else { return }
        try? d.write(to: u, options: .atomic)
    }
    static func drain() -> [Queued] {
        let all = drainPreview()
        if let u = inboxURL, !all.isEmpty { try? FileManager.default.removeItem(at: u) }
        return all
    }
    private static func drainPreview() -> [Queued] {
        guard let u = inboxURL, let d = try? Data(contentsOf: u) else { return [] }
        return (try? JSONDecoder().decode([Queued].self, from: d)) ?? []
    }
    struct Queued: Codable {
        var command: ShiftCommand
        var date: Date
    }
}
