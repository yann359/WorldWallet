#if !WW_RESCUE
import Foundation
import SwiftData

enum BackupError: Error { case invalid, password, empty, changed, space, busy, version, size }

// Format 1 is independent of the SwiftData object graph. Inverse relationships
// are rebuilt from their owning IDs. Decimal strings and JSON blobs stay intact.
struct LedgerArchive: Codable, Equatable, Sendable {
    let format: Int
    let model: Int
    let version: String
    let created: Date
    let preferred: UUID?
    let balances: [String: String]
    let settings: [AppSettingsRow]
    let wallets: [WalletRow]
    let categories: [TransactionCategoryRow]
    let entries: [TransactionRow]
    let origins: [EntryProvenanceRow]
    let classes: [WalletClassificationRow]
    let rules: [StoredFeeRuleRow]
    let plans: [InvestmentPlanRow]
    let events: [InvestmentOccurrenceRow]
    let receipts: [TransferReceiptRow]
    let calculations: [CalculationRecordRow]
    let snapshots: [ExchangeRateSnapshotRow]
    let rates: [ExchangeRateRow]

    struct AppSettingsRow: Codable, Equatable, Sendable {
        let id: String
        let base: String
        let language: String
        let appearance: String
        let hidden: Bool
        let haptics: Bool
        let favorites: [String]
        let recent: [String]
        let updatedAt: Date
    }

    struct WalletRow: Codable, Equatable, Sendable {
        let id: UUID
        let name: String
        let code: String
        let openingText: String
        let icon: String
        let tint: String
        let typeName: String
        let note: String
        let rank: Int
        let createdAt: Date
        let updatedAt: Date
    }

    struct TransactionCategoryRow: Codable, Equatable, Sendable {
        let id: UUID
        let name: String
        let kindName: String
        let createdAt: Date
    }

    struct TransactionRow: Codable, Equatable, Sendable {
        let id: UUID
        let walletID: UUID?
        let destinationID: UUID?
        let categoryID: UUID?
        let kindName: String
        let code: String
        let amountText: String
        let destinationCode: String?
        let receivedText: String
        let feeText: String
        let rateText: String?
        let date: Date
        let note: String
        let createdAt: Date
        let updatedAt: Date
    }

    struct EntryProvenanceRow: Codable, Equatable, Sendable {
        let entryID: UUID
        let origin: String
        let paidIn: String
        let booked: Date
        let base: String?
        let multiplier: String?
        let quoteDay: String?
    }

    struct WalletClassificationRow: Codable, Equatable, Sendable {
        let walletID: UUID
        let choice: String
    }

    struct StoredFeeRuleRow: Codable, Equatable, Sendable {
        let id: UUID
        let contents: Data
    }

    struct InvestmentPlanRow: Codable, Equatable, Sendable {
        let walletID: UUID
        let terms: Data
        let enabled: Bool
        let cursor: Date
    }

    struct InvestmentOccurrenceRow: Codable, Equatable, Sendable {
        let key: String
        let walletID: UUID
        let due: Date
        let terms: Data
        let ruleSnapshot: Data?
        let problem: String?
        let transferID: UUID?
        let credited: String?
        let currency: String?
    }

    struct TransferReceiptRow: Codable, Equatable, Sendable {
        let transferID: UUID
        let chargeID: UUID?
        let feeWallet: UUID
        let quoteData: Data
        let operation: String
        let occurrence: String?
    }

    struct CalculationRecordRow: Codable, Equatable, Sendable {
        let id: UUID
        let expression: String
        let result: String
        let date: Date
    }

    struct ExchangeRateSnapshotRow: Codable, Equatable, Sendable {
        let id: UUID
        let provider: String
        let base: String
        let quotedDay: String
        let fetchedAt: Date
    }

    struct ExchangeRateRow: Codable, Equatable, Sendable {
        let id: UUID
        let code: String
        let value: String
        let snapshotID: UUID?
    }

