import AppIntents
import SwiftData
import UIKit

enum QuickEntryKind: String, AppEnum {
    case expense, income, transfer
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Entry type"
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .expense: "Expense", .income: "Income", .transfer: "Transfer"
    ]
    var ledgerKind: EntryKind {
        switch self { case .expense: .expense; case .income: .income; case .transfer: .transfer }
    }
}

extension FeeOperation: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Operation"
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .transfer: "Transfer", .exchange: "Currency exchange", .subscribe: "Fund subscription",
        .redeem: "Fund redemption", .crypto: "Crypto trade", .deposit: "Deposit",
        .withdraw: "Withdrawal", .other: "Other operation"
    ]
}

struct ShortcutWallet: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Wallet"
    static let defaultQuery = WalletQuery()
    let id: UUID
    let name: String
    let code: String
    let type: String
    let icon: String

    @MainActor init(_ wallet: Wallet) {
        id = wallet.id; name = wallet.name; code = wallet.code; icon = WalletSymbol.resolve(wallet.icon)
        type = AccountType(rawValue: wallet.typeName).map { NSLocalizedString($0.rawValue, comment: "") } ?? wallet.typeName
    }
    var displayRepresentation: DisplayRepresentation {
        .init(title: "\(name)", subtitle: "\(code) · \(type)", image: .init(systemName: icon))
    }
}

struct WalletQuery: EntityQuery {
    @MainActor func entities(for identifiers: [UUID]) async throws -> [ShortcutWallet] {
        let wallets = try QuickLedger.model().wallets
        return identifiers.compactMap { id in wallets.first { $0.id == id }.map(ShortcutWallet.init) }
    }
    @MainActor func suggestedEntities() async throws -> [ShortcutWallet] {
        try QuickLedger.wallets(in: QuickLedger.model(), kind: nil)
    }
}

struct ShortcutCategory: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Category"
    static let defaultQuery = CategoryQuery()
    let id: String
    let name: String
    let kind: EntryKind
    var isNew: Bool { id == "new-" + kind.rawValue }
    var displayRepresentation: DisplayRepresentation {
        .init(title: "\(name)", subtitle: "\(NSLocalizedString(kind.rawValue, comment: ""))")
    }

    static func new(_ kind: EntryKind) -> Self {
        .init(id: "new-" + kind.rawValue, name: String(localized: "New category"), kind: kind)
    }
}

struct CategoryQuery: EntityQuery {
    @MainActor func entities(for identifiers: [String]) async throws -> [ShortcutCategory] {
        let options = try suggested(in: QuickLedger.model())
        return identifiers.compactMap { id in options.first { $0.id == id } }
    }
    @MainActor func suggestedEntities() async throws -> [ShortcutCategory] {
        try suggested(in: QuickLedger.model())
    }
    @MainActor private func suggested(in model: LedgerViewModel) -> [ShortcutCategory] {
        [.expense, .income].flatMap { QuickLedger.categories(in: model, kind: $0) }
    }
}

enum QuickEntryError: LocalizedError {
    case noWallet, noDestination, stale, duplicate, requestID
    var errorDescription: String? {
        switch self {
        case .noWallet: String(localized: "Create a wallet in World Wallet first.")
        case .noDestination: String(localized: "A transfer needs a second wallet.")
        case .stale: String(localized: "This choice changed. Run the shortcut again.")
        case .duplicate: String(localized: "This request has already been recorded.")
        case .requestID: String(localized: "Use a unique UUID for each payment.")
        }
    }
}

extension LedgerError: LocalizedError {
    var errorDescription: String? { NSLocalizedString(rawValue, comment: "") }
}

@MainActor enum QuickLedger {
    #if DEBUG && targetEnvironment(simulator)
    static var simulatedLedger: LedgerViewModel?
    #endif
    static func model() throws -> LedgerViewModel {
        #if DEBUG && targetEnvironment(simulator)
        if let simulatedLedger { return simulatedLedger }
        #endif
        return try PlanRefresh.productionModel()
    }

