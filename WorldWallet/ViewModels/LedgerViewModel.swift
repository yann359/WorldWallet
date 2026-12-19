import Foundation
import Observation
import SwiftData

struct WalletDraft {
    var name = ""
    var code = "CNY"
    var opening = "0"
    var icon = "wallet.bifold"
    var tint = "jade"
    var type = AccountType.cash
    var customType = ""
    var note = ""

    init(_ wallet: Wallet? = nil, base: String = "CNY") {
        code = base
        guard let wallet else { return }
        name = wallet.name
        code = wallet.code
        opening = wallet.openingText
        icon = wallet.icon
        tint = wallet.tint
        type = AccountType(rawValue: wallet.typeName) ?? .other
        customType = type == .other ? wallet.typeName : ""
        note = wallet.note
    }
}

struct EntryDraft: Identifiable {
    let id = UUID()
    var submissionID: UUID?
    var kind: EntryKind
    var source: UUID?
    var target: UUID?
    var amount = ""
    var received = ""
    var rule: FeeRule?
    var chargeEnabled = false
    var feeExchangeRate = ""
    var feePayer: UUID?
    var feeMode = FeeMode.extra
    var operation = FeeOperation.transfer
    var fee = ""
    var category = ""
    var date = Date.now
    var note = ""

    init(kind: EntryKind = .expense, wallet: UUID? = nil, entry: Transaction? = nil) {
        self.kind = kind
        source = wallet
        guard let entry else { return }
        self.kind = EntryKind(rawValue: entry.kindName) ?? kind
        source = entry.wallet?.id
        target = entry.destination?.id
        amount = entry.amountText
        received = entry.receivedText
        fee = entry.kindName == EntryKind.transfer.rawValue ? entry.feeText : ""
        category = entry.category?.name ?? ""
        date = entry.date
        note = entry.note
    }
}

// Contains no ModelContext, managed objects or write APIs. Never used to seed a store.
struct LedgerReview: Identifiable {
    struct Account: Identifiable {
        let id: UUID
        let name: String
        let code: String
        let balance: Decimal
    }
    let id = UUID()
    let accounts: [Account]
    let rows: [SearchEntry]
    let names: [UUID: String]
    let hidden: Bool

    @MainActor init?(_ model: LedgerViewModel) {
        guard !model.wallets.isEmpty, model.settings.modelContext != nil else { return nil }
        var verified: [Account] = []
        for wallet in model.wallets {
            guard let balance = model.balances[wallet.id], !balance.isNaN else { return nil }
            verified.append(Account(id: wallet.id, name: wallet.name, code: wallet.code, balance: balance))
        }
        for receipt in model.receipts.values {
            guard model.entriesByID[receipt.transferID] != nil, receipt.quote != nil else { return nil }
            if let fee = receipt.chargeID, model.entriesByID[fee] == nil { return nil }
        }
        for item in model.occurrences {
            if let transfer = item.transferID {
                guard model.receipts[transfer]?.occurrence == item.key,
                      model.entriesByID[transfer]?.destination?.id == item.walletID else { return nil }
            }
        }
        accounts = verified
        rows = model.searchRows
        names = Dictionary(uniqueKeysWithValues: verified.map { ($0.id, $0.name) })
        hidden = model.settings.hidden
    }
}

@MainActor @Observable final class LedgerViewModel {
    // Keep the container alive for as long as the view model reads its managed objects.
    private let container: ModelContainer
    let context: ModelContext
    let settings: AppSettings
    private(set) var wallets: [Wallet] = []
    private(set) var entries: [Transaction] = []
    private(set) var entriesByID: [UUID: Transaction] = [:]
    private(set) var searchRows: [SearchEntry] = []
    private(set) var resetID = UUID()
    private(set) var categories: [TransactionCategory] = []
    private(set) var balances: [UUID: Decimal] = [:]
    private(set) var revision = 0
    private(set) var quotations: [Quotation] = []
    private var lastFetch: Date?
    private var lastAttempt: Date?
    @ObservationIgnored private var automaticRefresh: Task<Void, Never>?
    private var downloaded: [Quotation]?

    func quote(for pair: CurrencyPair, at date: Date? = nil) -> Quotation? {
        guard pair.from != pair.to else { return nil }
        return quotations.first { quote in
            (date.map { quote.usableForValuation(at: $0) } ?? true)
                && quote.table.rate(from: pair.from, to: pair.to) != nil
        }
    }

