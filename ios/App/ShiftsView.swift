import Charts
import SwiftUI

struct PeriodHeader: View {
    @Environment(AppStore.self) private var store
    @Binding var kind: PeriodKind
    @Binding var night: Date

    private var range: DateInterval { store.calendar.period(kind, containing: night) }
    private var isCurrent: Bool { range.contains(store.calendar.night(of: Date())) }

    nonisolated static func title(_ range: DateInterval, _ kind: PeriodKind, _ cal: EarningsCalendar) -> String {
        switch kind {
        case .week: return dayRange(range.start, cal.add(days: -1, to: range.end))
        case .month: return range.start.formatted(.dateTime.month(.wide).year())
        case .year: return range.start.formatted(.dateTime.year())
        }
    }
    nonisolated static func dayRange(_ a: Date, _ b: Date) -> String {
        let sameMonth = Calendar.current.isDate(a, equalTo: b, toGranularity: .month)
        return a.formatted(.dateTime.month(.abbreviated).day()) + " – "
            + (sameMonth ? b.formatted(.dateTime.day()) : b.formatted(.dateTime.month(.abbreviated).day()))
    }

    var body: some View {
        VStack(spacing: 10) {
            ChipPicker(options: PeriodKind.allCases, selection: $kind) { $0.title }
            HStack {
                arrow("chevron.left", -1, "Earlier")
                Spacer()
                Text(Self.title(range, kind, store.calendar)).font(.headline).foregroundStyle(Palette.text)
                    .contentTransition(.numericText())
                Spacer()
                arrow("chevron.right", 1, "Later").disabled(isCurrent).opacity(isCurrent ? 0.3 : 1)
            }
        }
        .onChange(of: kind) { _, _ in if night > Date() { night = store.calendar.night(of: Date()) } }
    }

    private func arrow(_ symbol: String, _ by: Int, _ label: String) -> some View {
        Button {
            Haptic.tap()
            withAnimation(.snappy) { night = store.calendar.shift(kind, from: night, by: by) }
        } label: {
            Image(systemName: symbol).font(.body.weight(.semibold)).foregroundStyle(Palette.text)
                .frame(width: 48, height: 48).background(Palette.control, in: Circle()).contentShape(Circle())
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }
}

struct ShiftsView: View {
    @Environment(AppStore.self) private var store
    @State private var kind = PeriodKind.week
    @State private var night = Date()
    @State private var picked: Date?
    @State private var editing: Shift?
    @State private var adding = false

    var body: some View {
        let cal = store.calendar
        let anchor = cal.night(of: night)
        let shifts = cal.shifts(store.data.shifts, in: cal.period(kind, containing: anchor))
        let buckets = cal.buckets(store.data.shifts, kind: kind, containing: anchor)
        let selected = picked.flatMap { p in buckets.last { $0.start <= p } }
        let t = selected?.totals ?? Totals(shifts)

        ZStack {
            Backdrop(strength: 0.7)
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        Text("Shifts").font(.largeTitle.weight(.bold)).tracking(-0.8)
                        Spacer()
                        Button { adding = true } label: {
                            Image(systemName: "plus").font(.title3.weight(.semibold)).foregroundStyle(Palette.pillText)
                                .frame(width: 48, height: 48).background(Palette.pill, in: Circle())
                        }
                        .buttonStyle(PressStyle()).accessibilityLabel("Add a shift")
                    }
                    .foregroundStyle(Palette.text).padding(.top, 8)
                    PeriodHeader(kind: $kind, night: $night)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(selected.map { kind == .year ? $0.start.formatted(.dateTime.month(.wide)) : $0.start.formatted(.dateTime.weekday(.wide).month().day()) } ?? "Take-home")
                            .font(.subheadline).foregroundStyle(Palette.secondary)
                        BigAmount(cents: t.netCents, size: 52)
                        chart(buckets, selected: selected).padding(.top, 10)
                        SplitBar(cash: t.cashCents, card: t.cardCents).padding(.top, 14)
                    }
                    .glass()

