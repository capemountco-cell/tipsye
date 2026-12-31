import SwiftUI

struct PageTitle: View {
    var title: String
    var detail: String?
    init(_ title: String, _ detail: String? = nil) { self.title = title; self.detail = detail }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.largeTitle.weight(.bold)).tracking(-0.8).foregroundStyle(Palette.text).accessibilityAddTraits(.isHeader)
            if let detail { Text(detail).font(.body).foregroundStyle(Palette.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 4)
    }
}

struct MoreView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.morePath) {
            ZStack {
                Backdrop(strength: 0.7)
                ScrollView {
                    VStack(spacing: 14) {
                        PageTitle("More").padding(.top, 8)
                        VStack(spacing: 0) {
                            link(.paychecks, "Paycheck check", "Is your pay stub right?", "doc.text.magnifyingglass")
                            RowDivider()
                            link(.pool, "Tip-out calculator", "Split a tip pool between the crew", "person.2.fill")
                        }
                        .glass(padding: 14)
                        VStack(spacing: 0) {
                            link(.workplaces, "Workplaces", store.data.workplaces.isEmpty ? "Add where you work" : store.data.workplaces.map(\.name).joined(separator: ", "), "mappin.and.ellipse")
                            RowDivider()
                            link(.preferences, "Preferences", "Look, week start, records", "slider.horizontal.3")
                            RowDivider()
                            link(.account, "Backup and sync", store.session?.email ?? "Off", "icloud.fill")
                        }
                        .glass(padding: 14)
                        Text("Tipsy \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")\nNo ads, no tracking. Your records are only sent anywhere if you turn on backup.")
                            .font(.footnote).foregroundStyle(Palette.tertiary).multilineTextAlignment(.center).padding(.top, 8)
                    }
                    .padding(.horizontal, 20).padding(.bottom, 28)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Router.MorePage.self) { page in
                switch page {
                case .paychecks: PaychecksView()
                case .pool: TipPoolView()
                case .workplaces: WorkplacesView()
                case .preferences: PreferencesView()
                case .account: AccountView()
                }
            }
        }
    }

    private func link(_ page: Router.MorePage, _ title: String, _ detail: String, _ symbol: String) -> some View {
        NavigationLink(value: page) {
            HStack(spacing: 14) {
                Image(systemName: symbol).font(.body.weight(.semibold)).foregroundStyle(Palette.accent)
                    .frame(width: 44, height: 44).background(Palette.accent.opacity(0.13), in: RoundedRectangle(cornerRadius: 14, style: .continuous)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body.weight(.semibold)).foregroundStyle(Palette.text)
                    Text(detail).font(.subheadline).foregroundStyle(Palette.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Palette.tertiary)
            }
            .frame(minHeight: 70).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}

// MARK: Tip pool

struct TipPoolView: View {
    @Environment(AppStore.self) private var store
    @State private var pool = TipPool()
    @State private var enteringTotal = false
    @State private var logged = false
    @FocusState private var focus: UUID?

    private var includesMe: Bool { pool.members.contains { $0.isMe } }

    var body: some View {
        ZStack {
            Backdrop(strength: 0.7)
            ScrollView {
                VStack(spacing: 14) {
                    PageTitle("Tip-out calculator")
                    Button { focus = nil; enteringTotal = true } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Total to split").font(.subheadline).foregroundStyle(Palette.secondary)
                            HStack {
                                BigAmount(cents: pool.totalCents, size: 56)
                                Spacer()
                                Image(systemName: "pencil").font(.title3.weight(.semibold)).foregroundStyle(Palette.text)
                                    .frame(width: 48, height: 48).background(Palette.control, in: Circle())
                            }
                        }
                        .glass()
                    }
                    .buttonStyle(PressStyle()).accessibilityLabel("Total to split, \(Money.string(pool.totalCents)). Change.")
                    ChipPicker(options: TipPool.Mode.allCases, selection: $pool.mode) { $0.title }

                    let shares = pool.shares
                    VStack(spacing: 0) {
                        ForEach(Array(pool.members.enumerated()), id: \.element.id) { i, m in
                            if i > 0 { RowDivider() }
                            member(i, m, share: shares[i])
                        }
                    }
                    .glass(padding: 16)

                    Button { withAnimation(.snappy) { pool.addMember() } } label: { Label("Add a person", systemImage: "plus") }.buttonStyle(.pill(.secondary))
                    Toggle("Include me in the split", isOn: Binding(get: { includesMe }, set: { on in
                        withAnimation(.snappy) {
                            if on { pool.members.insert(PoolMember(name: "Me", isMe: true), at: 0) } else { pool.members.removeAll { $0.isMe } }
                        }
                    }))
                    .font(.body.weight(.medium)).foregroundStyle(Palette.text).frame(minHeight: 44).glass(padding: 14)

                    if pool.totalCents > 0 {
                        HStack(spacing: 12) {
                            if includesMe { StatTile(title: "Your share", value: Money.string(pool.myShareCents)) }
                            StatTile(title: includesMe ? "To everyone else" : "To split", value: Money.string(pool.othersCents))
                        }
                        if store.data.active != nil && pool.othersCents > 0 {
                            Button {
                                Haptic.success()
                                store.log(.tipOut, cents: pool.othersCents)
                                logged = true
                            } label: { Label(logged ? "Logged as tip-out" : "Log \(Money.string(pool.othersCents)) as my tip-out", systemImage: logged ? "checkmark" : "arrow.up.right") }
                                .buttonStyle(.pill).disabled(logged)
                        }
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively).clearOfStatusBar()
        }
        .screenTitleBar()
        .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { focus = nil } } }
        .onAppear { pool = store.data.pool }
        .onChange(of: pool) { _, new in store.savePool(new); logged = false }
        .sheet(isPresented: $enteringTotal) { AmountSheet(title: "Total to split", cents: pool.totalCents) { pool.totalCents = $0 } }
    }

    private func member(_ i: Int, _ m: PoolMember, share: Int) -> some View {
        // Looked up by id: a row can outlive its index for a moment while it animates away.
        let name = Binding(get: { pool.members.first { $0.id == m.id }?.name ?? "" },
                           set: { v in if let k = pool.members.firstIndex(where: { $0.id == m.id }) { pool.members[k].name = v } })
        let minutes = Binding(get: { pool.members.first { $0.id == m.id }?.minutes ?? 0 },
                              set: { v in if let k = pool.members.firstIndex(where: { $0.id == m.id }) { pool.members[k].minutes = v } })
        return VStack(spacing: 4) {
            HStack(spacing: 12) {
                TextField("Name", text: name).focused($focus, equals: m.id).font(.body.weight(.semibold)).submitLabel(.done).frame(minHeight: 48)
                Text(Money.string(share)).font(.title3.weight(.semibold)).monospacedDigit().contentTransition(.numericText())
                    .foregroundStyle(m.isMe ? Palette.accent : Palette.text)
                if !m.isMe {
                    Button { withAnimation(.snappy) { pool.members.removeAll { $0.id == m.id } } } label: {
                        Image(systemName: "xmark").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.tertiary).frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityLabel("Remove \(m.name)")
                } else { Color.clear.frame(width: 44, height: 44) }
            }
            if pool.mode == .hours {
                HStack { Text("Hours").font(.subheadline).foregroundStyle(Palette.secondary); Spacer(); HoursStepper(minutes: minutes) }.padding(.bottom, 10)
            }
        }
        .foregroundStyle(Palette.text)
    }
}

