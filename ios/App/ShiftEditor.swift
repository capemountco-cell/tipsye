import SwiftUI

struct ShiftRow: View {
    @Environment(AppStore.self) private var store
    var shift: Shift
    var body: some View {
        HStack(spacing: 14) {
            VStack(spacing: 0) {
                Text(shift.startedAt, format: .dateTime.weekday(.abbreviated)).font(.footnote).foregroundStyle(Palette.tertiary)
                Text(shift.startedAt, format: .dateTime.day()).font(.title3.weight(.semibold)).monospacedDigit()
            }
            .frame(width: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(store.data.workplace(shift.workplaceId)?.name ?? "Shift").font(.body.weight(.medium)).lineLimit(1)
                Text(Rate.hoursText(minutes: shift.minutes) + (shift.hourlyCents.map { " · \(Money.string($0, showCents: false)) an hour" } ?? ""))
                    .font(.footnote).foregroundStyle(Palette.secondary)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 2) {
                Text(Money.string(shift.netCents)).font(.body.weight(.semibold)).monospacedDigit()
                if shift.tipOutCents > 0 { Text("−\(Money.string(shift.tipOutCents, showCents: false)) out").font(.footnote).foregroundStyle(Palette.tertiary) }
            }
        }
        .foregroundStyle(Palette.text)
        .frame(minHeight: 64).contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Adds, finishes and edits shifts: three big amounts, hours, done.
struct ShiftEditor: View {
    enum Mode { case adding, finishing, editing }
    enum Field: String, Identifiable { case cash, card, tipOut, declared; var id: String { rawValue } }

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var shift: Shift
    var mode: Mode
    var onSaved: ((Shift) -> Void)?
    @State private var field: Field?
    @State private var deleting = false
    @FocusState private var notesFocused: Bool

    init(shift: Shift, mode: Mode, onSaved: ((Shift) -> Void)? = nil) {
        _shift = State(initialValue: shift)
        self.mode = mode
        self.onSaved = onSaved
    }

    private var title: String { mode == .adding ? "Add a shift" : mode == .finishing ? "Finish shift" : "Edit shift" }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: title).padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 10)
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 4) {
                        BigAmount(cents: shift.netCents, size: 64)
                        Text(shift.hourlyCents.map { "\(Money.string($0)) an hour" } ?? "Take-home").font(.title3.weight(.semibold)).foregroundStyle(Palette.accent)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 10)

                    VStack(spacing: 0) {
                        amountRow(.cash, .cash, shift.cashCents)
                        RowDivider()
                        amountRow(.card, .card, shift.cardCents)
                        RowDivider()
                        amountRow(.tipOut, .tipOut, shift.tipOutCents)
                    }
                    .padding(.vertical, 4).glass(padding: 14)

                    VStack(spacing: 14) {
                        HStack {
                            Text("Hours").font(.body.weight(.medium))
                            Spacer()
                            HoursStepper(minutes: $shift.minutes)
                        }
                        RowDivider()
                        DatePicker("Started", selection: $shift.startedAt, in: ...Date().addingTimeInterval(86_400)).font(.body.weight(.medium)).frame(minHeight: 44)
                        RowDivider()
                        HStack {
                            Text("Where").font(.body.weight(.medium))
                            Spacer()
                            WorkplaceMenu(selection: $shift.workplaceId)
                        }
                    }
                    .foregroundStyle(Palette.text).glass(padding: 16)

                    VStack(alignment: .leading, spacing: 8) {
                        if shift.cashCents > 0 {
                            Button { field = .declared } label: {
                                ValueRow("Cash you declare", value: shift.cashDeclaredCents == nil ? "All of it" : Money.string(shift.declaredCashCents),
                                         detail: "What you report to your employer", chevron: true)
                            }
                            .buttonStyle(PressStyle())
                            RowDivider()
                        }
                        TextField("Add a note", text: $shift.notes, axis: .vertical).focused($notesFocused)
                            .font(.body).lineLimit(1...6).frame(minHeight: 48)
                    }
                    .foregroundStyle(Palette.text).glass(padding: 16)

                    if mode == .editing {
                        Button("Delete shift") { deleting = true }.buttonStyle(.pill(.danger))
                            .confirmationDialog("Delete this shift?", isPresented: $deleting, titleVisibility: .visible) {
                                Button("Delete shift", role: .destructive) { store.update { $0.deleteShift(shift.id) }; dismiss() }
                            }
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 20)
            }
            .scrollDismissesKeyboard(.interactively)
            Button(mode == .finishing ? "Finish shift" : "Save shift", action: save).buttonStyle(.pill)
                .accessibilityIdentifier("save-shift")
                .padding(.horizontal, 20).padding(.vertical, 12)
        }
        .background(SheetBackground())
        .presentationDragIndicator(.visible).presentationCornerRadius(32)
        .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { notesFocused = false } } }
        .sheet(item: $field) { f in
            switch f {
            case .cash: AmountSheet(title: "Cash tips", cents: shift.cashCents) { shift.cashCents = $0 }
            case .card: AmountSheet(title: "Card tips", cents: shift.cardCents) { shift.cardCents = $0 }
            case .tipOut: AmountSheet(title: "Tip-out", detail: "What you paid to other staff", cents: shift.tipOutCents) { shift.tipOutCents = $0 }
            case .declared:
                AmountSheet(title: "Cash you declare", detail: "You made \(Money.string(shift.cashCents)) in cash this shift", cents: shift.declaredCashCents) {
                    shift.cashDeclaredCents = $0 >= shift.cashCents ? nil : $0
                }
            }
        }
    }

    private func amountRow(_ kind: TipKind, _ f: Field, _ cents: Int) -> some View {
        Button { Haptic.tap(); field = f } label: {
            ValueRow(kind == .tipOut ? "Tip-out" : "\(kind.title) tips", value: Money.string(cents), chevron: true) { KindIcon(kind: kind) }
        }
        .buttonStyle(PressStyle())
    }

    private func save() {
        Haptic.success()
        if mode == .finishing { store.complete(shift) } else { store.update { $0.save(shift) } }
        dismiss()
        if let onSaved {
            let saved = shift
            // Let the sheet finish closing before the summary opens.
            Task { try? await Task.sleep(for: .milliseconds(450)); onSaved(saved) }
        }
    }
}