    // Keep numeric App Intent parameters. A decimal Number converted via Foundation
    // or by scaling its integer digits can differ from a Double literal by one ULP.
    static func amountText(_ number: Double, code: String, allowZero: Bool = false) throws -> String {
        guard let currency = Currency.byCode[code] else { throw LedgerError.wallet }
        guard number.isFinite, number >= 0, number < 1e15 else { throw LedgerError.invalidAmount }
        if number == 0 {
            guard allowZero else { throw LedgerError.positive }
            return "0"
        }

        func exact(_ input: Double) -> Decimal? {
            guard let value = Decimal(string: String(input), locale: AmountFormatter.posix),
                  !value.isNaN, value > 0, Currency.accepts(value, code: code),
                  Double(AmountFormatter.storage(value)) == input else { return nil }
            return value
        }
        if let value = exact(number) { return AmountFormatter.storage(value) }

        // No general rounding or epsilon. Require a valid adjacent decimal that
        // reproduces the original bits via a known decimal-to-Double conversion.
        let scale = currency.minorUnits
        guard scale > 0 else { throw LedgerError.invalidAmount }
        let factor = Decimal(sign: .plus, exponent: scale, significand: 1)
        for neighbor in [number.nextDown, number.nextUp] {
            guard let value = exact(neighbor) else { continue }
            let units = value * factor
            guard units < Decimal(1_000_000_000_000_000) else { continue }
            let digits = NSDecimalNumber(decimal: units).doubleValue
            let unit = 1.0 / NSDecimalNumber(decimal: factor).doubleValue
            var divided = digits
            for _ in 0..<scale { divided /= 10 }
            if NSDecimalNumber(decimal: value).doubleValue == number ||
                digits * unit == number || divided == number {
                return AmountFormatter.storage(value)
            }
        }
        throw LedgerError.invalidAmount
    }

