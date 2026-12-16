import SwiftUI
import SwiftData
import BackgroundTasks
import UIKit

@main struct WorldWalletApp: App {
    var body: some Scene {
        WindowGroup { LocalBootstrap() }
            .backgroundTask(.appRefresh(PlanRefresh.identifier)) {
                await PlanRefresh.run()
            }
    }
}

@MainActor enum PlanRefresh {
    static let identifier = "app.worldwallet.personal.recurring"
    static var shared: LedgerViewModel?
    private static var blocked: StartupIssue?
    static func productionModel(retry: Bool = false) throws -> LedgerViewModel {
        if let shared { return shared }
        if let blocked, !retry { throw blocked }
        do {
            guard UIApplication.shared.isProtectedDataAvailable else { throw StartupIssue(.protection, .locked) }
            let container = try LocalStore.open()
            let model = try withExtendedLifetime(container) { try LedgerViewModel(context: container.mainContext) }
            blocked = nil
            shared = model
            return model
        } catch {
            let issue = StartupIssue.classify(error, at: .ledger)
            if issue.needsExplicitRetry { blocked = issue }
            issue.log()
            throw issue
        }
    }
    static func schedule(_ model: LedgerViewModel) {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: identifier)
        guard let next = model.plans.filter(\.enabled).map(\.cursor).min() else { return }
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = max(next, Date.now.addingTimeInterval(900))
        // The user can disable background refresh. Foreground catch-up remains available.
        try? BGTaskScheduler.shared.submit(request)
    }
    static func run() async {
        guard let model = try? productionModel() else { return }
        defer { schedule(model) }
        do { try await RecurringInvestmentService.process(model) }
        catch is CancellationError { }
        catch { model.failure = .save }
    }
}

