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
    private(set) var quotation: Quotation?
    private(set) var refreshing = false
    private(set) var refreshFailed = false
    private var generation = UUID()
    private let service: ExchangeRateService
    var notice: String?
    var failure: LedgerError?

    init(context: ModelContext, service: ExchangeRateService = ExchangeRateService()) throws {
        container = context.container
        self.context = context
        self.service = service
        context.autosaveEnabled = false
        if let saved = try context.fetch(FetchDescriptor<AppSettings>()).first {
            settings = saved
        } else {
            settings = AppSettings()
            context.insert(settings)
            try context.save()
        }
        try reload()
        if let cached = try context.fetch(FetchDescriptor<ExchangeRateSnapshot>()).first {
            var rates = [String: Decimal]()
            for quote in cached.quotes {
                if let value = Decimal(string: quote.value, locale: AmountFormatter.posix), value > 0 {
                    rates[quote.code] = value
                }
            }
            quotation = Quotation(provider: cached.provider, base: cached.base, quotedDay: cached.quotedDay, values: rates)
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

    func reload() throws {
        classifications = try Dictionary(uniqueKeysWithValues: context.fetch(FetchDescriptor<WalletClassification>()).map { ($0.walletID, $0) })
        plans = try context.fetch(FetchDescriptor<InvestmentPlan>())
        occurrences = try context.fetch(FetchDescriptor<InvestmentOccurrence>(sortBy: [SortDescriptor(\.due)]))
        provenance = Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<EntryProvenance>()).map { ($0.entryID, $0) })
        let saved = try context.fetch(FetchDescriptor<TransferReceipt>())
        receipts = Dictionary(uniqueKeysWithValues: saved.map { ($0.transferID, $0) })
        feeRules = try context.fetch(FetchDescriptor<StoredFeeRule>()).map { try JSONDecoder().decode(FeeRule.self, from: $0.contents) }
        calculations = try context.fetch(FetchDescriptor<CalculationRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)]))
        let accounts = try context.fetch(FetchDescriptor<Wallet>(sortBy: [SortDescriptor(\.rank), SortDescriptor(\.createdAt)]))
        let records = try context.fetch(FetchDescriptor<Transaction>(sortBy: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)]))
        var sums: [UUID: Decimal] = [:]
        for wallet in accounts {
            guard let opening = Decimal(string: wallet.openingText, locale: AmountFormatter.posix),
                  Currency.accepts(opening, code: wallet.code) else { throw LedgerError.invalidAmount }
            sums[wallet.id] = opening
        }
        var index: [SearchEntry] = []
        index.reserveCapacity(records.count)
        for entry in records {
            let posting = try entry.posting()
            posting.apply(to: &sums)
            index.append(searchEntry(entry, posting))
        }
        categories = try context.fetch(FetchDescriptor<TransactionCategory>(sortBy: [SortDescriptor(\.name)]))
        wallets = accounts
        entries = records
        entriesByID = Dictionary(uniqueKeysWithValues: records.map { ($0.id, $0) })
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

    func persist() throws {
        do { try context.save() }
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

    func refresh() async {
        guard !refreshing else { return }
        refreshing = true
        let token = generation
        defer { if generation == token { refreshing = false } }
        do {
            let fresh = try await service.refresh()
            guard generation == token, !Task.isCancelled else { return }
            if let quotation, fresh.quotedDay < quotation.quotedDay { throw LedgerError.rate }
            let old = try context.fetch(FetchDescriptor<ExchangeRateSnapshot>())
            let snapshot = ExchangeRateSnapshot(provider: fresh.provider, base: fresh.base, day: fresh.quotedDay)
            context.insert(snapshot)
            for (code, value) in fresh.values {
                let quote = ExchangeRate(code: code, rate: value)
                context.insert(quote)
                quote.snapshot = snapshot
            }
            old.forEach { context.delete($0) }
            try persist()
            quotation = fresh
            refreshFailed = false
            notice = "Rates updated"
        } catch {
            if token == generation { refreshFailed = true; failure = (error as? LedgerError) ?? .rate }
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
        refreshing = false
        refreshFailed = false
        quotation = nil
        try reload()
        resetID = UUID()
        notice = "Local data cleared"
    }
}
