import Foundation

public enum TipKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case cash, card, tipOut
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .cash: return "Cash"
        case .card: return "Card"
        case .tipOut: return "Tip-out"
        }
    }
}

/// A record that syncs. `updatedAt` decides conflicts; `deletedAt` is a tombstone.
public protocol SyncRecord: Codable, Identifiable, Equatable {
    static var table: String { get }
    static var columns: [String] { get }
    var id: UUID { get }
    var updatedAt: Date { get set }
    var deletedAt: Date? { get set }
}

public struct Workplace: SyncRecord {
    public static let table = "tipsy_workplaces"
    public static let columns = ["id", "name", "role", "hourly_wage_cents", "updated_at", "deleted_at"]
    public var id = UUID()
    public var name: String
    public var role = ""
    public var hourlyWageCents = 0
    public var updatedAt = Date()
    public var deletedAt: Date?

    public init(id: UUID = UUID(), name: String, role: String = "", hourlyWageCents: Int = 0) {
        self.id = id
        self.name = name
        self.role = role
        self.hourlyWageCents = hourlyWageCents
    }
}

public struct Shift: SyncRecord {
    public static let table = "tipsy_shifts"
    public static let columns = ["id", "started_at", "minutes", "cash_cents", "card_cents", "tip_out_cents",
                                 "cash_declared_cents", "workplace_id", "notes", "updated_at", "deleted_at"]
    public static let maxMinutes = 7 * 24 * 60

    public var id = UUID()
    public var startedAt: Date
    public var minutes: Int
    public var cashCents = 0
    public var cardCents = 0
    public var tipOutCents = 0
    /// Cash tips declared to the employer. nil means "all of it".
    public var cashDeclaredCents: Int?
    public var workplaceId: UUID?
    public var notes = ""
    public var updatedAt = Date()
    public var deletedAt: Date?

    public init(id: UUID = UUID(), startedAt: Date, minutes: Int, cashCents: Int = 0, cardCents: Int = 0,
                tipOutCents: Int = 0, cashDeclaredCents: Int? = nil, workplaceId: UUID? = nil, notes: String = "") {
        self.id = id
        self.startedAt = startedAt
        self.minutes = minutes
        self.cashCents = cashCents
        self.cardCents = cardCents
        self.tipOutCents = tipOutCents
        self.cashDeclaredCents = cashDeclaredCents
        self.workplaceId = workplaceId
        self.notes = notes
    }

    public var tipsCents: Int { cashCents + cardCents }
    public var netCents: Int { tipsCents - tipOutCents }
    public var declaredCashCents: Int { min(cashDeclaredCents ?? cashCents, cashCents) }
    /// nil for shifts under 15 minutes, where the figure would be meaningless.
    public var hourlyCents: Int? { minutes >= 15 ? Rate.hourly(cents: netCents, minutes: minutes) : nil }
}

public enum Rate {
    public static func hourly(cents: Int, minutes: Int) -> Int? {
        minutes > 0 ? Int((Double(cents) * 60 / Double(minutes)).rounded()) : nil
    }
    public static func wage(perHour cents: Int, minutes: Int) -> Int {
        Int((Double(cents) * Double(minutes) / 60).rounded())
    }
    public static func hoursText(minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m)m" }
        return m == 0 ? "\(h)h" : "\(h)h \(m)m"
    }
}

public enum PayFrequency: String, Codable, CaseIterable, Identifiable, Sendable {
    case weekly, biweekly, semimonthly, monthly, custom
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .weekly: return "Weekly"
        case .biweekly: return "Every 2 weeks"
        case .semimonthly: return "Twice a month"
        case .monthly: return "Monthly"
        case .custom: return "Custom"
        }
    }
}

public struct Paycheck: SyncRecord {
    public static let table = "tipsy_paychecks"
    public static let columns = ["id", "workplace_id", "frequency", "period_start", "period_end", "card_cents",
                                 "cash_reported_cents", "tip_out_cents", "adjustment_cents", "include_cash",
                                 "include_tip_outs", "actual_cents", "notes", "created_at", "updated_at", "deleted_at"]
    public enum Status: Equatable { case matches, short, over }
    /// Differences up to a dollar are treated as rounding.
    public static let toleranceCents = 100

    public var id = UUID()
    public var workplaceId: UUID?
    public var frequency: PayFrequency
    /// Both dates are days, inclusive.
    public var periodStart: Date
    public var periodEnd: Date
    public var cardCents = 0
    public var cashReportedCents = 0
    public var tipOutCents = 0
    /// Signed: card fees or corrections. Negative lowers what the stub should show.
    public var adjustmentCents = 0
    public var includeCash = true
    public var includeTipOuts = true
    public var actualCents = 0
    public var notes = ""
    public var createdAt = Date()
    public var updatedAt = Date()
    public var deletedAt: Date?

