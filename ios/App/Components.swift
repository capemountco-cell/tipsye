import SwiftUI

/// Slow coloured glow behind every screen.
struct Backdrop: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @State private var drift = false
    /// Hero screens glow more than list screens.
    var strength = 1.0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                Palette.background
                glow(scheme == .dark ? 0xFFB040 : 0x5C95FF, 0.30, w * 1.5).position(x: w * 0.95, y: h * (drift ? 0.02 : 0.08))
                glow(scheme == .dark ? 0x8A3FFC : 0x9DBDFF, 0.28, w * 1.6).position(x: w * (drift ? 0.02 : 0.12), y: h * 0.38)
                glow(scheme == .dark ? 0xE0559A : 0xBFD4FF, 0.16, w * 1.5).position(x: w * 0.85, y: h * (drift ? 0.92 : 0.84))
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) { drift = true }
        }
    }

    private func glow(_ hex: UInt32, _ alpha: Double, _ size: CGFloat) -> some View {
        let c = Color(uiColor: UIColor(hex: hex))
        return RadialGradient(colors: [c.opacity(alpha * strength), c.opacity(alpha * strength * 0.35), .clear], center: .center, startRadius: 0, endRadius: size / 2)
            .frame(width: size, height: size)
    }
}

struct Wordmark: View {
    var body: some View {
        Text("TIPSY")
            .font(.system(size: 24, weight: .black).width(.compressed)).tracking(0.5)
            .foregroundStyle(Palette.pillText)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Palette.pill)
            .accessibilityLabel("Tipsy")
            .accessibilityAddTraits(.isHeader)
    }
}

struct Eyebrow: View {
    var text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.footnote.weight(.semibold)).textCase(.uppercase).tracking(1.8).foregroundStyle(Palette.tertiary)
    }
}

struct Glass: ViewModifier {
    var padding: CGFloat
    func body(content: Content) -> some View {
        content.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Palette.hairline, lineWidth: 1))
    }
}
extension View {
    func glass(padding: CGFloat = 20) -> some View { modifier(Glass(padding: padding)) }
    /// Fades scrolling content out before it reaches the clock or the back button.
    func clearOfStatusBar() -> some View {
        mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 8)
                Color.black
            }
            .ignoresSafeArea(edges: .bottom)
        }
    }
    func screenTitleBar() -> some View {
        toolbarBackground(.hidden, for: .navigationBar).navigationBarTitleDisplayMode(.inline)
    }
}