                    HStack(spacing: 12) {
                        StatTile(title: "Per hour", value: t.hourlyCents.map { Money.string($0) } ?? "–", detail: "After tip-outs")
                        StatTile(title: "Hours", value: Rate.hoursText(minutes: t.minutes), detail: t.shifts == 1 ? "1 shift" : "\(t.shifts) shifts")
                    }
                    HStack(spacing: 12) {
                        StatTile(title: "Tip-outs", value: Money.string(t.tipOutCents, showCents: false),
                                 detail: t.tipsCents > 0 ? "\(Int((Double(t.tipOutCents) / Double(t.tipsCents) * 100).rounded()))% of tips" : "None yet")
                        if let best = cal.bestWeekday(store.data.shifts) {
                            StatTile(title: "Best night", value: cal.calendar.weekdaySymbols[best.weekday - 1], detail: "\(Money.string(best.averageCents, showCents: false)) on average")
                        } else {
                            StatTile(title: "Best night", value: "–", detail: "After a few shifts")
                        }
                    }

                    if shifts.isEmpty {
                        VStack(spacing: 14) {
                            Text("No shifts in this \(kind.rawValue)").font(.headline).foregroundStyle(Palette.text)
                            Button("Add a shift") { adding = true }.buttonStyle(.pill(.secondary))
                        }
                        .frame(maxWidth: .infinity).glass()
                    } else {
                        // Lazy because a year can hold hundreds of rows.
                        LazyVStack(spacing: 0) {
                            ForEach(shifts) { s in
                                if s.id != shifts.first?.id { RowDivider() }
                                Button { editing = s } label: { ShiftRow(shift: s) }.buttonStyle(PressStyle())
                            }
                        }
                        .glass(padding: 16)
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 28)
            }
            .scrollIndicators(.hidden).clearOfStatusBar()
        }
        .onChange(of: kind) { _, _ in picked = nil }
        .onChange(of: night) { _, _ in picked = nil }
        .sheet(item: $editing) { ShiftEditor(shift: $0, mode: .editing) }
        .sheet(isPresented: $adding) {
            let day = min(cal.night(of: Date()), max(cal.period(kind, containing: anchor).start, anchor))
            ShiftEditor(shift: Shift(startedAt: cal.calendar.date(bySettingHour: 17, minute: 0, second: 0, of: day) ?? day, minutes: 360,
                                     workplaceId: store.prefs.defaultWorkplaceId), mode: .adding)
        }
    }

    private func chart(_ buckets: [EarningsCalendar.Bucket], selected: EarningsCalendar.Bucket?) -> some View {
        let unit: Calendar.Component = kind == .year ? .month : .day
        return Chart(buckets) { b in
            let dim = selected == nil || selected?.id == b.id ? 1 : 0.35
            BarMark(x: .value("Date", b.start, unit: unit), y: .value("Tips", Double(b.totals.cashCents) / 100), width: .ratio(kind == .month ? 0.72 : 0.56))
                .foregroundStyle(Palette.cash).opacity(dim).cornerRadius(kind == .month ? 2 : 4)
            BarMark(x: .value("Date", b.start, unit: unit), y: .value("Tips", Double(b.totals.cardCents) / 100), width: .ratio(kind == .month ? 0.72 : 0.56))
                .foregroundStyle(Palette.card2).opacity(dim).cornerRadius(kind == .month ? 2 : 4)
        }
        .chartXSelection(value: $picked)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { v in
                AxisGridLine().foregroundStyle(Palette.hairline)
                AxisValueLabel { if let d = v.as(Double.self) { Text(Money.compact(Int(d * 100))).font(.footnote).foregroundStyle(Palette.tertiary) } }
            }
        }
        .chartXAxis {
            switch kind {
            case .week: AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true).font(.footnote).foregroundStyle(Palette.tertiary) }
            case .month: AxisMarks(values: .stride(by: .day, count: 7)) { _ in AxisValueLabel(format: .dateTime.day()).font(.footnote).foregroundStyle(Palette.tertiary) }
            case .year: AxisMarks(values: .stride(by: .month)) { _ in AxisValueLabel(format: .dateTime.month(.narrow), centered: true).font(.footnote).foregroundStyle(Palette.tertiary) }
            }
        }
        .frame(height: 180)
        .overlay {
            if buckets.allSatisfy({ $0.totals.tipsCents == 0 }) { Text("Nothing logged").font(.subheadline).foregroundStyle(Palette.tertiary) }
        }
    }
}
