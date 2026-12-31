import Foundation

public struct PoolMember: Codable, Identifiable, Equatable {
    public var id = UUID()
    public var name: String
    public var minutes: Int
    public var isMe: Bool
    public init(name: String, minutes: Int = 360, isMe: Bool = false) {
        self.name = name
        self.minutes = minutes
        self.isMe = isMe
    }
}

public struct TipPool: Codable, Equatable {
    public enum Mode: String, Codable, CaseIterable, Identifiable {
        case equal, hours
        public var id: String { rawValue }
        public var title: String { self == .equal ? "Split evenly" : "By hours" }
    }
    public var totalCents = 0
    public var mode = Mode.equal
    public var members = [PoolMember(name: "Me", isMe: true), PoolMember(name: "Teammate 1")]
    public init() {}

    /// Each member's share in cents, in member order. Shares always add up to the pool:
    /// leftover pennies go to the largest remainders first.
    public var shares: [Int] {
        let weights = members.map { mode == .equal ? 1 : max(0, $0.minutes) }
        let sum = weights.reduce(0, +)
        guard sum > 0, totalCents > 0 else { return members.map { _ in 0 } }
        var shares = weights.map { totalCents * $0 / sum }
        let left = totalCents - shares.reduce(0, +)
        let order = weights.indices.sorted {
            let a = totalCents * weights[$0] % sum, b = totalCents * weights[$1] % sum
            return a == b ? $0 < $1 : a > b
        }
        for i in order.prefix(left) { shares[i] += 1 }
        return shares
    }

    public var myShareCents: Int { zip(members, shares).reduce(0) { $0 + ($1.0.isMe ? $1.1 : 0) } }
    public var othersCents: Int { shares.reduce(0, +) - myShareCents }

    public mutating func addMember() {
        var n = members.filter { !$0.isMe }.count + 1
        while members.contains(where: { $0.name == "Teammate \(n)" }) { n += 1 }
        members.append(PoolMember(name: "Teammate \(n)"))
    }
}