private struct LocalBootstrap: View {
    @State private var model: LedgerViewModel?
    @State private var problem: StartupIssue?
    @State private var attempt = 0
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        Group {
            if let model {
                WalletShell().id(model.resetID).environment(model)
                    .transition(.opacity)
            } else if let problem {
                ContentUnavailableView {
                    Label("Couldn’t load your ledger", systemImage: "externaldrive.badge.exclamationmark")
                } description: {
                    VStack(spacing: 12) {
                        Text(LocalizedStringKey(problem.cause.message))
                        Text(verbatim: problem.diagnostic).font(.caption.monospaced()).textSelection(.enabled)
                    }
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
            problem = nil
            do {
                #if DEBUG
                let arguments = ProcessInfo.processInfo.arguments
                let isolated = arguments.contains("-WorldWalletUITests")
                #else
                let isolated = false
                #endif
                // The view model owns the container's main context and all store access.
                if !isolated {
                    let shared = try PlanRefresh.productionModel(retry: attempt > 0)
                    withAnimation(MotionSystem.fade(reduced)) { model = shared }
                    return
                }
                let store = try LocalStore.open(inMemory: true)
                #if DEBUG && targetEnvironment(simulator)
                if isolated && arguments.contains("-WorldWalletShowcase") {
                    let environment = ProcessInfo.processInfo.environment
                    try ShowcaseFixture.seed(store.mainContext,
                                             chinese: environment["WW_SHOWCASE_LANGUAGE"] == "zh-CN",
                                             dark: environment["WW_SHOWCASE_APPEARANCE"] == "dark")
                }
                #endif
                let viewModel = try LedgerViewModel(context: store.mainContext)
                #if DEBUG && targetEnvironment(simulator)
                QuickLedger.simulatedLedger = viewModel
                #endif
                withAnimation(MotionSystem.fade(reduced)) { model = viewModel }
            } catch { problem = StartupIssue.classify(error, at: .ledger) }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.protectedDataDidBecomeAvailableNotification)) { _ in
            if problem?.cause == .locked { attempt += 1 }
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
    private var tabs: some View {
        TabView(selection: $tab) {
            NavigationStack { WalletHome() }.tabArrival(tab, reduced: reduced)
                .tag(0).tabItem { Label("Wallet", systemImage: WalletSymbol.defaultName) }
            NavigationStack { ExchangeHome() }.tabArrival(tab, reduced: reduced)
                .tag(1).tabItem { Label("Exchange", systemImage: "arrow.left.arrow.right") }
            NavigationStack { TransactionsHome() }.tabArrival(tab, reduced: reduced)
                .tag(2).tabItem { Label("Transactions", systemImage: "list.bullet.rectangle") }
            NavigationStack { SettingsHome() }.tabArrival(tab, reduced: reduced)
                .tag(3).tabItem { Label("Settings", systemImage: "slider.horizontal.3") }
        }
    }

    private var content: some View {
        tabs
            .overlay(alignment: .top) { noticeBanner }
            .overlay {
                if model.settings.hidden && phase != .active {
                    ColorTokens.paper.ignoresSafeArea().overlay { BrandStamp() }
                }
            }
            .animation(MotionSystem.spring(reduced), value: model.notice)
            .animation(MotionSystem.fade(reduced), value: tab)
    }

    @ViewBuilder private var noticeBanner: some View {
        if let notice = model.notice {
            Label(LocalizedStringKey(notice), systemImage: "checkmark.circle.fill")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(.regularMaterial, in: Capsule())
                .allowsHitTesting(false)
                .transition(reduced ? .opacity : .move(edge: .top).combined(with: .opacity))
        }
    }

    private var rateTaskID: String {
        "\(phase)-\(model.settings.base)-" + model.walletPairs.map(\.from).sorted().joined()
    }
    private var planTaskID: String { "\(phase)-\(model.plans.filter(\.enabled).count)" }
    private var scheme: ColorScheme? {
        switch model.settings.appearance {
        case "Light": return .light
        case "Dark": return .dark
        default: return nil
        }
    }
    private var hasFailure: Binding<Bool> {
        Binding(get: { model.failure != nil }, set: { if !$0 { model.failure = nil } })
    }
    private var interactiveContent: some View {
        content
            .sensoryFeedback(.success, trigger: model.notice) { _, new in model.settings.haptics && new != nil }
            .sensoryFeedback(.error, trigger: model.failure) { _, new in model.settings.haptics && new != nil }
            .alert("Couldn’t complete action", isPresented: hasFailure) {
                Button("OK") { model.failure = nil }
            } message: { Text(LocalizedStringKey(model.failure?.rawValue ?? "")) }
    }

    var body: some View {
        interactiveContent
            .task(id: rateTaskID) {
                guard phase == .active else { return }
                await model.refreshIfNeeded(model.walletPairs)
            }
            .task(id: planTaskID) { await processPlans() }
            .task(id: model.notice) {
                guard model.notice != nil else { return }
                try? await Task.sleep(for: .seconds(2))
                if !Task.isCancelled { model.notice = nil }
            }
            .environment(\.locale, locale)
            .preferredColorScheme(scheme)
            .tint(ColorTokens.jade)
    }

    @MainActor private func processPlans() async {
        guard phase == .active else {
            if model === PlanRefresh.shared { PlanRefresh.schedule(model) }
            return
        }
        if model === PlanRefresh.shared { PlanRefresh.schedule(model) }
        do {
            for item in model.occurrences where item.transferID == nil && model.plans.contains(where: { $0.walletID == item.walletID && $0.enabled }) {
                try Task.checkCancellation()
                try RecurringInvestmentService.retry(item, model: model)
                await Task.yield()
            }
            while !Task.isCancelled && model.plans.contains(where: \.enabled) {
                try await RecurringInvestmentService.process(model)
                let due = model.plans.filter(\.enabled).map(\.cursor).min()
                try await Task.sleep(for: .seconds(max(1, min(60, due.map { $0.timeIntervalSinceNow > 0 ? $0.timeIntervalSinceNow : 60 } ?? 60))))
            }
        } catch is CancellationError { }
        catch { model.failure = .save }
    }
}

#if DEBUG && targetEnvironment(simulator)
/// Public demo data lives in a fresh SwiftData in-memory store per UI test launch.
@MainActor private enum ShowcaseFixture {
    static func seed(_ context: ModelContext, chinese: Bool, dark: Bool) throws {
        let settings = AppSettings()
        settings.language = chinese ? "zh-Hans" : "en"
        settings.base = chinese ? "CNY" : "USD"
        settings.appearance = dark ? "Dark" : "Light"
        settings.favorites = ["USD", "EUR", "CNY", "JPY"]
        if ProcessInfo.processInfo.arguments.contains("-WorldWalletFXTests") { settings.favorites.insert("TWD", at: 0) }
        context.insert(settings)

        let accounts: [(String, String, String, String, String, AccountType)] = [
            (chinese ? "日常钱包" : "Everyday", "USD", "4280.50", "creditcard", "jade", .bank),
            (chinese ? "欧洲旅行" : "Euro Travel", "EUR", "1820", "airplane", "ocean", .electronic),
            (chinese ? "指数基金" : "Index Fund", "JPY", "78000", "chart.line.uptrend.xyaxis", "clay", .investment),
        ]
        let wallets = accounts.enumerated().map { rank, data in
            let wallet = Wallet(name: data.0, code: data.1, rank: rank)
            wallet.openingText = data.2
            wallet.icon = data.3
            wallet.tint = data.4
            wallet.typeName = data.5.rawValue
            context.insert(wallet)
            return wallet
        }
        let entries: [(EntryKind, String, String, Int)] = [
            (.expense, chinese ? "咖啡与点心" : "Coffee & treats", "18.40", 0),
            (.income, chinese ? "设计收入" : "Design project", "1450", 2),
            (.expense, chinese ? "生活采购" : "Groceries", "86.25", 4),
            (.expense, chinese ? "交通出行" : "Transit", "24", 6),
        ]
        for (kind, name, amount, daysAgo) in entries {
            let category = TransactionCategory(name: name, kind: kind)
            let entry = Transaction()
            entry.wallet = wallets[0]
            entry.code = wallets[0].code
            entry.kindName = kind.rawValue
            entry.amountText = amount
            entry.category = category
            if daysAgo == 0 { entry.note = chinese ? "车站咖啡店" : "Station café" }
            if daysAgo == 2 { entry.note = chinese ? "海报设计" : "Poster design" }
            entry.date = .now.addingTimeInterval(-Double(daysAgo) * 86_400)
            context.insert(category)
            context.insert(entry)
            let stamp = EntryProvenance(entry, origin: .manual)
            if chinese {
                stamp.base = settings.base
                stamp.multiplier = AmountFormatter.storage(Decimal(781) / 108)
            }
            context.insert(stamp)
        }

        let formatter = DateFormatter()
        formatter.locale = AmountFormatter.posix
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        let quote = ExchangeRateSnapshot(provider: chinese ? "示例汇率" : "Sample rates",
                                         base: "EUR", day: formatter.string(from: .now))
        context.insert(quote)
        for (currency, rate) in ["USD": Decimal(108) / 100, "CNY": Decimal(781) / 100, "JPY": Decimal(161), "TWD": Decimal(32)] {
            let value = ExchangeRate(code: currency, rate: rate)
            context.insert(value)
            quote.quotes.append(value)
        }
        let rule = FeeRule(platform: chinese ? "示例平台" : "Sample platform", operation: .subscribe, currency: "USD",
                           fixed: Decimal(25) / 100, percent: 0, source: chinese ? "虚构演示账单" : "Fictional demo statement",
                           conditions: chinese ? "仅用于演示" : "Demo only")
        context.insert(try StoredFeeRule(rule))
        var terms = PlanTerms()
        terms.source = wallets[0].id; terms.currency = "USD"; terms.amount = "5"; terms.ruleID = rule.id
        terms.schedule.frequency = .weekly
        terms.schedule.start = Calendar.current.date(byAdding: .day, value: 7, to: .now)!
        context.insert(InvestmentPlan(walletID: wallets[2].id, terms: try JSONEncoder().encode(terms),
                                      cursor: terms.schedule.start, enabled: true))
        try context.save()
    }
}
#endif
