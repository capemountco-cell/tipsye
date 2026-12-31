import SwiftUI

struct TonightView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @State private var finishing: Shift?
    @State private var adding = false
    @State private var editing: Shift?
    @State private var summary: Shift?
    @State private var workplace: UUID?

    var body: some View {
        @Bindable var router = router
        ZStack {
            Backdrop()
            ScrollView {
                VStack(spacing: 14) {
                    header
                    // Re-evaluated every 30 seconds so the hourly rate and the 4 AM rollover stay honest.
                    TimelineView(.periodic(from: .now, by: 30)) { context in
                        VStack(spacing: 14) {
                            if let active = store.data.active {
                                RunningShift(active: active, now: context.date) { finishing = store.data.active?.finished(at: Date()) }
                            } else {
                                idle(now: context.date)
                            }
                            overview(now: context.date)
                        }
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 28)
            }
            .scrollIndicators(.hidden).clearOfStatusBar()
        }
        .sheet(item: $router.logging) { LogTipSheet(kind: $0) }
        .sheet(item: $finishing) { shift in ShiftEditor(shift: shift, mode: .finishing) { summary = $0 } }
        .sheet(isPresented: $adding) { ShiftEditor(shift: newShift(), mode: .adding) { summary = $0 } }
        .sheet(item: $editing) { ShiftEditor(shift: $0, mode: .editing) }
        .fullScreenCover(item: $summary) { ShiftSummary(shift: $0) }
        .onAppear { if workplace == nil { workplace = store.prefs.defaultWorkplaceId } }
    }

    private var header: some View {
        HStack {
            Wordmark()
            Spacer()
            Button { router.open(.pool) } label: {
                HStack(spacing: 6) {
                    Image(systemName: "person.2.fill").foregroundStyle(Palette.accent)
                    Text("Split tips")
                }
                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.text)
                .padding(.horizontal, 16).frame(minHeight: 44)
                .background(Palette.control, in: Capsule()).overlay(Capsule().strokeBorder(Palette.hairline))
            }
            .buttonStyle(PressStyle())
        }
        .padding(.top, 8)
    }

    private func newShift() -> Shift {
        let cal = store.calendar
        let night = cal.night(of: Date())
        let five = cal.calendar.date(bySettingHour: 17, minute: 0, second: 0, of: night) ?? night
        return Shift(startedAt: five <= Date() ? five : cal.calendar.date(byAdding: .day, value: -1, to: five) ?? five,
                     minutes: 360, workplaceId: workplace ?? store.prefs.defaultWorkplaceId)
    }

    @ViewBuilder private func idle(now: Date) -> some View {
        let cal = store.calendar
        let night = cal.night(of: now)
        let today = cal.shifts(store.data.shifts, in: DateInterval(start: night, end: cal.add(days: 1, to: night)))
        let t = Totals(today)
        VStack(alignment: .leading, spacing: 6) {
            Eyebrow("Take-home tonight")
            BigAmount(cents: t.netCents, size: 84)
            Text(today.isEmpty ? night.formatted(.dateTime.weekday(.wide).month(.wide).day())
                 : "Made \(Money.string(t.tipsCents)), tipped out \(Money.string(t.tipOutCents))")
                .font(.body).foregroundStyle(Palette.secondary)
            if let h = t.hourlyCents {
                Text("\(Money.string(h)) an hour").font(.title3.weight(.semibold)).foregroundStyle(Palette.accent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 36).padding(.bottom, 18)

        VStack(spacing: 10) {
            if store.data.workplaces.count > 1 {
                HStack { WorkplaceMenu(selection: $workplace); Spacer() }
            }
            Button { Haptic.success(); store.startShift(workplaceId: workplace) } label: { Label("Start shift", systemImage: "play.fill") }.buttonStyle(.pill)
            Button("Add a finished shift") { adding = true }.buttonStyle(.pill(.secondary))
        }

        if !today.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(today) { s in
                    if s.id != today.first?.id { RowDivider() }
                    Button { editing = s } label: { ShiftRow(shift: s) }.buttonStyle(PressStyle())
                }
            }
            .glass(padding: 16)
        }
    }

    @ViewBuilder private func overview(now: Date) -> some View {
        let cal = store.calendar
        let night = cal.night(of: now)
        let week = Totals(cal.shifts(store.data.shifts, in: cal.period(.week, containing: night)))
        let month = Totals(cal.shifts(store.data.shifts, in: cal.period(.month, containing: night)))
        let running = store.data.active?.netCents ?? 0
        HStack(spacing: 12) {
            ForEach([("This week", week), ("This month", month)], id: \.0) { title, t in
                Button { router.tab = .shifts } label: {
                    StatTile(title: title, value: Money.string(t.netCents + running, showCents: false),
                             detail: t.hourlyCents.map { "\(Money.string($0, showCents: false)) an hour" } ?? (running > 0 ? "Including this shift" : "No shifts yet"))
                }
                .buttonStyle(PressStyle())
            }
        }
        Button { router.open(.paychecks) } label: { PaycheckPrompt(latest: store.data.paychecks.first) }.buttonStyle(PressStyle())
    }
}

struct PaycheckPrompt: View {
    var latest: Paycheck?
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: latest.map { $0.status.symbol } ?? "doc.text.magnifyingglass")
                .font(.title2.weight(.semibold)).foregroundStyle(latest.map { $0.status.color } ?? Palette.accent).frame(width: 34).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(latest.map { $0.headline } ?? "Is your paycheck right?").font(.body.weight(.semibold)).foregroundStyle(Palette.text)
                Text(latest.map { "Paycheck for \($0.rangeText)" } ?? "Compare your pay stub with the tips you logged")
                    .font(.subheadline).foregroundStyle(Palette.secondary).multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Palette.tertiary)
        }
        .glass(padding: 18)
        .accessibilityElement(children: .combine)
    }
}

