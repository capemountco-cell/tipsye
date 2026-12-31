import ActivityKit
import AppIntents
import Foundation

struct ShiftAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var netCents: Int
        var tipsCents: Int
        var tipOutCents: Int
        var hourlyCents: Int?
        var timerStart: Date
        /// Set while on a break, so the clock stands still.
        var pausedSeconds: Double?
        var kind: TipKind = .cash
        var confirmingFinish = false
        /// Set once the shift is over.
        var finishedMinutes: Int?
    }
    var workplace: String?
}

enum ShiftCommand: Codable, Equatable {
    case start
    case log(TipKind, cents: Int)
    case finish

    /// The app installs this at launch. Buttons on the Lock Screen run in the app's own process.
    @MainActor static var handler: ((ShiftCommand, Date) async -> Void)?

    @MainActor func run() async {
        if let handler = Self.handler { await handler(self, Date()) } else { SharedContainer.queue(self) }
    }
}

struct StartShiftIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Start shift"
    static var isDiscoverable = false
    func perform() async throws -> some IntentResult {
        await ShiftCommand.start.run()
        return .result()
    }
}

struct LogTipIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Log tip"
    static var isDiscoverable = false
    @Parameter(title: "Type") var kind: String
    @Parameter(title: "Cents") var cents: Int
    init() {}
    init(_ kind: TipKind, cents: Int) {
        self.kind = kind.rawValue
        self.cents = cents
    }
    func perform() async throws -> some IntentResult {
        await ShiftCommand.log(TipKind(rawValue: kind) ?? .cash, cents: cents).run()
        return .result()
    }
}

/// Changes only what the Live Activity shows: cash or card, or the "finish?" question.
struct AdjustActivityIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Adjust shift display"
    static var isDiscoverable = false
    @Parameter(title: "Type") var kind: String
    @Parameter(title: "Confirming") var confirming: Bool
    init() {}
    init(kind: TipKind, confirming: Bool) {
        self.kind = kind.rawValue
        self.confirming = confirming
    }
    func perform() async throws -> some IntentResult {
        for activity in Activity<ShiftAttributes>.activities {
            var state = activity.content.state
            state.kind = TipKind(rawValue: kind) ?? .cash
            state.confirmingFinish = confirming
            await activity.update(ActivityContent(state: state, staleDate: nil))
        }
        return .result()
    }
}

struct FinishShiftIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Finish shift"
    static var isDiscoverable = false
    func perform() async throws -> some IntentResult {
        await ShiftCommand.finish.run()
        return .result()
    }
}