    func showingCache(for pair: CurrencyPair) -> Bool {
        guard let downloaded, let quote = quote(for: pair) else { return false }
        return !downloaded.contains(quote)
    }

    var walletPairs: Set<CurrencyPair> {
        Set(wallets.filter { $0.code != settings.base }.map { CurrencyPair(from: $0.code, to: settings.base) })
    }

    private(set) var refreshing = false
    private(set) var refreshFailed = false
    private var generation = UUID()
    private let service: ExchangeRateService
    var notice: String?
    var failure: LedgerError?

    init(context: ModelContext, service: ExchangeRateService = ExchangeRateService(),
         onReview: ((LedgerReview) -> Void)? = nil) throws {
        container = context.container
        self.context = context
        self.service = service
        context.autosaveEnabled = false
        let saved = try StartupIssue.checking(.settings) { try context.fetch(FetchDescriptor<AppSettings>()).first }
        settings = saved ?? AppSettings()
        try StartupIssue.checking(.ledger) { try loadLedger() }
        let snapshots: [ExchangeRateSnapshot]
        do {
            feeRules = try StartupIssue.checking(.rules) { try loadRules() }
            snapshots = try StartupIssue.checking(.rates) {
                try context.fetch(FetchDescriptor<ExchangeRateSnapshot>(sortBy: [SortDescriptor(\.fetchedAt, order: .reverse)]))
            }
        } catch let issue as StartupIssue {
            // Only non-posting data failed. The caller still receives a failure, never a writable model.
            if (issue.cause == .unknown || issue.cause == .integrity),
               let onReview, let review = LedgerReview(self) { onReview(review) }
            throw issue
        }
        var savedQuotes: [Quotation] = []
        for cached in snapshots {
            var rates = [String: Decimal]()
            for row in cached.quotes {
                if let value = Decimal(string: row.value, locale: AmountFormatter.posix),
                   AmountFormatter.storage(value) == row.value { rates[row.code] = value }
            }
            let quote = Quotation(provider: cached.provider, base: cached.base, quotedDay: cached.quotedDay, values: rates)
            guard quote.valid(at: .now) else { continue }
            savedQuotes.append(quote)
            if lastFetch == nil, cached.base == "USD", quote.usableForValuation() { lastFetch = cached.fetchedAt }
        }
        quotations = Quotation.ranked(savedQuotes)
        // Never commit defaults before both the ledger and the cache have loaded.
        if saved == nil {
            try StartupIssue.checking(.saveSettings) {
                context.insert(settings)
                do { try context.save() }
                catch { context.rollback(); throw error }
            }
        }
    }

    var classifications: [UUID: WalletClassification] = [:]
    func classification(_ wallet: Wallet) -> InvestmentClass? {
        switch classifications[wallet.id].flatMap({ EligibilityOverride(rawValue: $0.choice) }) ?? .automatic {
        case .automatic: return InvestmentClass.classify(type: wallet.typeName, name: wallet.name)
        case .ordinary: return nil
        case .investment: return .investment
        case .crypto: return .crypto
        }
    }
    var plans: [InvestmentPlan] = []
    var occurrences: [InvestmentOccurrence] = []
    @ObservationIgnored var provenance: [UUID: EntryProvenance] = [:]
    var receipts: [UUID: TransferReceipt] = [:]
    var feeRules: [FeeRule] = []
    var calculations: [CalculationRecord] = []

    private func indexed<Row>(_ rows: [Row], by key: KeyPath<Row, UUID>) throws -> [UUID: Row] {
        try Dictionary(rows.map { ($0[keyPath: key], $0) }, uniquingKeysWith: { _, _ in
            throw StartupIssue(.ledger, .integrity, codes: ["duplicate"])
        })
    }

    private func loadRules() throws -> [FeeRule] {
        try context.fetch(FetchDescriptor<StoredFeeRule>()).map { try JSONDecoder().decode(FeeRule.self, from: $0.contents) }
    }

    func reload() throws {
        let rules = try loadRules()
        try loadLedger()
        feeRules = rules
    }