/// Full-screen recap right after a shift.
struct ShiftSummary: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var shift: Shift
    @State private var shown = false

    /// Compared with the user's other shifts once there are a few.
    private var comparison: String? {
        let others = store.data.shifts.filter { $0.id != shift.id }
        guard others.count >= 3 else { return nil }
        let average = Totals(others).netCents / others.count
        let gap = shift.netCents - average
        if abs(gap) < 500 { return "Right on your average shift" }
        return "\(Money.string(abs(gap), showCents: false)) \(gap > 0 ? "above" : "below") your average shift"
    }

    var body: some View {
        ZStack {
            Backdrop(strength: 1.35)
            VStack(spacing: 0) {
                Spacer(minLength: 12)
                Eyebrow("Shift finished")
                Text("You take home").font(.title2.weight(.semibold)).foregroundStyle(Palette.secondary).padding(.top, 14)
                BigAmount(cents: shown ? shift.netCents : 0, size: 88).padding(.horizontal, 20)
                if let h = shift.hourlyCents {
                    Text("\(Money.string(h)) an hour").font(.title2.weight(.semibold)).foregroundStyle(Palette.accent)
                }
                if let comparison { Text(comparison).font(.body).foregroundStyle(Palette.secondary).padding(.top, 6) }
                Spacer(minLength: 16)
                VStack(spacing: 0) {
                    ValueRow("Cash tips", value: Money.string(shift.cashCents)) { KindIcon(kind: .cash) }
                    RowDivider()
                    ValueRow("Card tips", value: Money.string(shift.cardCents)) { KindIcon(kind: .card) }
                    RowDivider()
                    ValueRow("Tip-out", value: "−" + Money.string(shift.tipOutCents)) { KindIcon(kind: .tipOut) }
                    RowDivider()
                    ValueRow("Hours worked", value: Rate.hoursText(minutes: shift.minutes))
                    if let w = store.data.workplace(shift.workplaceId), w.hourlyWageCents > 0,
                       let all = Rate.hourly(cents: shift.netCents + Rate.wage(perHour: w.hourlyWageCents, minutes: shift.minutes), minutes: shift.minutes) {
                        RowDivider()
                        ValueRow("With your wage", value: "\(Money.string(all)) an hour")
                    }
                }
                .glass(padding: 16)
                Spacer(minLength: 20)
                Button("Done") { dismiss() }.buttonStyle(.pill)
            }
            .padding(.horizontal, 20).padding(.vertical, 16)
        }
        .onAppear {
            Haptic.success()
            withAnimation(.easeOut(duration: 0.7).delay(0.15)) { shown = true }
        }
    }
}