// MARK: Workplaces

struct WorkplacesView: View {
    @Environment(AppStore.self) private var store
    @State private var editing: Workplace?

    private func subtitle(_ w: Workplace) -> String? {
        let parts = [w.role, store.prefs.defaultWorkplaceId == w.id ? "Default" : ""].filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    var body: some View {
        ZStack {
            Backdrop(strength: 0.7)
            ScrollView {
                VStack(spacing: 14) {
                    PageTitle("Workplaces")
                    if !store.data.workplaces.isEmpty {
                        VStack(spacing: 0) {
                            ForEach(store.data.workplaces) { w in
                                if w.id != store.data.workplaces.first?.id { RowDivider() }
                                Button { editing = w } label: {
                                    ValueRow(w.name, value: w.hourlyWageCents > 0 ? "\(Money.string(w.hourlyWageCents))/hr" : "",
                                             detail: subtitle(w), chevron: true)
                                }
                                .buttonStyle(PressStyle())
                            }
                        }
                        .glass(padding: 16)
                    }
                    Button { editing = Workplace(name: "") } label: { Label("Add a workplace", systemImage: "plus") }.buttonStyle(.pill)
                }
                .padding(.horizontal, 20).padding(.bottom, 28)
            }
            .clearOfStatusBar()
        }
        .screenTitleBar()
        .sheet(item: $editing) { WorkplaceEditor(workplace: $0) }
    }
}

struct WorkplaceEditor: View {
    static let roles = ["Bartender", "Server", "Barista", "Cocktail server", "Delivery driver"]
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var workplace: Workplace
    @State private var isDefault = false
    @State private var enteringWage = false
    @State private var deleting = false

