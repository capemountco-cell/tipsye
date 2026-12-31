import SwiftUI

struct TaxesView: View {
    @Environment(AppStore.self) private var store
    @State private var kind = PeriodKind.month
    @State private var night = Date()
    @State private var settings = false
    @State private var csv: URL?

    var body: some View {
        let cal = store.calendar
        let anchor = cal.night(of: night)
        let range = cal.period(kind, containing: anchor)
        let estimator = TaxEstimator(prefs: store.prefs, calendar: cal)
        let s = estimator.summary(store.data.shifts, in: range)

        ZStack {
            Backdrop(strength: 0.7)
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        Text("Taxes").font(.largeTitle.weight(.bold)).tracking(-0.8)
                        Spacer()
                        Button { settings = true } label: {
                            Image(systemName: "slider.horizontal.3").font(.title3.weight(.semibold))
                                .frame(width: 48, height: 48).background(Palette.control, in: Circle())
                        }
                        .buttonStyle(PressStyle()).accessibilityLabel("Tax settings")
                    }
                    .foregroundStyle(Palette.text).padding(.top, 8)
                    PeriodHeader(kind: $kind, night: $night)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Estimated taxable tips").font(.subheadline).foregroundStyle(Palette.secondary)
                        BigAmount(cents: s.taxableCents, size: 56)
                        HStack(spacing: 12) {
                            Image(systemName: "lock.shield.fill").font(.title3).foregroundStyle(Palette.accent)
                            Text("Set aside about").foregroundStyle(Palette.secondary)
                            Spacer()
                            Text(Money.string(s.estimatedTaxCents, showCents: false)).font(.title2.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.accent)
                        }
                        .padding(.horizontal, 16).frame(minHeight: 60)
                        .background(Palette.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .padding(.top, 12)
                    }
                    .glass()

                    VStack(spacing: 0) {
                        ValueRow("Card tips", value: Money.string(s.totals.cardCents)) { KindIcon(kind: .card) }
                        RowDivider()
                        ValueRow("Cash you declared", value: Money.string(s.totals.declaredCashCents)) { KindIcon(kind: .cash) }
                        if s.undeclaredCashCents > 0 {
                            RowDivider()
                            ValueRow("Cash not declared", value: Money.string(s.undeclaredCashCents), detail: "Still taxable when you file") {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Palette.danger).frame(width: 40, height: 40)
                            }
                        }
                        RowDivider()
                        ValueRow("Tip-outs", value: "−" + Money.string(s.totals.tipOutCents)) { KindIcon(kind: .tipOut) }
                    }
                    .glass(padding: 16)

                    history(estimator, year: cal.period(.year, containing: anchor))

                    if let csv {
                        ShareLink(item: csv) { Label("Export all shifts (CSV)", systemImage: "square.and.arrow.up") }.buttonStyle(.pill(.secondary))
                    }
                    Text("An estimate to help you plan, using the rates you set. It isn’t tax advice. Tipped workers in the US generally report cash tips to their employer each month.")
                        .font(.footnote).foregroundStyle(Palette.tertiary).padding(.horizontal, 4)
                }
                .padding(.horizontal, 20).padding(.bottom, 28)
            }
            .scrollIndicators(.hidden).clearOfStatusBar()
        }
        .sheet(isPresented: $settings) { TaxSettings() }
        .task(id: store.data.allShifts) { csv = export() }
    }

    @ViewBuilder private func history(_ estimator: TaxEstimator, year: DateInterval) -> some View {
        let cal = store.calendar
        let months = cal.buckets(store.data.shifts, kind: .year, containing: year.start).filter { $0.totals.shifts > 0 }.reversed()
        if !months.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(year.start.formatted(.dateTime.year()) + " by month").font(.headline).foregroundStyle(Palette.text)
                    Spacer()
                    Text("Tax estimate").font(.footnote).foregroundStyle(Palette.tertiary)
                }
                .padding(.bottom, 6)
                ForEach(Array(months)) { m in
                    let s = estimator.summary(store.data.shifts, in: cal.period(.month, containing: m.start))
                    RowDivider()
                    Button { withAnimation(.snappy) { kind = .month; night = m.start } } label: {
                        ValueRow(m.start.formatted(.dateTime.month(.wide)), value: Money.string(s.estimatedTaxCents, showCents: false),
                                 detail: "\(Money.string(s.taxableCents, showCents: false)) taxable", chevron: true)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .glass(padding: 16)
        }
    }

    private func export() -> URL? {
        guard !store.data.shifts.isEmpty else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Tipsy shifts.csv")
        let text = CSVExport.shifts(store.data.shifts, workplaces: store.data.allWorkplaces)
        // The byte-order mark makes Excel read accents correctly.
        do { try Data(("\u{FEFF}" + text).utf8).write(to: url, options: .atomic); return url } catch { return nil }
    }
}

struct TaxSettings: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let p = store.prefs
        VStack(spacing: 14) {
            SheetHeader(title: "Tax settings")
            ScrollView {
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Income tax rate").font(.headline)
                        Text("Your federal bracket plus any state income tax.").font(.subheadline).foregroundStyle(Palette.secondary)
                        HStack {
                            stepButton("minus", -1, "Lower rate")
                            Spacer()
                            Text("\(Int(p.incomeTaxPercent))%").font(.system(size: 44, weight: .semibold)).monospacedDigit().contentTransition(.numericText())
                            Spacer()
                            stepButton("plus", 1, "Higher rate")
                        }
                    }
                    .glass()
                    VStack(spacing: 14) {
                        toggle("Social Security and Medicare", "Adds 7.65% on all tips", \.includePayrollTax)
                        RowDivider()
                        toggle("No tax on tips deduction", "For 2025 to 2028, up to $25,000 a year of reported tips can be free of federal income tax. High incomes get less, and many states still tax tips.", \.applyTipsDeduction)
                    }
                    .glass()
                }
                .foregroundStyle(Palette.text)
            }
        }
        .sheetBody()
    }

    private func toggle(_ title: String, _ detail: String, _ path: WritableKeyPath<Preferences, Bool>) -> some View {
        Toggle(isOn: Binding(get: { store.prefs[keyPath: path] }, set: { v in store.update { $0.updatePreferences { $0[keyPath: path] = v } } })) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.body.weight(.medium))
                Text(detail).font(.footnote).foregroundStyle(Palette.secondary)
            }
        }
        .frame(minHeight: 48)
    }
    private func stepButton(_ symbol: String, _ by: Double, _ label: String) -> some View {
        Button {
            Haptic.tap()
            withAnimation(.snappy) { store.update { $0.updatePreferences { $0.incomeTaxPercent = min(60, max(0, $0.incomeTaxPercent + by)) } } }
        } label: {
            Image(systemName: symbol).font(.title3.weight(.bold)).frame(width: 56, height: 56).background(Palette.control, in: Circle()).contentShape(Circle())
        }
        .buttonStyle(.plain).buttonRepeatBehavior(.enabled).accessibilityLabel(label)
    }
}