    init(_ context: ModelContext, preferred: UUID?, created: Date = .now,
         version: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.7.0",
         model: Int = 3) throws {
        format = 1
        self.model = model
        self.version = version
        self.created = created
        self.preferred = preferred
        settings = try context.fetch(FetchDescriptor<AppSettings>()).map { value in
            AppSettingsRow(
                id: value.id,
                base: value.base,
                language: value.language,
                appearance: value.appearance,
                hidden: value.hidden,
                haptics: value.haptics,
                favorites: value.favorites,
                recent: value.recent,
                updatedAt: value.updatedAt
            )
        }.sorted { $0.id < $1.id }
        wallets = try context.fetch(FetchDescriptor<Wallet>()).map { value in
            WalletRow(
                id: value.id,
                name: value.name,
                code: value.code,
                openingText: value.openingText,
                icon: value.icon,
                tint: value.tint,
                typeName: value.typeName,
                note: value.note,
                rank: value.rank,
                createdAt: value.createdAt,
                updatedAt: value.updatedAt
            )
        }.sorted { $0.id.uuidString < $1.id.uuidString }
        categories = try context.fetch(FetchDescriptor<TransactionCategory>()).map { value in
            TransactionCategoryRow(
                id: value.id,
                name: value.name,
                kindName: value.kindName,
                createdAt: value.createdAt
            )
        }.sorted { $0.id.uuidString < $1.id.uuidString }
        entries = try context.fetch(FetchDescriptor<Transaction>()).map { value in
            TransactionRow(
                id: value.id,
                walletID: value.wallet?.id,
                destinationID: value.destination?.id,
                categoryID: value.category?.id,
                kindName: value.kindName,
                code: value.code,
                amountText: value.amountText,
                destinationCode: value.destinationCode,
                receivedText: value.receivedText,
                feeText: value.feeText,
                rateText: value.rateText,
                date: value.date,
                note: value.note,
                createdAt: value.createdAt,
                updatedAt: value.updatedAt
            )
        }.sorted { $0.id.uuidString < $1.id.uuidString }
        origins = try context.fetch(FetchDescriptor<EntryProvenance>()).map { value in
            EntryProvenanceRow(
                entryID: value.entryID,
                origin: value.origin,
                paidIn: value.paidIn,
                booked: value.booked,
                base: value.base,
                multiplier: value.multiplier,
                quoteDay: value.quoteDay
            )
        }.sorted { $0.entryID.uuidString < $1.entryID.uuidString }
        classes = try context.fetch(FetchDescriptor<WalletClassification>()).map { value in
            WalletClassificationRow(
                walletID: value.walletID,
                choice: value.choice
            )
        }.sorted { $0.walletID.uuidString < $1.walletID.uuidString }
        rules = try context.fetch(FetchDescriptor<StoredFeeRule>()).map { value in
            StoredFeeRuleRow(
                id: value.id,
                contents: value.contents
            )
        }.sorted { $0.id.uuidString < $1.id.uuidString }
        plans = try context.fetch(FetchDescriptor<InvestmentPlan>()).map { value in
            InvestmentPlanRow(
                walletID: value.walletID,
                terms: value.terms,
                enabled: value.enabled,
                cursor: value.cursor
            )
        }.sorted { $0.walletID.uuidString < $1.walletID.uuidString }
        events = try context.fetch(FetchDescriptor<InvestmentOccurrence>()).map { value in
            InvestmentOccurrenceRow(
                key: value.key,
                walletID: value.walletID,
                due: value.due,
                terms: value.terms,
                ruleSnapshot: value.ruleSnapshot,
                problem: value.problem,
                transferID: value.transferID,
                credited: value.credited,
                currency: value.currency
            )
        }.sorted { $0.key < $1.key }
        receipts = try context.fetch(FetchDescriptor<TransferReceipt>()).map { value in
            TransferReceiptRow(
                transferID: value.transferID,
                chargeID: value.chargeID,
                feeWallet: value.feeWallet,
                quoteData: value.quoteData,
                operation: value.operation,
                occurrence: value.occurrence
            )
        }.sorted { $0.transferID.uuidString < $1.transferID.uuidString }
        calculations = try context.fetch(FetchDescriptor<CalculationRecord>()).map { value in
            CalculationRecordRow(
                id: value.id,
                expression: value.expression,
                result: value.result,
                date: value.date
            )
        }.sorted { $0.id.uuidString < $1.id.uuidString }
        snapshots = try context.fetch(FetchDescriptor<ExchangeRateSnapshot>()).map { value in
            ExchangeRateSnapshotRow(
                id: value.id,
                provider: value.provider,
                base: value.base,
                quotedDay: value.quotedDay,
                fetchedAt: value.fetchedAt
            )
        }.sorted { $0.id.uuidString < $1.id.uuidString }
        rates = try context.fetch(FetchDescriptor<ExchangeRate>()).map { value in
            ExchangeRateRow(
                id: value.id,
                code: value.code,
                value: value.value,
                snapshotID: value.snapshot?.id
            )
        }.sorted { $0.id.uuidString < $1.id.uuidString }
        balances = try Self.reconcile(wallets, entries)
        try validate()
    }

