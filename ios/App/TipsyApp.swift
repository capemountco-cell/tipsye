import SwiftUI

@MainActor @Observable
final class Router {
    enum Tab: Hashable { case tonight, shifts, taxes, more }
    enum MorePage: Hashable { case paychecks, pool, workplaces, preferences, account }
    var tab = Tab.tonight
    var morePath: [MorePage] = []
    var logging: TipKind?

    func open(_ page: MorePage) {
        morePath = [page]
        tab = .more
    }
}

@main
struct TipsyApp: App {
    @State private var store = AppStore.shared
    @State private var router = Router()
    @Environment(\.scenePhase) private var phase

    init() {
        ShiftCommand.handler = { await AppStore.shared.handle($0, at: $1) }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-demo") { AppStore.shared.loadDemo() }
        if args.contains("-reset") { AppStore.shared.resetForTests() }
        if args.contains("-daylight") { AppStore.shared.update { $0.updatePreferences { $0.appearance = .daylight } } }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(router)
                .preferredColorScheme(store.prefs.appearance == .midnight ? .dark : store.prefs.appearance == .daylight ? .light : nil)
                .tint(Palette.accent)
                .onOpenURL { url in
                    router.tab = .tonight
                    if url.host() == "log" { router.logging = .cash }
                }
        }
        .onChange(of: phase, initial: true) { _, new in if new == .active { store.becameActive() } }
    }
}

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router
        @Bindable var store = store
        Group {
            if store.data.hasOnboarded {
                TabView(selection: $router.tab) {
                    TonightView().tabItem { Label("Tonight", systemImage: "moon.stars.fill") }.tag(Router.Tab.tonight)
                    ShiftsView().tabItem { Label("Shifts", systemImage: "chart.bar.fill") }.tag(Router.Tab.shifts)
                    TaxesView().tabItem { Label("Taxes", systemImage: "building.columns.fill") }.tag(Router.Tab.taxes)
                    MoreView().tabItem { Label("More", systemImage: "ellipsis.circle.fill") }.tag(Router.Tab.more)
                }
            } else {
                WelcomeView().transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: store.data.hasOnboarded)
        .alert("Storage problem", isPresented: Binding(get: { store.storageProblem != nil }, set: { if !$0 { store.storageProblem = nil } })) {
            Button("OK") {}
        } message: { Text(store.storageProblem ?? "") }
    }
}

struct WelcomeView: View {
    @Environment(AppStore.self) private var store
    @State private var askingWorkplace = false
    @State private var name = ""
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            Backdrop()
            VStack(alignment: .leading, spacing: 0) {
                Wordmark().padding(.top, 12)
                Spacer()
                if askingWorkplace {
                    Eyebrow("One quick thing")
                    Text("Where do\nyou work?").font(.system(size: 44, weight: .bold)).tracking(-1.2).padding(.top, 10)
                    TextField("Bar, café or restaurant", text: $name)
                        .font(.title3).focused($focused).submitLabel(.done).onSubmit(finish)
                        .padding(.horizontal, 20).frame(height: 60).background(Palette.card, in: Capsule())
                        .overlay(Capsule().strokeBorder(Palette.hairline)).padding(.top, 24)
                } else {
                    Eyebrow("Tips and earnings")
                    (Text("Know what\nyou really\n") + Text("take home.").foregroundColor(Palette.secondary))
                        .font(.system(size: 48, weight: .bold)).tracking(-1.4).padding(.top, 10)
                    Text("Log tips in seconds, see your real hourly rate, and catch paychecks that come up short.")
                        .font(.body).foregroundStyle(Palette.secondary).padding(.top, 16).frame(maxWidth: 320, alignment: .leading)
                }
                Spacer().frame(height: 40)
                if askingWorkplace {
                    Button("Continue", action: finish).buttonStyle(.pill)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                    Button("Skip for now") { name = ""; finish() }.buttonStyle(.pill(.ghost)).padding(.top, 6)
                } else {
                    Button("Get started") { withAnimation(.snappy) { askingWorkplace = true } }.buttonStyle(.pill)
                    Text("Works without an account. Your records stay on this iPhone unless you turn on backup.")
                        .font(.footnote).foregroundStyle(Palette.tertiary).multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity).padding(.top, 14)
                }
            }
            .padding(.horizontal, 24).padding(.bottom, 16)
        }
        .foregroundStyle(Palette.text)
    }

    private func finish() {
        focused = false
        store.update { d in
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                let w = Workplace(name: trimmed)
                d.save(w)
                d.updatePreferences { $0.defaultWorkplaceId = w.id }
            }
            d.hasOnboarded = true
        }
    }
}