private struct RunningShift: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    var active: ActiveShift
    var now: Date
    var onFinish: () -> Void
    @State private var discarding = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Circle().fill(active.isOnBreak ? Palette.tertiary : Palette.accent).frame(width: 8, height: 8)
                Eyebrow(active.isOnBreak ? "On break" : store.data.workplace(active.workplaceId)?.name ?? "On shift").lineLimit(1)
            }
            BigAmount(cents: active.netCents, size: 84).accessibilityIdentifier("net")
            HStack(spacing: 8) {
                Group {
                    if active.isOnBreak { Text(Duration.seconds(active.workedSeconds(at: now)).formatted(.time(pattern: .hourMinuteSecond))) }
                    else { Text(timerInterval: active.timerStart...active.timerStart.addingTimeInterval(7 * 86_400), countsDown: false) }
                }
                .monospacedDigit().foregroundStyle(Palette.text)
                Text("·").foregroundStyle(Palette.tertiary)
                Text(active.hourlyCents(at: now).map { "\(Money.string($0)) an hour" } ?? "Hourly rate after 15 min").foregroundStyle(Palette.accent)
            }
            .font(.title3.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 24).padding(.bottom, 8)

        HStack(spacing: 10) {
            ForEach(TipKind.allCases) { kind in
                Button { Haptic.tap(); router.logging = kind } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            KindIcon(kind: kind, size: 36)
                            Spacer(minLength: 0)
                            Image(systemName: "plus").font(.subheadline.weight(.bold)).foregroundStyle(Palette.tertiary)
                        }
                        Text(kind.title).font(.subheadline).foregroundStyle(Palette.secondary)
                        Text(Money.string(active.total(kind))).font(.title3.weight(.semibold)).monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(Palette.text)
                    }
                    .glass(padding: 14)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("\(kind.title), \(Money.string(active.total(kind))). Add.")
            }
        }

        VStack(alignment: .leading, spacing: 10) {
            Text("Quick cash").font(.subheadline).foregroundStyle(Palette.secondary)
            HStack(spacing: 8) {
                ForEach([1, 5, 10, 20], id: \.self) { n in
                    Button("+$\(n)") { Haptic.success(); store.log(.cash, cents: n * 100) }.buttonStyle(.pill(.secondary))
                }
            }
        }
        .padding(.vertical, 4)

        Button { router.logging = .card } label: { Label("Log a tip", systemImage: "plus") }.buttonStyle(.pill)
        HStack(spacing: 10) {
            Button { Haptic.tap(); store.update { $0.active?.toggleBreak(at: Date()) } } label: {
                Label(active.isOnBreak ? "Back to work" : "Take a break", systemImage: active.isOnBreak ? "play.fill" : "cup.and.saucer.fill")
            }
            Button(action: onFinish) { Label("Finish shift", systemImage: "stop.fill") }
        }
        .buttonStyle(.pill(.secondary))

        if active.entries.isEmpty {
            Button("Started by accident? Discard this shift") { discarding = true }
                .font(.subheadline).foregroundStyle(Palette.secondary).frame(minHeight: 44)
                .confirmationDialog("Discard this shift?", isPresented: $discarding, titleVisibility: .visible) {
                    Button("Discard shift", role: .destructive) { store.discardShift() }
                }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                Text("Logged this shift").font(.headline).padding(.bottom, 4)
                ForEach(active.entries.reversed()) { e in
                    RowDivider()
                    HStack(spacing: 12) {
                        KindIcon(kind: e.kind, size: 36)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(e.kind.title).font(.body.weight(.medium))
                            Text(e.date, format: .dateTime.hour().minute()).font(.footnote).foregroundStyle(Palette.tertiary)
                        }
                        Spacer()
                        Text((e.kind == .tipOut ? "−" : "") + Money.string(e.cents)).font(.body.weight(.semibold)).monospacedDigit()
                        Button { withAnimation(.snappy) { store.update { $0.active?.entries.removeAll { $0.id == e.id } } } } label: {
                            Image(systemName: "trash").font(.subheadline).foregroundStyle(Palette.tertiary).frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityLabel("Remove \(e.kind.title) \(Money.string(e.cents))")
                    }
                    .frame(minHeight: 58)
                }
            }
            .foregroundStyle(Palette.text).glass(padding: 18)
        }
    }
}

struct LogTipSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var kind: TipKind
    @State private var amount = AmountInput()

    var body: some View {
        VStack(spacing: 14) {
            SheetHeader(title: kind == .tipOut ? "Log a tip-out" : "Log a tip")
            if store.data.active == nil {
                Spacer()
                Text("Start a shift to log tips as you go.").font(.title3).foregroundStyle(Palette.secondary).multilineTextAlignment(.center)
                Spacer()
                Button("Start shift") { store.startShift() }.buttonStyle(.pill)
            } else {
                ChipPicker(options: TipKind.allCases, selection: $kind) { $0.title }
                Spacer(minLength: 0)
                AmountDisplay(amount: amount)
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    ForEach([5, 10, 20, 50], id: \.self) { n in
                        Button("+$\(n)") { Haptic.tap(); amount.add(cents: n * 100) }.buttonStyle(.pill(.secondary))
                    }
                }
                Keypad(amount: $amount)
                Button(amount.cents == 0 ? "Enter an amount" : "Add \(Money.string(amount.cents)) \(kind.title.lowercased())") {
                    Haptic.success()
                    store.log(kind, cents: amount.cents)
                    dismiss()
                }
                .buttonStyle(.pill).disabled(amount.cents == 0)
                .accessibilityIdentifier("add-tip")
            }
        }
        .sheetBody()
    }
}
