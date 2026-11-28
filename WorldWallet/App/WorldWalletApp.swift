import SwiftUI
import SwiftData

@main struct WorldWalletApp: App {
    var body: some Scene {
        WindowGroup { LocalBootstrap() }
    }
}

private struct LocalBootstrap: View {
    @State private var model: LedgerViewModel?
    @State private var problem = false
    @State private var attempt = 0
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        Group {
            if let model {
                WalletShell().id(model.resetID).environment(model).modelContainer(model.context.container)
                    .transition(.opacity)
            } else if problem {
                ContentUnavailableView {
                    Label("Local storage unavailable", systemImage: "externaldrive.badge.exclamationmark")
                } description: {
                    Text("Your data was kept. Check available storage, then try again.")
                } actions: {
                    Button("Retry") { attempt += 1 }
                }
            } else {
                VStack(alignment: .leading, spacing: 22) {
                    BrandStamp().foregroundStyle(ColorTokens.jade)
                    RoundedRectangle(cornerRadius: CornerRadius.card).fill(.quaternary).frame(height: 145)
                    ProgressView("Opening your wallet")
                }.padding(Spacing.inset)
            }
        }
        .task(id: attempt) {
            guard model == nil else { return }
            problem = false
            do {
                #if DEBUG
                let isolated = ProcessInfo.processInfo.arguments.contains("-WorldWalletUITests")
                #else
                let isolated = false
                #endif
                let store = try await Task.detached(priority: .userInitiated) {
                    try LocalStore.open(inMemory: isolated)
                }.value
                guard !Task.isCancelled else { return }
                let viewModel = try LedgerViewModel(context: store.mainContext)
                withAnimation(MotionSystem.fade(reduced)) { model = viewModel }
            } catch { problem = true }
        }
    }
}

private struct WalletShell: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @State private var tab = 0

    private var locale: Locale {
        model.settings.language == "System" ? .autoupdatingCurrent : Locale(identifier: model.settings.language)
    }
    var body: some View {
        TabView(selection: $tab) {
            NavigationStack { WalletHome() }.tabArrival(tab, reduced: reduced)
                .tag(0).tabItem { Label("Wallet", systemImage: "wallet.bifold") }
            NavigationStack { ExchangeHome() }.tabArrival(tab, reduced: reduced)
                .tag(1).tabItem { Label("Exchange", systemImage: "arrow.left.arrow.right") }
            NavigationStack { TransactionsHome() }.tabArrival(tab, reduced: reduced)
                .tag(2).tabItem { Label("Transactions", systemImage: "list.bullet.rectangle") }
            NavigationStack { SettingsHome() }.tabArrival(tab, reduced: reduced)
                .tag(3).tabItem { Label("Settings", systemImage: "slider.horizontal.3") }
        }
        .overlay(alignment: .top) {
            if let notice = model.notice {
                Label(LocalizedStringKey(notice), systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold)).padding(.horizontal, 16).padding(.vertical, 9)
                    .background(.regularMaterial, in: Capsule()).allowsHitTesting(false)
                    .transition(reduced ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay {
            if model.settings.hidden && phase != .active {
                ColorTokens.paper.ignoresSafeArea().overlay { BrandStamp() }
            }
        }
        .animation(MotionSystem.spring(reduced), value: model.notice)
        .animation(MotionSystem.fade(reduced), value: tab)
        .task(id: model.notice) {
            guard model.notice != nil else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { model.notice = nil }
        }
        .sensoryFeedback(trigger: model.notice) { _, new in new == nil ? nil : HapticManager.success(model.settings.haptics) }
        .sensoryFeedback(trigger: model.failure) { _, new in new == nil ? nil : HapticManager.error(model.settings.haptics) }
        .alert("Couldn’t complete action", isPresented: Binding(get: { model.failure != nil }, set: { if !$0 { model.failure = nil } })) {
            Button("OK") { model.failure = nil }
        } message: { Text(LocalizedStringKey(model.failure?.rawValue ?? "")) }
        .environment(\.locale, locale)
        .preferredColorScheme(model.settings.appearance == "Dark" ? .dark : model.settings.appearance == "Light" ? .light : nil)
        .tint(ColorTokens.jade)
    }
}