    private func loadLedger() throws {
        classifications = try indexed(context.fetch(FetchDescriptor<WalletClassification>()), by: \.walletID)
        plans = try context.fetch(FetchDescriptor<InvestmentPlan>())
        occurrences = try context.fetch(FetchDescriptor<InvestmentOccurrence>(sortBy: [SortDescriptor(\.due)]))
        provenance = try indexed(context.fetch(FetchDescriptor<EntryProvenance>()), by: \.entryID)
        let saved = try context.fetch(FetchDescriptor<TransferReceipt>())
        receipts = try indexed(saved, by: \.transferID)
        calculations = try context.fetch(FetchDescriptor<CalculationRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)]))
        let accounts = try context.fetch(FetchDescriptor<Wallet>(sortBy: [SortDescriptor(\.rank), SortDescriptor(\.createdAt)]))
        let records = try context.fetch(FetchDescriptor<Transaction>(sortBy: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)]))
        var sums: [UUID: Decimal] = [:]
        for wallet in accounts {
            guard let opening = Decimal(string: wallet.openingText, locale: AmountFormatter.posix),
                  Currency.accepts(opening, code: wallet.code) else { throw StartupIssue(.opening, .integrity) }
            guard sums[wallet.id] == nil else { throw StartupIssue(.ledger, .integrity, codes: ["duplicate"]) }
            sums[wallet.id] = opening
        }
        var index: [SearchEntry] = []
        index.reserveCapacity(records.count)
        for entry in records {
            let posting: Posting
            do { posting = try entry.posting() }
            catch { throw StartupIssue.classify(error, at: .posting) }
            guard sums[posting.source] != nil, posting.target.map({ sums[$0] != nil }) ?? true else {
                throw StartupIssue(.posting, .integrity, codes: ["wallet"])
            }
            posting.apply(to: &sums)
            index.append(searchEntry(entry, posting))
        }
        categories = try context.fetch(FetchDescriptor<TransactionCategory>(sortBy: [SortDescriptor(\.name)]))
        wallets = accounts
        entries = records
        entriesByID = try indexed(records, by: \.id)
        searchRows = index
        balances = sums
        revision += 1
    }

    private func searchEntry(_ entry: Transaction, _ posting: Posting) -> SearchEntry {
        let text = [entry.note, entry.wallet?.name, entry.destination?.name, entry.category?.name,
                    entry.code, entry.destinationCode, entry.amountText, entry.kindName].compactMap { $0 }.joined(separator: " ")
        return SearchEntry(id: entry.id, source: posting.source, destination: posting.target,
                           code: entry.code, destinationCode: entry.destinationCode, date: entry.date,
                           kind: posting.kind, amount: posting.amount, text: text, fee: posting.fee, facts: facts(for: entry, posting: posting))
    }

    // Both arrays have the same order. This projection is disposable and rebuilt on launch.
    private func removeProjection(_ id: UUID, at index: Int?, posting: Posting) {
        if let index {
            entries.remove(at: index)
            searchRows.remove(at: index)
        }
        entriesByID[id] = nil
        posting.apply(to: &balances, reversing: true)
    }

    func insertProjection(_ entry: Transaction, posting: Posting) {
        let index = entries.firstIndex { $0.date < entry.date || ($0.date == entry.date && $0.createdAt < entry.createdAt) } ?? entries.endIndex
        entries.insert(entry, at: index)
        searchRows.insert(searchEntry(entry, posting), at: index)
        entriesByID[entry.id] = entry
        posting.apply(to: &balances)
    }

    func publishOccurrence(_ item: InvestmentOccurrence, new: Bool) throws {
        if new { occurrences.append(item) }
        guard let id = item.transferID, entriesByID[id] == nil else { revision += 1; return }
        let descriptor = FetchDescriptor<TransferReceipt>(predicate: #Predicate { $0.transferID == id })
        guard let receipt = try context.fetch(descriptor).first else { throw LedgerError.save }
        receipts[id] = receipt
        provenance[id] = try context.fetch(FetchDescriptor<EntryProvenance>(predicate: #Predicate { $0.entryID == id })).first
        for entryID in [id, receipt.chargeID].compactMap({ $0 }) {
            let lookup = FetchDescriptor<Transaction>(predicate: #Predicate { $0.id == entryID })
            guard let entry = try context.fetch(lookup).first else { throw LedgerError.save }
            insertProjection(entry, posting: try entry.posting())
        }
        revision += 1
    }

    @ObservationIgnored var writesPaused = false
    @ObservationIgnored private(set) var saveEpoch: UInt64 = 0

    func persist() throws {
        guard !writesPaused else { context.rollback(); throw LedgerError.save }
        do {
            try context.save()
            saveEpoch &+= 1
            #if !WW_RESCUE
            BackupCoordinator.shared.schedule(self)
            #endif
        }
        catch { context.rollback(); throw LedgerError.save }
    }

    func prefer(_ change: (AppSettings) -> Void) {
        change(settings)
        settings.updatedAt = .now
        do { try persist() } catch { failure = .save }
    }

    func containsHistory(_ id: UUID) -> Bool {
        occurrences.contains { $0.walletID == id } || plans.contains { $0.walletID == id && $0.enabled } || entries.contains { $0.wallet?.id == id || $0.destination?.id == id }
    }

    func currencyLocked(_ id: UUID) -> Bool {
        if containsHistory(id) { return true }
        let assigned = plans.map(\.terms) + occurrences.filter { $0.transferID == nil }.map(\.terms)
        return assigned.contains { data in
            guard let terms = try? JSONDecoder().decode(PlanTerms.self, from: data) else { return true }
            return terms.source == id || terms.feeWallet == id
        }
    }

    func saveWallet(_ draft: WalletDraft, editing existing: Wallet?, locale: Locale, eligibility: EligibilityOverride? = nil) throws {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw LedgerError.name }
        guard let currency = Currency.byCode[draft.code] else { throw LedgerError.wallet }
        let opening = try AmountFormatter.parse(draft.opening, scale: currency.minorUnits, signed: true, locale: locale)
        if let existing, existing.code != draft.code, currencyLocked(existing.id) { throw LedgerError.history }
        let oldOpening = existing.flatMap { Decimal(string: $0.openingText, locale: AmountFormatter.posix) } ?? 0
        let renamed = existing.map { $0.name != name } ?? false
        let wallet = existing ?? Wallet(name: name, code: draft.code, rank: (wallets.last?.rank ?? -1) + 1)
        if eligibility == .ordinary && plans.contains(where: { $0.walletID == wallet.id && $0.enabled }) { throw LedgerError.pauseFirst }
        var override = classifications[wallet.id]
        if let eligibility {
            if eligibility == .automatic {
                if let override { context.delete(override) }
                override = nil
            } else if let override { override.choice = eligibility.rawValue }
            else { let item = WalletClassification(wallet.id, eligibility); context.insert(item); override = item }
        }
        wallet.name = name
        wallet.code = draft.code
        wallet.openingText = AmountFormatter.storage(opening)
        wallet.typeName = draft.type == .other && !draft.customType.isEmpty ? draft.customType : draft.type.rawValue
        wallet.icon = draft.icon
        wallet.tint = draft.tint
        wallet.note = draft.note
        wallet.updatedAt = .now
        if existing == nil { context.insert(wallet) }
        try persist()
        classifications[wallet.id] = override
        if existing == nil { wallets.append(wallet) }
        balances[wallet.id, default: 0] += opening - oldOpening
        if renamed {
            for i in searchRows.indices where searchRows[i].source == wallet.id || searchRows[i].destination == wallet.id {
                let entry = entries[i]
                searchRows[i] = searchEntry(entry, try entry.posting())
            }
        }
        revision += 1
        notice = "Wallet saved"
    }

    func deleteWallet(_ wallet: Wallet) throws {
        guard !containsHistory(wallet.id) else { throw LedgerError.history }
        let id = wallet.id
        let index = wallets.firstIndex { $0.id == id }
        let plan = plans.first { $0.walletID == id }
        if let plan { context.delete(plan) }
        if let override = classifications[id] { context.delete(override) }
        context.delete(wallet)
        try persist()
        if let index { wallets.remove(at: index) }
        if QuickLedger.preferredWallet == id { QuickLedger.preferredWallet = nil }
        plans.removeAll { $0.walletID == id }; classifications[id] = nil
        balances[id] = nil
        revision += 1
        notice = "Wallet deleted"
    }

    func reorder(_ sorted: [Wallet]) throws {
        for (rank, wallet) in sorted.enumerated() { wallet.rank = rank }
        try persist()
        wallets = sorted
        revision += 1
    }

    func saveEntry(_ draft: EntryDraft, editing existing: Transaction?, locale: Locale) throws {
        if let existing, isProtected(existing.id) { throw LedgerError.linked }
        if draft.kind == .transfer {
            try saveTransfer(draft, existing: existing, locale: locale)
            return
        }
        guard let wallet = wallets.first(where: { $0.id == draft.source }),
              let currency = Currency.byCode[wallet.code] else { throw LedgerError.wallet }
        let previous = try existing?.posting()
        let hasReceipt = existing.flatMap { receipts[$0.id] } != nil
        let amount = try AmountFormatter.parse(draft.amount, scale: currency.minorUnits, locale: locale)
        let quote = draft.chargeEnabled ? try preview(draft, locale: locale, saved: existing.flatMap { receipts[$0.id] }) : nil
        let ledgerAmount = draft.kind == .expense ? quote?.netPrincipal ?? amount : amount
        let posting = try Posting(kind: draft.kind, source: wallet.id, code: wallet.code, amount: ledgerAmount)
        let categoryName = draft.category.trimmingCharacters(in: .whitespacesAndNewlines)
        var category: TransactionCategory?
        do {
            guard !categoryName.isEmpty else { throw LedgerError.category }
            category = categories.first { $0.kindName == draft.kind.rawValue && $0.name.localizedCaseInsensitiveCompare(categoryName) == .orderedSame }
            if category == nil {
                let new = TransactionCategory(name: categoryName, kind: draft.kind)
                context.insert(new)
                category = new
            }
        }
        if let existing, quote == nil { removeReceipt(existing.id) }
        let entry = existing ?? Transaction()
        if existing == nil {
            if let id = draft.submissionID { entry.id = id }
            context.insert(entry)
        }
        entry.wallet = wallet
        entry.destination = nil
        entry.category = category
        entry.kindName = draft.kind.rawValue
        entry.amountText = AmountFormatter.storage(ledgerAmount)
        entry.code = wallet.code
        entry.destinationCode = nil
        entry.receivedText = "0"
        entry.feeText = "0"
        entry.rateText = posting.effectiveRate.map(AmountFormatter.storage)
        entry.date = draft.date
        entry.note = draft.note
        entry.updatedAt = .now
        let stamp = stageProvenance(entry, new: existing == nil, shortcut: draft.submissionID != nil)
        do {
            if let quote {
                let payer = try lookup(draft.feePayer ?? wallet.id)
                let receipt = try stageReceipt(quote, id: entry.id, payer: payer, operation: draft.operation)
                stageCharge(quote, receipt: receipt, payer: payer, date: entry.date)
            }
            try persist()
        } catch { context.rollback(); throw error }
        provenance[entry.id] = stamp
        if hasReceipt || quote != nil { try reload(); notice = "Entry saved"; return }
        if let previous { removeProjection(entry.id, at: entries.firstIndex { $0.id == entry.id }, posting: previous) }
        insertProjection(entry, posting: posting)
        if let category, !categories.contains(where: { $0.id == category.id }) {
            categories.append(category)
            categories.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
        revision += 1
        notice = "Entry saved"
    }

    func deleteEntry(_ entry: Transaction) throws {
        guard !isProtected(entry.id) else { throw LedgerError.linked }
        let id = entry.id
        if let stamp = provenance[id] { context.delete(stamp) }
        if receipts[id] != nil {
            removeReceipt(id); context.delete(entry); try persist(); try reload(); return
        }
        let posting = try entry.posting()
        let index = entries.firstIndex { $0.id == id }
        context.delete(entry)
        try persist()
        provenance[id] = nil
        removeProjection(id, at: index, posting: posting)
        revision += 1
        notice = "Entry deleted"
    }

    func prepareRates(from source: String, to targets: [String?]) async {
        let missing = targets.compactMap { $0 }.filter { fx(source, $0, at: .now) == nil }
        if !missing.isEmpty { await refreshIfNeeded(Set(missing.map { CurrencyPair(from: source, to: $0) })) }
    }

    func refreshIfNeeded(_ pairs: Set<CurrencyPair>) async {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-WorldWalletUITests") { return }
        #endif
        guard !pairs.isEmpty else { return }
        if let automaticRefresh {
            await automaticRefresh.value
            return
        }
        let now = Date.now
        if let lastAttempt, now.timeIntervalSince(lastAttempt) < 60 { return }
        if let lastFetch, (0..<21_600).contains(now.timeIntervalSince(lastFetch)),
           pairs.allSatisfy({ quote(for: $0, at: now) != nil }) { return }
        // The request downloads all codes. A quick swap or tab change must not cancel it.
        let token = generation
        let task = Task { @MainActor in
            guard token == generation, !Task.isCancelled else { return }
            await refresh(pairs: pairs, automatic: true)
        }
        automaticRefresh = task
        await task.value
        if token == generation { automaticRefresh = nil }
    }

    private func saveQuotes(_ fresh: [Quotation], at now: Date) throws {
        let next = Quotation.ranked(fresh + quotations, at: now)
        let old = try context.fetch(FetchDescriptor<ExchangeRateSnapshot>())
        var pending = next
        for snapshot in old {
            if let index = pending.firstIndex(where: { quote in
                quote.provider == snapshot.provider && quote.base == snapshot.base &&
                quote.quotedDay == snapshot.quotedDay && snapshot.quotes.count == quote.values.count &&
                snapshot.quotes.allSatisfy { row in quote.values[row.code].map(AmountFormatter.storage) == row.value }
            }) {
                if fresh.contains(pending.remove(at: index)) { snapshot.fetchedAt = now }
            } else { context.delete(snapshot) }
        }
        for quote in pending {
            let snapshot = ExchangeRateSnapshot(provider: quote.provider, base: quote.base, day: quote.quotedDay)
            context.insert(snapshot)
            for (code, value) in quote.values {
                let row = ExchangeRate(code: code, rate: value)
                context.insert(row)
                row.snapshot = snapshot
            }
        }
        try persist()
        quotations = next
    }

    func refresh(pairs: Set<CurrencyPair>? = nil, automatic: Bool = false) async {
        guard !refreshing else { return }
        let requested = pairs ?? walletPairs
        let before = requested.map { ($0, quote(for: $0)) }
        let previous = quotations
        let token = generation
        refreshing = true
        lastAttempt = .now
        if !automatic {
            notice = nil
            if failure == .rate { failure = nil }
        }
        defer { if generation == token { refreshing = false } }
        do {
            let fresh = try await service.refresh()
            guard generation == token, !Task.isCancelled else { return }
            let now = Date.now
            try saveQuotes(fresh, at: now)
            downloaded = fresh
            guard before.allSatisfy({ pair, _ in
                guard let current = quote(for: pair, at: now) else { return false }
                return fresh.contains(current)
            }), quotations.contains(where: { fresh.contains($0) && $0.usableForValuation(at: now) })
            else {
                refreshFailed = true
                if !automatic { failure = .rate }
                return
            }
            lastFetch = now
            refreshFailed = false
            if !automatic {
                let changed = before.isEmpty ? previous != quotations : before.contains { pair, old in
                    let current = quote(for: pair)
                    return current?.stamp != old?.stamp ||
                        current?.table.rate(from: pair.from, to: pair.to) != old?.table.rate(from: pair.from, to: pair.to)
                }
                notice = changed ? "Rates updated" : "No new rates"
            }
        } catch {
            guard token == generation else { return }
            if Task.isCancelled { lastAttempt = nil; return }
            refreshFailed = true
            downloaded = []
            if !automatic { failure = (error as? LedgerError) ?? .rate }
        }
    }

    func clear() throws {
        let snapshots = try context.fetch(FetchDescriptor<ExchangeRateSnapshot>())
        provenance.values.forEach { context.delete($0) }
        entries.forEach { context.delete($0) }
        categories.forEach { context.delete($0) }
        wallets.forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<WalletClassification>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<CalculationRecord>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<TransferReceipt>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<InvestmentOccurrence>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<InvestmentPlan>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<StoredFeeRule>()).forEach { context.delete($0) }
        snapshots.forEach { context.delete($0) }
        settings.base = "CNY"
        settings.hidden = false
        settings.haptics = true
        settings.language = "System"
        settings.appearance = "System"
        settings.favorites = []
        settings.recent = []
        settings.updatedAt = .now
        try persist()
        QuickLedger.preferredWallet = nil
        generation = UUID()
        automaticRefresh?.cancel()
        automaticRefresh = nil
        refreshing = false
        refreshFailed = false
        quotations = []
        lastFetch = nil
        lastAttempt = nil
        downloaded = nil
        try reload()
        resetID = UUID()
        notice = "Local data cleared"
    }
}
