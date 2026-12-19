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
    private static var recheckOnActivation = false
    private(set) static var review: LedgerReview?
    static func productionModel(retry: Bool = false, foreground: Bool = false) throws -> LedgerViewModel {
        #if WW_RESCUE
        throw StartupIssue(.protection, .reviewOnly)
        #else
        guard UIApplication.shared.isProtectedDataAvailable else { throw StartupIssue(.protection, .locked) }
        guard !BackupCoordinator.shared.exclusive else { throw StartupIssue(.files, .busy) }
        if let shared { return shared }
        if let blocked, !retry, !(foreground && recheckOnActivation) { throw blocked }
        recheckOnActivation = false
        review = nil
        do {
            let container = try LocalStore.open()
            let model = try withExtendedLifetime(container) {
                try LedgerViewModel(context: container.mainContext, onReview: { review = $0 })
            }
            blocked = nil
            shared = model
            BackupCoordinator.shared.schedule(model, immediate: true)
            return model
        } catch {
            let issue = StartupIssue.classify(error, at: .ledger)
            blocked = issue.needsExplicitRetry ? issue : nil
            recheckOnActivation = !foreground && issue.canRecheckOnActivation
            issue.log()
            throw issue
        }
        #endif
    }
    #if !WW_RESCUE
    static func replace(with model: LedgerViewModel) {
        blocked = nil
        recheckOnActivation = false
        review = nil
        shared = model
    }
    @MainActor static func confirmPrivateLedger() throws -> LedgerViewModel {
        guard UIApplication.shared.applicationState == .active,
              UIApplication.shared.isProtectedDataAvailable else { throw StartupIssue(.protection, .locked) }
        guard !BackupCoordinator.shared.exclusive, shared == nil, blocked?.locationConflict == true else {
            throw StartupIssue(.files, .incomplete, codes: ["selection"])
        }
        let model = try StartupIssue.checking(.files) { try LocalStore.privateLedger().create() }
        blocked = nil
        review = nil
        recheckOnActivation = false
        shared = model
        return model
    }
    #endif

    static func schedule(_ model: LedgerViewModel) {
        guard model === shared else { return }
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: identifier)
        var dates = model.plans.filter(\.enabled).map(\.cursor)
        #if !WW_RESCUE
        if model.hasBackupContent, let due = BackupCoordinator.shared.next { dates.append(due) }
        #endif
        guard let next = dates.min() else { return }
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
        #if !WW_RESCUE
        await BackupCoordinator.shared.check(model)
        #endif
    }
}

