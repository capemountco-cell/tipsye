import SwiftUI

extension Paycheck.Status {
    var symbol: String { self == .matches ? "checkmark.seal.fill" : self == .short ? "exclamationmark.triangle.fill" : "plus.circle.fill" }
    var color: Color { self == .matches ? Palette.good : self == .short ? Palette.danger : Palette.accent }
}
extension Paycheck {
    var headline: String {
        switch status {
        case .matches: return "Your paycheck adds up"
        case .short: return "\(Money.string(missingCents)) may be missing"
        case .over: return "\(Money.string(-missingCents)) more than expected"
        }
    }
    var rangeText: String { PeriodHeader.dayRange(periodStart, periodEnd) }
}

struct PaychecksView: View {
    @Environment(AppStore.self) private var store
    @State private var editing: Paycheck?

    var body: some View {
        let checks = store.data.paychecks
        ZStack {
            Backdrop(strength: 0.7)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageTitle("Paycheck check", "Compare the tips on your pay stub with what you logged.")
                    Button { editing = draft() } label: { Label("Check a paycheck", systemImage: "doc.text.magnifyingglass") }.buttonStyle(.pill)
                    let short = checks.filter { $0.status == .short }
                    if short.count > 1 {
                        StatTile(title: "Possibly missing in total", value: Money.string(short.reduce(0) { $0 + $1.missingCents }), detail: "Across \(short.count) paychecks")
                    }
                    ForEach(checks) { c in
                        Button { editing = c } label: { PaycheckPrompt(latest: c) }.buttonStyle(PressStyle())
                    }
                    if checks.isEmpty {
                        Text("Checks you save show up here, so you have a record if you need to raise it with your manager.")
                            .font(.subheadline).foregroundStyle(Palette.secondary).padding(.top, 4)
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 28)
            }
            .clearOfStatusBar()
        }
        .screenTitleBar()
        .sheet(item: $editing) { PaycheckEditor(check: $0) }
    }

    private func draft() -> Paycheck {
        let f = store.prefs.payFrequency
        let place = store.prefs.defaultWorkplaceId
        let last = store.data.paychecks.first { $0.frequency == f && $0.workplaceId == place }
        let p = store.calendar.lastPayPeriod(f, today: Date(), previousEnd: last?.periodEnd)
        return Paycheck(frequency: f, periodStart: p.start, periodEnd: p.end, workplaceId: place)
    }
}

struct PaycheckEditor: View {
    enum Field: String, Identifiable { case actual, adjustment; var id: String { rawValue } }
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var check: Paycheck
    @State private var field: Field?
    @State private var entered = false
    @State private var deleting = false
    @FocusState private var notesFocused: Bool

    init(check: Paycheck) { _check = State(initialValue: check) }