    private var isSaved: Bool { store.data.workplaces.contains { $0.id == workplace.id } }

    var body: some View {
        VStack(spacing: 14) {
            SheetHeader(title: isSaved ? "Edit workplace" : "Add a workplace")
            ScrollView {
                VStack(spacing: 14) {
                    TextField("Name", text: $workplace.name).font(.title3).submitLabel(.done)
                        .padding(.horizontal, 20).frame(height: 60).background(Palette.card, in: Capsule()).overlay(Capsule().strokeBorder(Palette.hairline))
                    VStack(spacing: 0) {
                        HStack {
                            Text("Your job").font(.body.weight(.medium))
                            Spacer()
                            Menu {
                                Picker("Your job", selection: $workplace.role) {
                                    Text("Not set").tag("")
                                    ForEach(Self.roles, id: \.self) { Text($0).tag($0) }
                                }
                            } label: {
                                HStack(spacing: 6) { Text(workplace.role.isEmpty ? "Choose" : workplace.role); Image(systemName: "chevron.down").font(.footnote.weight(.semibold)) }
                                    .font(.subheadline.weight(.semibold)).padding(.horizontal, 16).frame(minHeight: 46).background(Palette.control, in: Capsule())
                            }
                        }
                        .frame(minHeight: 64)
                        RowDivider()
                        Button { enteringWage = true } label: {
                            ValueRow("Hourly wage", value: workplace.hourlyWageCents > 0 ? Money.string(workplace.hourlyWageCents) : "Optional", detail: "Shows your full hourly pay after a shift", chevron: true)
                        }
                        .buttonStyle(PressStyle())
                        RowDivider()
                        Toggle("Use for new shifts", isOn: $isDefault).font(.body.weight(.medium)).frame(minHeight: 60)
                    }
                    .foregroundStyle(Palette.text).glass(padding: 14)
                    if isSaved {
                        Button("Delete workplace") { deleting = true }.buttonStyle(.pill(.danger))
                            .confirmationDialog("Delete this workplace? Past shifts keep its name.", isPresented: $deleting, titleVisibility: .visible) {
                                Button("Delete workplace", role: .destructive) { store.update { $0.deleteWorkplace(workplace.id) }; dismiss() }
                            }
                    }
                }
            }
            Button("Save") {
                Haptic.success()
                store.update { d in
                    d.save(workplace)
                    d.updatePreferences {
                        if isDefault { $0.defaultWorkplaceId = workplace.id } else if $0.defaultWorkplaceId == workplace.id { $0.defaultWorkplaceId = nil }
                    }
                }
                dismiss()
            }
            .buttonStyle(.pill).disabled(workplace.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .foregroundStyle(Palette.text)
        .sheetBody()
        .onAppear { isDefault = store.prefs.defaultWorkplaceId == workplace.id || store.data.workplaces.isEmpty }
        .sheet(isPresented: $enteringWage) { AmountSheet(title: "Hourly wage", detail: "Before tips", cents: workplace.hourlyWageCents) { workplace.hourlyWageCents = $0 } }
    }
}

// MARK: Preferences

struct PreferencesView: View {
    @Environment(AppStore.self) private var store
    @State private var erasing = false

    private func binding<T>(_ path: WritableKeyPath<Preferences, T>) -> Binding<T> {
        Binding(get: { store.prefs[keyPath: path] }, set: { v in store.update { $0.updatePreferences { $0[keyPath: path] = v } } })
    }

    var body: some View {
        ZStack {
            Backdrop(strength: 0.7)
            ScrollView {
                VStack(spacing: 14) {
                    PageTitle("Preferences")
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Look").font(.headline)
                        ChipPicker(options: Appearance.allCases, selection: binding(\.appearance)) { $0.title }
                    }
                    .glass(padding: 18)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Week starts on").font(.headline)
                        ChipPicker(options: [2, 1], selection: binding(\.weekStart)) { $0 == 2 ? "Monday" : "Sunday" }
                    }
                    .glass(padding: 18)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Your night ends at").font(.headline)
                        Text("Shifts that start before this time count toward the night before.").font(.subheadline).foregroundStyle(Palette.secondary)
                        ChipPicker(options: [0, 3, 4, 5, 6], selection: binding(\.dayStartHour)) { $0 == 0 ? "12 AM" : "\($0) AM" }
                    }
                    .glass(padding: 18)
                    Button("Erase records on this iPhone") { erasing = true }.buttonStyle(.pill(.danger))
                        .confirmationDialog("Erase everything on this iPhone?", isPresented: $erasing, titleVisibility: .visible) {
                            Button("Erase records", role: .destructive) { Task { await store.eraseThisPhone() } }
                        } message: {
                            Text(store.session == nil ? "This can’t be undone." : "You’ll be signed out. Anything already backed up stays in your account.")
                        }
                }
                .foregroundStyle(Palette.text).padding(.horizontal, 20).padding(.bottom, 28)
            }
            .clearOfStatusBar()
        }
        .screenTitleBar()
    }
}