private struct LocalBootstrap: View {
    @State private var model: LedgerViewModel?
    @State private var problem: StartupIssue?
    @State private var attempt = 0
    @State private var availableReview: LedgerReview?
    @State private var reviewing: LedgerReview?
    @State private var confirmingPrivateLedger = false
    @State private var recovering = false
    @Environment(\.scenePhase) private var phase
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
                        #if !WW_RESCUE
                        if problem.locationConflict {
                            Text("The system selected a different storage location. Its files were left untouched.")
                        } else {
                            Text(LocalizedStringKey(problem.cause.message))
                        }
                        #else
                        Text(LocalizedStringKey(problem.cause.message))
                        #endif
                        Text(verbatim: problem.diagnostic).font(.caption.monospaced()).textSelection(.enabled)
                    }
                } actions: {
                    Button("Retry") { attempt += 1 }
                    #if !WW_RESCUE
                    if phase == .active && problem.cause != .locked {
                        Button("Restore from backup") { recovering = true }
                            .accessibilityIdentifier("backup.emergency")
                    }
                    if problem.locationConflict && phase == .active {
                        Button("Start a new ledger") { confirmingPrivateLedger = true }
                            .accessibilityIdentifier("ledger.private.start")
                    }
                    #endif
                    if let review = availableReview, phase == .active {
                        Button("Review saved entries") { reviewing = review }
                    }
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
            availableReview = nil
            do {
                #if DEBUG
                let arguments = ProcessInfo.processInfo.arguments
                let isolated = arguments.contains("-WorldWalletUITests")
                #else
                let isolated = false
                #endif
                // The view model owns the container's main context and all store access.
                if !isolated {
                    #if WW_RESCUE
                    guard UIApplication.shared.isProtectedDataAvailable else { throw StartupIssue(.protection, .locked) }
                    let location = try LocalStore.reviewSource()
                    let copy = try await Task.detached(priority: .userInitiated) {
                        try LocalStore.checkedCopy(of: location)
                    }.value
                    try Task.checkCancellation()
                    guard UIApplication.shared.isProtectedDataAvailable else { throw StartupIssue(.protection, .locked) }
                    let saved = try LocalStore.reviewCopy(copy)
                    availableReview = saved
                    problem = StartupIssue(.protection, .reviewOnly)
                    if phase == .active { reviewing = saved }
                    #else
                    let explicitRetry = attempt > 0
                    do {
                        let shared = try await StartupIssue.openWithRetry {
                            try PlanRefresh.productionModel(retry: explicitRetry, foreground: true)
                        }
                        withAnimation(MotionSystem.fade(reduced)) { model = shared }
                    } catch {
                        availableReview = PlanRefresh.review
                        throw error
                    }
                    #endif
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
                let viewModel = try LedgerViewModel(context: store.mainContext, onReview: { availableReview = $0 })
                #if DEBUG && targetEnvironment(simulator)
                QuickLedger.simulatedLedger = viewModel
                #endif
                withAnimation(MotionSystem.fade(reduced)) { model = viewModel }
            } catch is CancellationError {
                return
            } catch {
                let issue = StartupIssue.classify(error, at: .ledger)
                #if WW_RESCUE
                issue.log()
                #endif
                problem = issue
            }
        }
        #if !WW_RESCUE
        .sheet(isPresented: $recovering) {
            NavigationStack { BackupHome(model: nil) }.tint(ColorTokens.jade)
        }
        .onReceive(NotificationCenter.default.publisher(for: BackupCoordinator.switched)) { _ in
            recovering = false
            reviewing = nil
            availableReview = nil
            problem = nil
            model = PlanRefresh.shared
        }
        .alert("Start a separate ledger?", isPresented: $confirmingPrivateLedger) {
            Button("Cancel", role: .cancel) {}
            Button("Create and use new ledger") {
                guard phase == .active, problem?.locationConflict == true else { return }
                do {
                    model = try PlanRefresh.confirmPrivateLedger()
                    problem = nil
                } catch {
                    let issue = StartupIssue.classify(error, at: .files)
                    issue.log()
                    problem = issue
                }
            }
        } message: {
            Text("The new ledger starts empty in this app’s private storage. Existing files stay untouched. Future entries, shortcuts and scheduled investments will use only the new ledger.")
        }
        #endif
        .sheet(item: $reviewing) { LedgerReviewView(review: $0) }
        .onChange(of: phase) { _, next in
            if next != .active {
                reviewing = nil
                confirmingPrivateLedger = false
            }
            if next == .active, problem?.cause == .locked, UIApplication.shared.isProtectedDataAvailable {
                attempt += 1
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.protectedDataDidBecomeAvailableNotification)) { _ in
            if problem?.cause == .locked { attempt += 1 }
        }
    }
}

private struct LedgerReviewView: View {
    let review: LedgerReview
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var reveal = false

    var body: some View {
        NavigationStack {
            if phase == .active {
                List {
                    Section {
                        Text("Read only. Entries and scheduled investments are paused. Totals use saved transactions only.")
                            .font(.subheadline).foregroundStyle(.secondary)
                        if review.hidden {
                            Toggle("Show amounts", isOn: $reveal)
                        }
                    }
                    Section("Wallet") {
                        ForEach(review.accounts) { account in
                            LabeledContent {
                                MoneyText(amount: account.balance, code: account.code, hidden: review.hidden && !reveal)
                            } label: { Text(verbatim: account.name) }
                            .accessibilityIdentifier("review.account")
                        }
                    }
                    Section("Transactions") {
                        ForEach(review.rows, id: \.id) { row in
                            entry(row)
                        }
                    }
                }
                .privacySensitive()
                .navigationTitle("Read-only ledger")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done") { dismiss() } }
            }
        }
    }

    private func entry(_ row: SearchEntry) -> some View {
        let hidden = review.hidden && !reveal
        let source = review.names[row.source] ?? ""
        let target = row.destination.flatMap { review.names[$0] }
        return VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: target.map { source + " → " + $0 } ?? source)
            LabeledContent {
                MoneyText(amount: row.amount, code: row.code, hidden: hidden)
            } label: { Text(LocalizedStringKey(row.kind.rawValue)) }
            if let code = row.destinationCode {
                LabeledContent("Received") {
                    MoneyText(amount: row.facts.received, code: code, hidden: hidden)
                }
            }
            if row.fee > 0 {
                LabeledContent("Fee") { MoneyText(amount: row.fee, code: row.code, hidden: hidden) }
            }
            Text(row.date, style: .date).font(.caption).foregroundStyle(.secondary)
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
            #if !WW_RESCUE
            .task(id: phase) {
                guard model === PlanRefresh.shared else { return }
                if phase == .active { BackupCoordinator.shared.schedule(model, immediate: true) }
                if phase == .background { await BackupCoordinator.shared.check(model) }
            }
            #endif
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
        #if !WW_RESCUE
        await BackupCoordinator.shared.check(model)
        #endif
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
        let savedRule = try StoredFeeRule(rule)
        if ProcessInfo.processInfo.arguments.contains("-WorldWalletReadOnlyFixture") {
            savedRule.contents = Data("invalid fixture".utf8)
        }
        context.insert(savedRule)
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