    static func nonblank(_ text: String?) -> String? {
        guard let value = text?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    static let preferenceKey = "quickEntry.defaultExpenseWallet"
    static var preferredWallet: UUID? {
        get { UserDefaults.standard.string(forKey: preferenceKey).flatMap(UUID.init(uuidString:)) }
        set { UserDefaults.standard.set(newValue?.uuidString, forKey: preferenceKey) }
    }

    // Keep the wallet's manual rank and category's alphabetical order as tie breakers.
    static func wallets(in model: LedgerViewModel, kind: EntryKind?, excluding source: UUID? = nil) -> [ShortcutWallet] {
        var recent = [UUID: Date]()
        for entry in model.entries where kind == nil || entry.kindName == kind?.rawValue {
            let wallet = source == nil ? entry.wallet : entry.destination
            if let id = wallet?.id { recent[id] = max(recent[id] ?? .distantPast, entry.createdAt) }
        }
        let preferred = kind == .expense ? preferredWallet : nil
        return model.wallets.filter { $0.id != source }.sorted { a, b in
            if a.id != b.id && (a.id == preferred || b.id == preferred) { return a.id == preferred }
            return (recent[a.id] ?? .distantPast) > (recent[b.id] ?? .distantPast)
        }.map(ShortcutWallet.init)
    }

    static func categories(in model: LedgerViewModel, kind: EntryKind) -> [ShortcutCategory] {
        var recent = [UUID: Date]()
        for entry in model.entries where entry.kindName == kind.rawValue {
            if let id = entry.category?.id { recent[id] = max(recent[id] ?? .distantPast, entry.createdAt) }
        }
        return model.categories.filter { $0.kindName == kind.rawValue }.sorted {
            (recent[$0.id] ?? .distantPast) > (recent[$1.id] ?? .distantPast)
        }.map { ShortcutCategory(id: $0.id.uuidString, name: $0.name, kind: kind) } + [.new(kind)]
    }

    static func selectWallet(_ parameter: IntentParameter<ShortcutWallet?>, value: ShortcutWallet?,
                             choices: [ShortcutWallet], destination: Bool = false) async throws -> ShortcutWallet {
        guard let first = choices.first else { throw destination ? QuickEntryError.noDestination : .noWallet }
        if let value {
            guard choices.contains(where: { $0.id == value.id && $0.code == value.code }) else { throw QuickEntryError.stale }
            return value
        }
        if choices.count == 1 { return first }
        return try await parameter.requestDisambiguation(among: choices, dialog: destination ? "Destination wallet" : "Choose wallet")
    }

    static func selectCategory(_ parameter: IntentParameter<ShortcutCategory?>, value: ShortcutCategory?,
                               newName: String?, nameParameter: IntentParameter<String?>,
                               model: LedgerViewModel, kind: EntryKind) async throws -> (ShortcutCategory, String?) {
        let choices = categories(in: model, kind: kind)
        let selected: ShortcutCategory
        if let value { selected = value }
        else if newName != nil || choices.count == 1 { selected = .new(kind) }
        else { selected = try await parameter.requestDisambiguation(among: choices, dialog: "Choose a category") }
        guard choices.contains(where: { $0.id == selected.id }) else { throw QuickEntryError.stale }
        if selected.isNew && newName == nil {
            return (selected, try await nameParameter.requestValue("Category name"))
        }
        return (selected, newName)
    }

    // No suspension between revalidating all entity IDs and the shared service's single save.
    static func commit(_ draft: EntryDraft, source: ShortcutWallet, target: ShortcutWallet? = nil,
                       payer: ShortcutWallet? = nil, category: ShortcutCategory? = nil,
                       in model: LedgerViewModel, locale: Locale = .current) throws {
        try Task.checkCancellation()
        guard !model.writesPaused else { throw QuickEntryError.stale }
        guard let id = draft.submissionID else { throw QuickEntryError.requestID }
        let existing = FetchDescriptor<Transaction>(predicate: #Predicate { $0.id == id })
        guard try model.context.fetchCount(existing) == 0 else { throw QuickEntryError.duplicate }
        for choice in [source, target, payer].compactMap({ $0 }) {
            guard model.wallets.contains(where: { $0.id == choice.id && $0.code == choice.code }) else { throw QuickEntryError.stale }
        }
        var posting = draft
        posting.source = source.id; posting.target = target?.id; posting.feePayer = payer?.id
        if posting.kind != .transfer {
            guard let category, category.kind == posting.kind else { throw LedgerError.category }
            if !category.isNew {
                guard let current = model.categories.first(where: { $0.id.uuidString == category.id && $0.kindName == posting.kind.rawValue }) else { throw QuickEntryError.stale }
                posting.category = current.name
            }
        }
        posting.rule = model.defaultRule(wallet: source.id, operation: posting.operation, payer: payer?.id)
        try model.saveEntry(posting, editing: nil, locale: locale)
    }

    static func requestID(_ input: String?, fallback: UUID) throws -> UUID {
        guard let input = nonblank(input) else { return fallback }
        guard let id = UUID(uuidString: input) else { throw QuickEntryError.requestID }
        return id
    }
}

struct QuickLedgerIntent: AppIntent {
    static let title: LocalizedStringResource = "Quick entry"
    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .background }
    #endif
    static let openAppWhenRun = false
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication
    private let invocationID = UUID()
    @Parameter(title: "Entry type") var kind: QuickEntryKind?
    @Parameter(title: "Amount") var amount: Double?
    @Parameter(title: "Wallet") var wallet: ShortcutWallet?
    @Parameter(title: "Category") var category: ShortcutCategory?
    @Parameter(title: "Category name") var newCategory: String?
    @Parameter(title: "Destination wallet") var destination: ShortcutWallet?
    @Parameter(title: "Amount received") var received: Double?
    @Parameter(title: "Operation") var feeOperation: FeeOperation?
    @Parameter(title: "Actual fee") var fee: Double?
    @Parameter(title: "Fee wallet") var payer: ShortcutWallet?
    @Parameter(title: "Deduct fee from principal", default: false) var included: Bool
    @Parameter(title: "Source to fee currency", inputOptions: .init(keyboardType: .numbersAndPunctuation, autocorrect: false)) var feeRate: String?
    @Parameter(title: "Optional note") var note: String?
    @Parameter(title: "Request ID") var requestKey: String?

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        try await record { try await $amount.requestValue("Amount") }
        return .result(dialog: "Entry saved")
    }