    private var isSaved: Bool { store.data.paychecks.contains { $0.id == check.id } }
    private var covered: [Shift] { store.calendar.shifts(store.data.shifts, from: check.periodStart, through: check.periodEnd, workplace: check.workplaceId) }
    private var logged: Totals { Totals(covered) }
    private var isStale: Bool {
        let t = logged
        return check.cardCents != t.cardCents || check.cashReportedCents != t.declaredCashCents || check.tipOutCents != t.tipOutCents
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: isSaved ? "Paycheck" : "Check a paycheck").padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 10)
            ScrollView {
                VStack(spacing: 14) {
                    if entered { result }
                    period
                    VStack(alignment: .leading, spacing: 0) {
                        Text("What you logged").font(.headline)
                        Text(covered.count == 1 ? "1 shift in this pay period" : "\(covered.count) shifts in this pay period")
                            .font(.subheadline).foregroundStyle(Palette.secondary).padding(.top, 2).padding(.bottom, 8)
                        ValueRow("Card tips", value: Money.string(check.cardCents)) { KindIcon(kind: .card) }
                        RowDivider()
                        toggleRow(.cash, "Cash you declared", check.cashReportedCents, "Listed on my pay stub", $check.includeCash)
                        RowDivider()
                        toggleRow(.tipOut, "Tip-outs", -check.tipOutCents, "Taken out through payroll", $check.includeTipOuts)
                        RowDivider()
                        Button { field = .adjustment } label: {
                            ValueRow("Fees or corrections", value: (check.adjustmentCents > 0 ? "+" : "") + Money.string(check.adjustmentCents), detail: "Such as card processing fees", chevron: true)
                        }
                        .buttonStyle(PressStyle())
                        RowDivider()
                        HStack {
                            Text("Your stub should show").font(.body.weight(.semibold))
                            Spacer()
                            Text(Money.string(check.expectedCents)).font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(Palette.accent)
                        }
                        .frame(minHeight: 60).accessibilityElement(children: .combine)
                        if isStale {
                            Button("Update from your shifts") { recalculate() }.buttonStyle(.pill(.secondary))
                        }
                    }
                    .foregroundStyle(Palette.text).glass(padding: 18)

                    Button { field = .actual } label: {
                        ValueRow("Tips on your pay stub", value: entered ? Money.string(check.actualCents) : "Enter", chevron: true)
                    }
                    .buttonStyle(PressStyle()).glass(padding: 14)

                    TextField("Add a note", text: $check.notes, axis: .vertical).focused($notesFocused).lineLimit(1...6)
                        .frame(minHeight: 48).foregroundStyle(Palette.text).glass(padding: 14)

                    if isSaved {
                        ShareLink(item: shareText) { Label("Share this comparison", systemImage: "square.and.arrow.up") }.buttonStyle(.pill(.secondary))
                        Button("Delete") { deleting = true }.buttonStyle(.pill(.danger))
                            .confirmationDialog("Delete this comparison?", isPresented: $deleting, titleVisibility: .visible) {
                                Button("Delete", role: .destructive) { store.update { $0.deletePaycheck(check.id) }; dismiss() }
                            }
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 20)
            }
            .scrollDismissesKeyboard(.interactively)
            Button(entered ? "Save" : "Enter tips on your pay stub") {
                if entered {
                    Haptic.success()
                    store.update { d in
                        d.save(check)
                        d.updatePreferences { $0.payFrequency = check.frequency }
                    }
                    dismiss()
                } else { field = .actual }
            }
            .buttonStyle(.pill).padding(.horizontal, 20).padding(.vertical, 12)
        }
        .background(SheetBackground())
        .presentationDragIndicator(.visible).presentationCornerRadius(32)
        .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { notesFocused = false } } }
        .onAppear {
            entered = isSaved
            if !isSaved { recalculate() }
        }
        .sheet(item: $field) { f in
            switch f {
            case .actual:
                AmountSheet(title: "Tips on your pay stub", detail: "Add up every tips line for this pay period", cents: check.actualCents) { cents in
                    withAnimation(.snappy) { check.actualCents = cents; entered = true }
                    if check.status == .short { Haptic.warning() }
                }
            case .adjustment: AdjustmentSheet(cents: $check.adjustmentCents)
            }
        }
    }

    private var result: some View {
        let status = check.status
        return VStack(alignment: .leading, spacing: 10) {
            Label(status == .short ? "Your paycheck looks short" : status == .matches ? "Your paycheck adds up" : "Your paycheck shows more than you logged", systemImage: status.symbol)
                .font(.headline).foregroundStyle(status.color)
            BigAmount(cents: abs(check.missingCents), size: 60, showCents: status == .matches ? nil : true)
            Text(status == .short ? "potentially missing" : status == .matches ? "difference, within a dollar" : "over. You may have missed logging a shift.")
                .font(.body).foregroundStyle(Palette.secondary)
            RowDivider().padding(.vertical, 4)
            HStack {
                VStack(alignment: .leading) { Text("Expected").foregroundStyle(Palette.secondary); Text(Money.string(check.expectedCents)).font(.title3.weight(.semibold)) }
                Spacer()
                VStack(alignment: .trailing) { Text("On your stub").foregroundStyle(Palette.secondary); Text(Money.string(check.actualCents)).font(.title3.weight(.semibold)) }
            }
            .font(.subheadline).monospacedDigit().foregroundStyle(Palette.text)
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading)
        .background(status.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(status.color.opacity(0.35)))
    }

    private var period: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Pay period").font(.headline)
                Spacer()
                Menu {
                    Picker("Pay schedule", selection: $check.frequency) { ForEach(PayFrequency.allCases) { Text($0.title).tag($0) } }
                } label: {
                    HStack(spacing: 6) { Text(check.frequency.title); Image(systemName: "chevron.down").font(.footnote.weight(.semibold)) }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.text)
                        .padding(.horizontal, 16).frame(minHeight: 46).background(Palette.control, in: Capsule())
                }
                .accessibilityLabel("Pay schedule: \(check.frequency.title)")
            }
            DatePicker("From", selection: $check.periodStart, displayedComponents: .date).frame(minHeight: 44)
            DatePicker("To", selection: $check.periodEnd, in: check.periodStart..., displayedComponents: .date).frame(minHeight: 44)
            if !store.data.workplaces.isEmpty { WorkplaceMenu(selection: $check.workplaceId, noneTitle: "All workplaces") }
            if store.calendar.calendar.startOfDay(for: check.periodEnd) >= store.calendar.night(of: Date()) {
                Label("This pay period hasn’t ended yet", systemImage: "clock").font(.subheadline).foregroundStyle(Palette.accent)
            }
        }
        .foregroundStyle(Palette.text).glass(padding: 18)
        .onChange(of: check.frequency) { _, f in
            guard f != .custom else { return }
            let p = store.calendar.lastPayPeriod(f, today: Date())
            check.periodStart = p.start
            check.periodEnd = p.end
            recalculate()
        }
        .onChange(of: check.periodStart) { _, start in
            if check.frequency != .custom || check.periodEnd < start { check.periodEnd = store.calendar.payPeriodEnd(from: start, check.frequency) }
            recalculate()
        }
        .onChange(of: check.periodEnd) { _, _ in recalculate() }
        .onChange(of: check.workplaceId) { _, _ in recalculate() }
    }

    private func toggleRow(_ kind: TipKind, _ title: String, _ cents: Int, _ label: String, _ on: Binding<Bool>) -> some View {
        VStack(spacing: 0) {
            ValueRow(title, value: Money.string(cents)) { KindIcon(kind: kind) }.opacity(on.wrappedValue ? 1 : 0.5)
            Toggle(label, isOn: on).font(.subheadline).foregroundStyle(Palette.secondary).padding(.leading, 52).frame(minHeight: 48)
        }
    }

    private func recalculate() {
        let t = logged
        withAnimation(.snappy) {
            check.cardCents = t.cardCents
            check.cashReportedCents = t.declaredCashCents
            check.tipOutCents = t.tipOutCents
        }
    }

    private var shareText: String {
        var lines = ["Tips for \(check.rangeText)"]
        if let w = store.data.workplace(check.workplaceId) { lines[0] += " at \(w.name)" }
        lines.append("Card tips logged: \(Money.string(check.cardCents))")
        if check.includeCash { lines.append("Cash tips declared: \(Money.string(check.cashReportedCents))") }
        if check.includeTipOuts { lines.append("Tip-outs: \(Money.string(-check.tipOutCents))") }
        if check.adjustmentCents != 0 { lines.append("Fees or corrections: \(Money.string(check.adjustmentCents))") }
        lines.append("Expected on pay stub: \(Money.string(check.expectedCents))")
        lines.append("Shown on pay stub: \(Money.string(check.actualCents))")
        lines.append(check.status == .matches ? "These match." : "Difference: \(Money.string(check.missingCents))")
        return lines.joined(separator: "\n")
    }
}

private struct AdjustmentSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var cents: Int
    @State private var amount = AmountInput()
    @State private var lowers = true

    var body: some View {
        VStack(spacing: 16) {
            SheetHeader(title: "Fees or corrections")
            ChipPicker(options: [true, false], selection: $lowers) { $0 ? "Lowers my tips" : "Raises my tips" }
            Spacer(minLength: 0)
            AmountDisplay(amount: amount)
            Spacer(minLength: 0)
            Keypad(amount: $amount)
            Button("Done") { cents = lowers ? -amount.cents : amount.cents; dismiss() }.buttonStyle(.pill)
        }
        .sheetBody()
        .onAppear { amount = AmountInput(cents: abs(cents)); lowers = cents <= 0 }
    }
}