// MARK: Backup

struct AccountView: View {
    @Environment(AppStore.self) private var store
    @State private var creating = true
    @State private var email = ""
    @State private var password = ""
    @State private var problem: String?
    @State private var working = false
    @State private var deleting = false
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            Backdrop(strength: 0.7)
            ScrollView {
                VStack(spacing: 14) {
                    if let s = store.session { signedIn(s) } else { signedOut }
                    if let problem { Text(problem).font(.subheadline).foregroundStyle(Palette.danger).frame(maxWidth: .infinity, alignment: .leading) }
                }
                .foregroundStyle(Palette.text).padding(.horizontal, 20).padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively).clearOfStatusBar()
        }
        .screenTitleBar()
    }

    @ViewBuilder private var signedOut: some View {
        PageTitle("Backup and sync", "Keep your shifts safe if you lose your phone, and use them on another iPhone.")
        ChipPicker(options: [true, false], selection: $creating) { $0 ? "New account" : "Sign in" }
        VStack(spacing: 10) {
            TextField("Email", text: $email).textContentType(.emailAddress).keyboardType(.emailAddress)
                .textInputAutocapitalization(.never).autocorrectionDisabled().focused($focused).modifier(FieldStyle())
            SecureField("Password", text: $password).textContentType(creating ? .newPassword : .password).focused($focused).modifier(FieldStyle())
        }
        if creating {
            Text("At least 8 characters. Password resets aren’t available yet, so save it somewhere safe.").font(.footnote).foregroundStyle(Palette.tertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        Button {
            focused = false
            working = true
            problem = nil
            Task {
                do { try await store.signIn(email: email.trimmingCharacters(in: .whitespacesAndNewlines), password: password, creating: creating); password = "" }
                catch { problem = error.localizedDescription }
                working = false
            }
        } label: { if working { ProgressView().tint(Palette.pillText) } else { Text(creating ? "Create account" : "Sign in") } }
            .buttonStyle(.pill).disabled(working || !email.contains("@") || password.count < (creating ? 8 : 1))
    }

    @ViewBuilder private func signedIn(_ s: Session) -> some View {
        PageTitle("Backup and sync", s.email)
        HStack(spacing: 14) {
            switch store.syncState {
            case .syncing: ProgressView().frame(width: 32); Text("Backing up…")
            case .failed(let why): Image(systemName: "exclamationmark.icloud.fill").font(.title2).foregroundStyle(Palette.danger); Text(why)
            case .idle:
                Image(systemName: "checkmark.icloud.fill").font(.title2).foregroundStyle(Palette.good)
                Text(store.data.lastSyncedAt.map { "Backed up \($0.formatted(.relative(presentation: .named)))" } ?? "Ready to back up")
            }
            Spacer(minLength: 0)
        }
        .font(.body.weight(.medium)).frame(minHeight: 44).glass(padding: 18)
        Button("Back up now") { Task { await store.syncNow() } }.buttonStyle(.pill).disabled(store.syncState == .syncing)
        Button("Sign out") { Task { await store.signOut() } }.buttonStyle(.pill(.secondary))
        Button("Delete my backup") { deleting = true }.buttonStyle(.pill(.danger))
            .confirmationDialog("Delete your backup?", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete backup", role: .destructive) {
                    problem = nil
                    Task { do { try await store.deleteCloudData() } catch { problem = error.localizedDescription } }
                }
            } message: { Text("Removes your records from the server and signs you out. Records on this iPhone stay.") }
    }
}

private struct FieldStyle: ViewModifier {
    func body(content: Content) -> some View {
        content.font(.body).padding(.horizontal, 20).frame(height: 56).background(Palette.card, in: Capsule()).overlay(Capsule().strokeBorder(Palette.hairline))
    }
}
