import Foundation

/// All money in Tipsy is an integer number of cents, so totals never drift.
public enum Money {
    public static func string(_ cents: Int, showCents: Bool? = nil) -> String {
        let magnitude = abs(cents)
        let dollars = magnitude / 100
        let rest = magnitude % 100
        let withCents = showCents ?? (rest != 0)
        let sign = cents < 0 ? "−" : ""
        let base = "\(sign)$\(grouped(withCents ? dollars : (magnitude + 50) / 100))"
        return withCents ? base + String(format: ".%02d", rest) : base
    }

    /// "$1.2k" style, for axis labels and tight widgets.
    public static func compact(_ cents: Int) -> String {
        let dollars = Double(abs(cents)) / 100
        let sign = cents < 0 ? "−" : ""
        if dollars >= 999.5 {
            let k = (dollars / 100).rounded() / 10
            return k == k.rounded() ? "\(sign)$\(Int(k))k" : "\(sign)$\(String(format: "%.1f", k))k"
        }
        return "\(sign)$\(Int(dollars.rounded()))"
    }

    /// Plain "1234.50" for CSV files.
    public static func plain(_ cents: Int) -> String {
        "\(cents < 0 ? "-" : "")\(abs(cents) / 100).\(String(format: "%02d", abs(cents) % 100))"
    }

    private static func grouped(_ value: Int) -> String {
        var out = ""
        for (i, ch) in String(value).reversed().enumerated() {
            if i > 0 && i % 3 == 0 { out.append(",") }
            out.append(ch)
        }
        return String(out.reversed())
    }
}

/// Text typed on the in-app keypad. "20" means twenty dollars, "20.5" means $20.50.
public struct AmountInput: Equatable {
    public private(set) var text: String
    public static let maxCents = 99_999_999

    public init(cents: Int = 0) {
        if cents <= 0 { text = "" }
        else if cents % 100 == 0 { text = String(cents / 100) }
        else { text = String(format: "%d.%02d", cents / 100, cents % 100) }
    }

    public var cents: Int {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        let dollars = Int(parts.first ?? "") ?? 0
        var fraction = parts.count > 1 ? String(parts[1]) : ""
        while fraction.count < 2 { fraction += "0" }
        return dollars * 100 + (Int(fraction) ?? 0)
    }

    public var display: String {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        let whole = Money.string((Int(parts.first ?? "") ?? 0) * 100, showCents: false)
        return parts.count > 1 ? whole + "." + parts[1] : whole
    }

    public mutating func append(digit: Int) {
        guard (0...9).contains(digit) else { return }
        if let dot = text.firstIndex(of: ".") {
            guard text.distance(from: dot, to: text.endIndex) <= 2 else { return }
        } else if text == "0" {
            text = ""
        }
        var next = self
        next.text += String(digit)
        if next.cents <= Self.maxCents { self = next }
    }

    public mutating func appendDot() {
        guard !text.contains(".") else { return }
        text = (text.isEmpty ? "0" : text) + "."
    }

    public mutating func deleteLast() { if !text.isEmpty { text.removeLast() } }

    public mutating func add(cents extra: Int) {
        self = AmountInput(cents: min(Self.maxCents, max(0, cents + extra)))
    }
}
