import SwiftUI
import UIKit

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

/// Midnight (aubergine and amber) in dark mode, Daylight (blue and white) in light mode.
enum Palette {
    private static func pair(_ dark: UIColor, _ light: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .light ? light : dark })
    }
    static let background = pair(UIColor(hex: 0x0B0710), UIColor(hex: 0xF2F5FC))
    static let raised = pair(UIColor(hex: 0x1D1426), .white)
    static let card = pair(UIColor(white: 1, alpha: 0.055), .white)
    static let control = pair(UIColor(white: 1, alpha: 0.08), UIColor(hex: 0x2F6BFF, alpha: 0.08))
    static let hairline = pair(UIColor(white: 1, alpha: 0.11), UIColor(hex: 0x0E1526, alpha: 0.08))
    static let text = pair(.white, UIColor(hex: 0x0E1526))
    static let secondary = pair(UIColor(white: 1, alpha: 0.68), UIColor(hex: 0x4C5670))
    static let tertiary = pair(UIColor(white: 1, alpha: 0.52), UIColor(hex: 0x626C85))
    static let accent = pair(UIColor(hex: 0xFFC766), UIColor(hex: 0x1F5BF0))
    static let pill = pair(.white, UIColor(hex: 0x1F5BF0))
    static let pillText = pair(.black, .white)
    static let danger = pair(UIColor(hex: 0xFF7A7A), UIColor(hex: 0xC92A2A))
    static let good = pair(UIColor(hex: 0x5FD6A0), UIColor(hex: 0x0B7A4F))

    // Checked for colour-blind separation and 3:1 contrast on both surfaces.
    static let cash = pair(UIColor(hex: 0xD08C1A), UIColor(hex: 0xB87400))
    static let card2 = pair(UIColor(hex: 0x7C83F5), UIColor(hex: 0x2F6BFF))
    static let tipOut = pair(UIColor(hex: 0xE0559A), UIColor(hex: 0xD6409F))
}

extension TipKind {
    var color: Color {
        switch self {
        case .cash: return Palette.cash
        case .card: return Palette.card2
        case .tipOut: return Palette.tipOut
        }
    }
    var symbol: String {
        switch self {
        case .cash: return "banknote.fill"
        case .card: return "creditcard.fill"
        case .tipOut: return "person.2.fill"
        }
    }
}