    func install(into context: ModelContext) throws {
        try validate()
        guard !context.hasChanges, try context.fetchCount(FetchDescriptor<AppSettings>()) == 0,
              try context.fetchCount(FetchDescriptor<Wallet>()) == 0 else { throw BackupError.invalid }
        context.autosaveEnabled = false
        for row in self.settings {
            let value = AppSettings()
            context.insert(value)
            value.id = row.id
            value.base = row.base
            value.language = row.language
            value.appearance = row.appearance
            value.hidden = row.hidden
            value.haptics = row.haptics
            value.favorites = row.favorites
            value.recent = row.recent
            value.updatedAt = row.updatedAt
        }
        var walletsByID = [UUID: Wallet]()
        for row in self.wallets {
            let value = Wallet(name: row.name, code: row.code, rank: row.rank)
            context.insert(value)
            value.id = row.id
            value.openingText = row.openingText
            value.icon = row.icon
            value.tint = row.tint
            value.typeName = row.typeName
            value.note = row.note
            value.createdAt = row.createdAt
            value.updatedAt = row.updatedAt
            walletsByID[row.id] = value
        }
        var categoriesByID = [UUID: TransactionCategory]()
        for row in self.categories {
            let value = TransactionCategory(name: row.name, kind: .expense)
            context.insert(value)
            value.id = row.id
            value.kindName = row.kindName
            value.createdAt = row.createdAt
            categoriesByID[row.id] = value
        }
        var entriesByID = [UUID: Transaction]()
        for row in self.entries {
            let value = Transaction()
            context.insert(value)
            value.id = row.id
            value.wallet = row.walletID.flatMap { walletsByID[$0] }
            value.destination = row.destinationID.flatMap { walletsByID[$0] }
            value.category = row.categoryID.flatMap { categoriesByID[$0] }
            value.kindName = row.kindName
            value.code = row.code
            value.amountText = row.amountText
            value.destinationCode = row.destinationCode
            value.receivedText = row.receivedText
            value.feeText = row.feeText
            value.rateText = row.rateText
            value.date = row.date
            value.note = row.note
            value.createdAt = row.createdAt
            value.updatedAt = row.updatedAt
            entriesByID[row.id] = value
        }
        for row in self.origins {
            guard let entry = entriesByID[row.entryID] else { throw BackupError.invalid }
            let value = EntryProvenance(entry, origin: .legacy)
            context.insert(value)
            value.entryID = row.entryID
            value.origin = row.origin
            value.paidIn = row.paidIn
            value.booked = row.booked
            value.base = row.base
            value.multiplier = row.multiplier
            value.quoteDay = row.quoteDay
        }
        for row in self.classes {
            let value = WalletClassification(row.walletID, .automatic)
            context.insert(value)
            value.choice = row.choice
        }
        for row in self.rules {
            let value = try StoredFeeRule(JSONDecoder().decode(FeeRule.self, from: row.contents))
            context.insert(value)
            value.id = row.id
            value.contents = row.contents
        }
        for row in self.plans {
            let value = InvestmentPlan(walletID: row.walletID, terms: row.terms, cursor: row.cursor, enabled: row.enabled)
            context.insert(value)
        }
        for row in self.events {
            let value = InvestmentOccurrence(key: row.key, walletID: row.walletID, due: row.due, terms: row.terms)
            context.insert(value)
            value.ruleSnapshot = row.ruleSnapshot
            value.problem = row.problem
            value.transferID = row.transferID
            value.credited = row.credited
            value.currency = row.currency
        }
        for row in self.receipts {
            let value = try TransferReceipt(id: row.transferID, payer: row.feeWallet, quote: JSONDecoder().decode(FeeQuote.self, from: row.quoteData), operation: .transfer)
            context.insert(value)
            value.quoteData = row.quoteData
            value.chargeID = row.chargeID
            value.operation = row.operation
            value.occurrence = row.occurrence
        }
        for row in self.calculations {
            let value = CalculationRecord(expression: row.expression, result: row.result)
            context.insert(value)
            value.id = row.id
            value.date = row.date
        }
        var snapshotsByID = [UUID: ExchangeRateSnapshot]()
        for row in self.snapshots {
            let value = ExchangeRateSnapshot(provider: row.provider, base: row.base, day: row.quotedDay)
            context.insert(value)
            value.id = row.id
            value.fetchedAt = row.fetchedAt
            snapshotsByID[row.id] = value
        }
        for row in self.rates {
            let value = ExchangeRate(code: row.code, rate: 1)
            context.insert(value)
            value.id = row.id
            value.value = row.value
            value.snapshot = row.snapshotID.flatMap { snapshotsByID[$0] }
        }
        try context.save()
    }