    @MainActor func record(requestAmount: () async throws -> Double) async throws {
        let model = try QuickLedger.model()
        guard !model.wallets.isEmpty else { throw QuickEntryError.noWallet }
        let type: QuickEntryKind
        if let kind { type = kind } else { type = try await $kind.requestValue("Entry type") }
        let entryKind = type.ledgerKind
        guard entryKind != .transfer || model.wallets.count >= 2 else { throw QuickEntryError.noDestination }
        var draft = EntryDraft(kind: entryKind)
        draft.submissionID = try QuickLedger.requestID(requestKey, fallback: invocationID)
        let entered: Double
        if let amount { entered = amount } else { entered = try await requestAmount() }
        let source = try await QuickLedger.selectWallet($wallet, value: wallet, choices: QuickLedger.wallets(in: model, kind: entryKind))
        draft.amount = try QuickLedger.amountText(entered, code: source.code)
        var target: ShortcutWallet?
        var selection: ShortcutCategory?
        draft.operation = feeOperation ?? (entryKind == .income ? .deposit : entryKind == .expense ? .withdraw : .transfer)
        if entryKind == .transfer {
            let other = try await QuickLedger.selectWallet($destination, value: destination,
                choices: QuickLedger.wallets(in: model, kind: .transfer, excluding: source.id), destination: true)
            target = other
            if source.code == other.code, let received {
                guard try QuickLedger.amountText(received, code: other.code) == draft.amount else { throw LedgerError.differentAmounts }
            } else if source.code != other.code {
                if let received { draft.received = try QuickLedger.amountText(received, code: other.code) }
                else { draft.received = try QuickLedger.amountText(await $received.requestValue("Amount received in \(other.code)"), code: other.code) }
            }
        } else {
            let result = try await QuickLedger.selectCategory($category, value: category, newName: QuickLedger.nonblank(newCategory),
                nameParameter: $newCategory, model: model, kind: entryKind)
            selection = result.0; draft.category = result.1 ?? ""
        }
        let rate = QuickLedger.nonblank(feeRate)
        let feeCode = payer?.code ?? source.code
        draft.chargeEnabled = feeOperation != nil || fee != nil || payer != nil || included || rate != nil
        draft.feeMode = included ? .included : .extra
        draft.feeExchangeRate = rate ?? ""
        if let fee { draft.fee = try QuickLedger.amountText(fee, code: feeCode, allowZero: true) }
        else if (entryKind == .transfer || draft.chargeEnabled) &&
                    model.defaultRule(wallet: source.id, operation: draft.operation, payer: payer?.id) == nil {
            let actual = try await $fee.requestValue("Actual fee in \(feeCode) (enter 0 if none)")
            draft.fee = try QuickLedger.amountText(actual, code: feeCode, allowZero: true)
        }
        await model.prepareRates(from: source.code, to: [model.settings.base, target?.code, payer?.code])
        draft.note = note ?? ""; draft.date = .now
        try QuickLedger.commit(draft, source: source, target: target, payer: payer, category: selection, in: model)
    }
}

struct QuickExpenseIntent: AppIntent {
    static let title: LocalizedStringResource = "Quick expense"
    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .background }
    #endif
    static let openAppWhenRun = false
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication
    private let invocationID = UUID()
    @Parameter(title: "Amount") var amount: Double?
    @Parameter(title: "Wallet") var wallet: ShortcutWallet?
    @Parameter(title: "Category") var category: ShortcutCategory?
    @Parameter(title: "Category name") var newCategory: String?
    @Parameter(title: "Optional note") var note: String?
    @Parameter(title: "Request ID") var requestKey: String?

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = try QuickLedger.model()
        let choices = QuickLedger.wallets(in: model, kind: .expense)
        guard !choices.isEmpty else { throw QuickEntryError.noWallet }
        var draft = EntryDraft(kind: .expense)
        draft.submissionID = try QuickLedger.requestID(requestKey, fallback: invocationID)
        let entered: Double
        if let amount { entered = amount } else { entered = try await $amount.requestValue("Amount") }
        let source = try await QuickLedger.selectWallet($wallet, value: wallet, choices: choices)
        draft.amount = try QuickLedger.amountText(entered, code: source.code)
        let result = try await QuickLedger.selectCategory($category, value: category, newName: QuickLedger.nonblank(newCategory),
            nameParameter: $newCategory, model: model, kind: .expense)
        await model.prepareRates(from: source.code, to: [model.settings.base])
        draft.category = result.1 ?? ""; draft.note = note ?? ""; draft.date = .now
        try QuickLedger.commit(draft, source: source, category: result.0, in: model)
        return .result(dialog: "Entry saved")
    }
}

struct LedgerShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: QuickLedgerIntent(), phrases: ["Record an entry in \(.applicationName)"],
                    shortTitle: "Quick entry", systemImageName: "square.and.pencil")
        AppShortcut(intent: QuickExpenseIntent(), phrases: ["Record an expense in \(.applicationName)"],
                    shortTitle: "Quick expense", systemImageName: "minus.circle")
    }
}