struct PillButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, ghost, danger }
    var kind = Kind.primary
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = Capsule()
        configuration.label
            .font(.body.weight(.semibold))
            .lineLimit(1).minimumScaleFactor(0.75)
            .foregroundStyle(kind == .primary ? Palette.pillText : kind == .danger ? Palette.danger : kind == .ghost ? Palette.secondary : Palette.text)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: kind == .primary ? 56 : 52)
            .background {
                if kind == .primary { shape.fill(Palette.pill) }
                else if kind != .ghost { shape.fill(Palette.control).overlay(shape.strokeBorder(Palette.hairline)) }
            }
            .contentShape(shape)
            .opacity(enabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
extension ButtonStyle where Self == PillButtonStyle {
    static var pill: PillButtonStyle { PillButtonStyle() }
    static func pill(_ kind: PillButtonStyle.Kind) -> PillButtonStyle { PillButtonStyle(kind: kind) }
}

/// Whole-card buttons dip slightly when pressed.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Equal-width pills for choosing one of a few things.
struct ChipPicker<T: Hashable>: View {
    var options: [T]
    @Binding var selection: T
    var title: (T) -> String

    var body: some View {
        HStack(spacing: 8) {
            ForEach(options, id: \.self) { option in
                let on = option == selection
                Button {
                    Haptic.tap()
                    withAnimation(.snappy) { selection = option }
                } label: {
                    Text(title(option)).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                        .foregroundStyle(on ? Palette.pillText : Palette.secondary)
                        .padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 46)
                        .background(on ? Palette.pill : Palette.control, in: Capsule())
                        .overlay(Capsule().strokeBorder(Palette.hairline, lineWidth: on ? 0 : 1))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

struct BigAmount: View {
    var cents: Int
    var size: CGFloat = 68
    var showCents: Bool?
    var body: some View {
        Text(Money.string(cents, showCents: showCents))
            .font(.system(size: size, weight: .semibold)).tracking(-size * 0.035).monospacedDigit()
            .lineLimit(1).minimumScaleFactor(0.45)
            .contentTransition(.numericText(value: Double(cents)))
            .animation(.snappy, value: cents)
            .foregroundStyle(Palette.text)
    }
}

struct KindIcon: View {
    var kind: TipKind
    var size: CGFloat = 40
    var body: some View {
        Image(systemName: kind.symbol).font(.system(size: size * 0.4, weight: .semibold)).foregroundStyle(kind.color)
            .frame(width: size, height: size)
            .background(kind.color.opacity(0.16), in: RoundedRectangle(cornerRadius: size * 0.32, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct StatTile: View {
    var title: String
    var value: String
    var detail: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline).foregroundStyle(Palette.secondary)
            Text(value).font(.title2.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(Palette.text)
            if let detail { Text(detail).font(.footnote).foregroundStyle(Palette.tertiary).lineLimit(1).minimumScaleFactor(0.8) }
        }
        .glass(padding: 16)
        .accessibilityElement(children: .combine)
    }
}

/// Label on the left, value on the right, always tall enough to tap.
struct ValueRow<Icon: View>: View {
    var title: String
    var value: String
    var detail: String?
    var chevron = false
    var icon: Icon

    init(_ title: String, value: String, detail: String? = nil, chevron: Bool = false, @ViewBuilder icon: () -> Icon) {
        self.title = title
        self.value = value
        self.detail = detail
        self.chevron = chevron
        self.icon = icon()
    }
    var body: some View {
        HStack(spacing: 12) {
            icon
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.medium)).foregroundStyle(Palette.text)
                if let detail { Text(detail).font(.footnote).foregroundStyle(Palette.tertiary) }
            }
            Spacer(minLength: 8)
            Text(value).font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.text).lineLimit(1).minimumScaleFactor(0.7)
            if chevron { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Palette.tertiary).accessibilityHidden(true) }
        }
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
extension ValueRow where Icon == EmptyView {
    init(_ title: String, value: String, detail: String? = nil, chevron: Bool = false) {
        self.init(title, value: value, detail: detail, chevron: chevron) { EmptyView() }
    }
}

struct RowDivider: View {
    var body: some View { Rectangle().fill(Palette.hairline).frame(height: 1) }
}

/// Proportion of cash to card, with the numbers written out.
struct SplitBar: View {
    var cash: Int
    var card: Int
    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { geo in
                let total = cash + card
                let gap: CGFloat = cash > 0 && card > 0 ? 2 : 0
                HStack(spacing: gap) {
                    if total == 0 { Capsule().fill(Palette.control) }
                    if cash > 0 { Rectangle().fill(Palette.cash).frame(width: max(6, (geo.size.width - gap) * CGFloat(cash) / CGFloat(max(total, 1)))) }
                    if card > 0 { Rectangle().fill(Palette.card2) }
                }
                .clipShape(Capsule())
            }
            .frame(height: 12)
            HStack {
                part(.cash, cash)
                Spacer()
                part(.card, card)
            }
        }
        .accessibilityElement(children: .combine)
    }
    private func part(_ kind: TipKind, _ cents: Int) -> some View {
        let total = cash + card
        return HStack(spacing: 8) {
            Circle().fill(kind.color).frame(width: 10, height: 10)
            Text(kind.title).foregroundStyle(Palette.secondary)
            Text(Money.string(cents, showCents: false)).fontWeight(.semibold).foregroundStyle(Palette.text)
            if total > 0 { Text("\(Int((Double(cents) / Double(total) * 100).rounded()))%").foregroundStyle(Palette.tertiary) }
        }
        .font(.subheadline).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
    }
}

/// − value + with 52-point buttons that repeat when held.
struct HoursStepper: View {
    @Binding var minutes: Int
    var body: some View {
        HStack(spacing: 10) {
            step("minus", -15, "Less time")
            Text(Rate.hoursText(minutes: minutes)).font(.title3.weight(.semibold)).monospacedDigit()
                .frame(minWidth: 92).contentTransition(.numericText()).animation(.snappy, value: minutes)
            step("plus", 15, "More time")
        }
        .foregroundStyle(Palette.text)
    }
    private func step(_ symbol: String, _ by: Int, _ label: String) -> some View {
        Button {
            // Snap to quarter hours: 4h 07m goes to 4h 15m or 4h.
            let next = by > 0 ? (minutes / 15 + 1) * 15 : (minutes % 15 == 0 ? minutes - 15 : minutes / 15 * 15)
            minutes = min(24 * 60, max(0, next))
            Haptic.tap()
        } label: {
            Image(systemName: symbol).font(.body.weight(.bold)).frame(width: 52, height: 52)
                .background(Palette.control, in: Circle()).overlay(Circle().strokeBorder(Palette.hairline)).contentShape(Circle())
        }
        .buttonStyle(.plain).buttonRepeatBehavior(.enabled).accessibilityLabel(label)
    }
}

// MARK: Keypad

struct Keypad: View {
    @Binding var amount: AmountInput
    var body: some View {
        VStack(spacing: 8) {
            ForEach([[1, 2, 3], [4, 5, 6], [7, 8, 9]], id: \.self) { row in
                HStack(spacing: 8) { ForEach(row, id: \.self) { n in key("\(n)") { amount.append(digit: n) } } }
            }
            HStack(spacing: 8) {
                key(".", label: "Decimal point") { amount.appendDot() }
                key("0") { amount.append(digit: 0) }
                key(nil, label: "Delete") { amount.deleteLast() }
            }
        }
    }
    private func key(_ text: String?, label: String? = nil, action: @escaping () -> Void) -> some View {
        Button { Haptic.tap(); action() } label: {
            Group {
                if let text { Text(text).font(.system(size: 28, weight: .medium)) } else { Image(systemName: "delete.left").font(.system(size: 22, weight: .medium)) }
            }
            .foregroundStyle(Palette.text)
            .frame(maxWidth: .infinity, minHeight: 50, maxHeight: 66)
            .background(Palette.control, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label ?? text ?? "")
    }
}

/// Bottom sheet for entering one amount.
struct AmountSheet: View {
    @Environment(\.dismiss) private var dismiss
    var title: String
    var detail: String?
    var button: String
    var allowsZero: Bool
    var onSave: (Int) -> Void
    @State private var amount: AmountInput

    init(title: String, detail: String? = nil, cents: Int = 0, button: String = "Done", allowsZero: Bool = true, onSave: @escaping (Int) -> Void) {
        self.title = title
        self.detail = detail
        self.button = button
        self.allowsZero = allowsZero
        self.onSave = onSave
        _amount = State(initialValue: AmountInput(cents: cents))
    }

    var body: some View {
        VStack(spacing: 16) {
            SheetHeader(title: title)
            Spacer(minLength: 0)
            AmountDisplay(amount: amount)
            if let detail { Text(detail).font(.subheadline).foregroundStyle(Palette.secondary).multilineTextAlignment(.center) }
            Spacer(minLength: 0)
            Keypad(amount: $amount)
            Button(button) {
                Haptic.success()
                onSave(amount.cents)
                dismiss()
            }
            .buttonStyle(.pill).disabled(!allowsZero && amount.cents == 0)
        }
        .sheetBody()
    }
}

struct AmountDisplay: View {
    var amount: AmountInput
    var body: some View {
        Text(amount.display).font(.system(size: 76, weight: .semibold)).tracking(-2.5).monospacedDigit()
            .lineLimit(1).minimumScaleFactor(0.4)
            .foregroundStyle(amount.text.isEmpty ? Palette.tertiary : Palette.text)
            .contentTransition(.numericText()).animation(.snappy(duration: 0.2), value: amount)
            .accessibilityIdentifier("amount")
    }
}

struct SheetHeader: View {
    @Environment(\.dismiss) private var dismiss
    var title: String
    var body: some View {
        HStack {
            Text(title).font(.title2.weight(.bold)).tracking(-0.4).foregroundStyle(Palette.text).accessibilityAddTraits(.isHeader)
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.subheadline.weight(.bold)).foregroundStyle(Palette.secondary)
                    .frame(width: 44, height: 44).background(Palette.control, in: Circle()).contentShape(Circle())
            }
            .buttonStyle(.plain).accessibilityLabel("Close")
        }
    }
}

extension View {
    func sheetBody() -> some View {
        padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(SheetBackground())
            .presentationDragIndicator(.visible).presentationCornerRadius(32)
    }
}

struct SheetBackground: View {
    var body: some View {
        ZStack {
            Palette.background
            LinearGradient(colors: [Palette.raised, Palette.raised.opacity(0)], startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
    }
}

/// Pill that opens a menu of workplaces.
struct WorkplaceMenu: View {
    @Environment(AppStore.self) private var store
    @Binding var selection: UUID?
    var noneTitle = "No workplace"
    var body: some View {
        Menu {
            Picker("Workplace", selection: $selection) {
                Text(noneTitle).tag(UUID?.none)
                ForEach(store.data.workplaces) { Text($0.name).tag(UUID?.some($0.id)) }
                // Keep showing a workplace that was removed after this record was made.
                if let w = store.data.workplace(selection), w.deletedAt != nil { Text(w.name).tag(UUID?.some(w.id)) }
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "mappin.and.ellipse").foregroundStyle(Palette.accent)
                Text(store.data.workplace(selection)?.name ?? noneTitle).lineLimit(1)
                Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Palette.tertiary)
            }
            .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.text)
            .padding(.horizontal, 16).frame(minHeight: 46)
            .background(Palette.control, in: Capsule()).overlay(Capsule().strokeBorder(Palette.hairline))
        }
        .accessibilityLabel("Workplace: \(store.data.workplace(selection)?.name ?? noneTitle)")
    }
}