    func validate() throws {
        guard format == 1, (1...3).contains(model) else { throw BackupError.version }
        func unique<T: Hashable>(_ keys: [T]) throws {
            guard Set(keys).count == keys.count else { throw BackupError.invalid }
        }
        try unique(settings.map(\.id))
        try unique(wallets.map(\.id))
        try unique(categories.map(\.id))
        try unique(entries.map(\.id))
        try unique(origins.map(\.entryID))
        try unique(classes.map(\.walletID))
        try unique(rules.map(\.id))
        try unique(plans.map(\.walletID))
        try unique(events.map(\.key))
        try unique(receipts.map(\.transferID))
        try unique(calculations.map(\.id))
        try unique(snapshots.map(\.id))
        try unique(rates.map(\.id))
        try unique(receipts.compactMap(\.chargeID))
        try unique(events.compactMap(\.transferID))
        guard settings.count == 1, settings[0].id == "local", Currency.byCode[settings[0].base] != nil,
              !version.isEmpty, !wallets.isEmpty || !calculations.isEmpty || !rules.isEmpty || !categories.isEmpty,
              try Self.reconcile(wallets, entries) == balances else { throw BackupError.invalid }
        let accounts = Dictionary(uniqueKeysWithValues: wallets.map { ($0.id, $0.code) })
        let rows = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
        let links = Dictionary(uniqueKeysWithValues: receipts.map { ($0.transferID, $0) })
        let execution = Dictionary(uniqueKeysWithValues: events.map { ($0.key, $0) })
        let labels = Set(categories.map(\.id))
        let quotes = Set(snapshots.map(\.id))
        let decoder = JSONDecoder()
        guard preferred.map({ accounts[$0] != nil }) ?? true,
              entries.allSatisfy({ $0.categoryID.map(labels.contains) ?? true }),
              categories.allSatisfy({ EntryKind(rawValue: $0.kindName) != nil }),
              rates.allSatisfy({ $0.snapshotID.map(quotes.contains) == true }),
              classes.allSatisfy({ accounts[$0.walletID] != nil && EligibilityOverride(rawValue: $0.choice) != nil }),
              origins.allSatisfy({ rows[$0.entryID]?.code == $0.paidIn && RecordOrigin(rawValue: $0.origin) != nil })
        else { throw BackupError.invalid }
        for row in rules {
            let rule = try decoder.decode(FeeRule.self, from: row.contents)
            guard rule.id == row.id else { throw BackupError.invalid }
            try rule.validate()
        }
        for plan in plans {
            let terms = try decoder.decode(PlanTerms.self, from: plan.terms)
            guard accounts[plan.walletID] != nil, plan.cursor > .distantPast, plan.cursor < .distantFuture,
                  terms.schedule.start > .distantPast, terms.schedule.start < .distantFuture else { throw BackupError.invalid }
        }
        for event in events {
            _ = try decoder.decode(PlanTerms.self, from: event.terms)
            if let data = event.ruleSnapshot { _ = try decoder.decode(FeeRule.self, from: data) }
            guard accounts[event.walletID] != nil else { throw BackupError.invalid }
            if let id = event.transferID {
                guard links[id]?.occurrence == event.key, rows[id]?.destinationID == event.walletID,
                      rows[id]?.receivedText == event.credited, event.currency == accounts[event.walletID]
                else { throw BackupError.invalid }
            } else if event.problem == nil { throw BackupError.invalid }
        }
        for link in receipts {
            let quote = try decoder.decode(FeeQuote.self, from: link.quoteData)
            guard let row = rows[link.transferID], FeeOperation(rawValue: link.operation) != nil,
                  accounts[link.feeWallet] == quote.feeCode, quote.fee >= 0,
                  link.occurrence.map({ execution[$0]?.transferID == link.transferID }) ?? true
            else { throw BackupError.invalid }
            let transfer = row.kindName == EntryKind.transfer.rawValue
            let embedded = transfer && link.feeWallet == row.walletID
            if transfer {
                guard try Self.money(row.receivedText) == quote.received,
                      try Self.money(row.amountText) == quote.netPrincipal,
                      try Self.money(row.feeText) == (embedded ? quote.fee : 0) else { throw BackupError.invalid }
            }
            if let id = link.chargeID {
                guard !embedded, id != row.id, links[id] == nil, let charge = rows[id],
                      charge.walletID == link.feeWallet, charge.kindName == EntryKind.expense.rawValue,
                      try Self.money(charge.amountText) == quote.fee else { throw BackupError.invalid }
            } else if !embedded && quote.fee > 0 { throw BackupError.invalid }
        }
    }