    public init(frequency: PayFrequency, periodStart: Date, periodEnd: Date, workplaceId: UUID? = nil) {
        self.frequency = frequency
        self.periodStart = periodStart
        self.periodEnd = periodEnd
        self.workplaceId = workplaceId
    }

    public var expectedCents: Int {
        max(0, cardCents + (includeCash ? cashReportedCents : 0) - (includeTipOuts ? tipOutCents : 0) + adjustmentCents)
    }
    /// Positive when the paycheck is missing money.
    public var missingCents: Int { expectedCents - actualCents }
    public var status: Status {
        if abs(missingCents) <= Self.toleranceCents { return .matches }
        return missingCents > 0 ? .short : .over
    }
}

public enum Appearance: String, Codable, CaseIterable, Identifiable, Sendable {
    case midnight, daylight, system
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .midnight: return "Midnight"
        case .daylight: return "Daylight"
        case .system: return "Match iPhone"
        }
    }
}

public struct Preferences: Codable, Equatable {
    public var appearance = Appearance.midnight
    /// Calendar weekday: 1 is Sunday, 2 is Monday.
    public var weekStart = 2
    /// Tips before this hour count toward the previous night.
    public var dayStartHour = 4
    public var incomeTaxPercent = 12.0
    public var includePayrollTax = true
    public var applyTipsDeduction = false
    public var payFrequency = PayFrequency.biweekly
    public var defaultWorkplaceId: UUID?
    public init() {}

    // Missing keys fall back to defaults so older saves and other versions keep loading.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Preferences()
        appearance = (try? c.decodeIfPresent(Appearance.self, forKey: .appearance)) ?? d.appearance
        weekStart = try c.decodeIfPresent(Int.self, forKey: .weekStart) ?? d.weekStart
        dayStartHour = try c.decodeIfPresent(Int.self, forKey: .dayStartHour) ?? d.dayStartHour
        incomeTaxPercent = try c.decodeIfPresent(Double.self, forKey: .incomeTaxPercent) ?? d.incomeTaxPercent
        includePayrollTax = try c.decodeIfPresent(Bool.self, forKey: .includePayrollTax) ?? d.includePayrollTax
        applyTipsDeduction = try c.decodeIfPresent(Bool.self, forKey: .applyTipsDeduction) ?? d.applyTipsDeduction
        payFrequency = (try? c.decodeIfPresent(PayFrequency.self, forKey: .payFrequency)) ?? d.payFrequency
        defaultWorkplaceId = try c.decodeIfPresent(UUID.self, forKey: .defaultWorkplaceId)
    }
}

public struct TipEntry: Codable, Identifiable, Equatable {
    public var id = UUID()
    public var kind: TipKind
    public var cents: Int
    public var date: Date
    public init(kind: TipKind, cents: Int, date: Date) {
        self.kind = kind
        self.cents = cents
        self.date = date
    }
}

/// The shift that is running right now.
public struct ActiveShift: Codable, Equatable {
    public var id = UUID()
    public var startedAt: Date
    public var workplaceId: UUID?
    public var entries: [TipEntry] = []
    public var breakSeconds: Double = 0
    public var breakStartedAt: Date?

    public init(startedAt: Date, workplaceId: UUID? = nil) {
        self.startedAt = startedAt
        self.workplaceId = workplaceId
    }

    public func total(_ kind: TipKind) -> Int { entries.reduce(0) { $0 + ($1.kind == kind ? $1.cents : 0) } }
    public var tipsCents: Int { total(.cash) + total(.card) }
    public var netCents: Int { tipsCents - total(.tipOut) }
    public var isOnBreak: Bool { breakStartedAt != nil }
    /// Start time pushed forward by breaks already taken, so a plain count-up timer reads correctly.
    public var timerStart: Date { startedAt.addingTimeInterval(breakSeconds) }

    public func workedSeconds(at now: Date) -> Double {
        max(0, (breakStartedAt ?? now).timeIntervalSince(timerStart))
    }
    public func hourlyCents(at now: Date) -> Int? {
        let minutes = Int(workedSeconds(at: now) / 60)
        return minutes >= 15 ? Rate.hourly(cents: netCents, minutes: minutes) : nil
    }

    public mutating func toggleBreak(at now: Date) {
        if let began = breakStartedAt {
            breakSeconds += max(0, now.timeIntervalSince(began))
            breakStartedAt = nil
        } else {
            breakStartedAt = now
        }
    }

    public func finished(at now: Date) -> Shift {
        let minutes = min(Shift.maxMinutes, max(1, Int((workedSeconds(at: now) / 60).rounded())))
        return Shift(id: id, startedAt: startedAt, minutes: minutes, cashCents: total(.cash),
                     cardCents: total(.card), tipOutCents: total(.tipOut), workplaceId: workplaceId)
    }
}