    static func money(_ text: String) throws -> Decimal {
        guard let value = Decimal(string: text, locale: AmountFormatter.posix), !value.isNaN,
              AmountFormatter.storage(value) == text ||
                (text.count <= 40 && text.range(of: #"^-?[0-9]+(\.[0-9]+)?$"#, options: .regularExpression) != nil)
        else { throw BackupError.invalid }
        return value
    }

    private static func reconcile(_ wallets: [WalletRow], _ entries: [TransactionRow]) throws -> [String: String] {
        var amounts = [UUID: Decimal]()
        var codes = [UUID: String]()
        for wallet in wallets {
            let opening = try money(wallet.openingText)
            guard Currency.accepts(opening, code: wallet.code), codes[wallet.id] == nil else { throw BackupError.invalid }
            amounts[wallet.id] = opening
            codes[wallet.id] = wallet.code
        }
        for row in entries {
            guard let source = row.walletID, let kind = EntryKind(rawValue: row.kindName),
                  codes[source] == row.code, row.destinationID.flatMap({ codes[$0] }) == row.destinationCode
            else { throw BackupError.invalid }
            try Posting(kind: kind, source: source, code: row.code, amount: money(row.amountText),
                        target: row.destinationID, targetCode: row.destinationCode,
                        received: money(row.receivedText), fee: money(row.feeText)).apply(to: &amounts)
        }
        return amounts.byAccount
    }
}

extension Dictionary where Key == UUID, Value == Decimal {
    var byAccount: [String: String] {
        Dictionary<String, String>(uniqueKeysWithValues: map { ($0.key.uuidString, AmountFormatter.storage($0.value)) })
    }
}
#endif
