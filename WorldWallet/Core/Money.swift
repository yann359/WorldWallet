import Foundation

enum AmountFormatter {
    static let posix = Locale(identifier: "en_US_POSIX")

    static func storage(_ value: Decimal) -> String {
        NSDecimalNumber(decimal: value).stringValue
    }

    /// Reject partial parses, grouping separators, exponents and excess precision.
    static func parse(_ text: String, scale: Int, signed: Bool = false, locale: Locale = .current) throws -> Decimal {
        let raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: locale.decimalSeparator ?? ".", with: ".")
        let pattern = (signed ? "^-?" : "^") + "[0-9]{1,15}" + (scale > 0 ? "(\\.[0-9]{1,\(scale)})?" : "") + "$"
        guard raw.range(of: pattern, options: .regularExpression) != nil,
              let number = Decimal(string: raw, locale: posix), !number.isNaN else { throw LedgerError.invalidAmount }
        return number
    }

    static func rounded(_ value: Decimal, scale: Int) -> Decimal {
        var input = value
        var output = Decimal()
        NSDecimalRound(&output, &input, scale, .bankers)
        return output
    }
}

enum LedgerError: String, Error {
    case unknownFee = "Enter the actual fee (including zero) or select an applicable rule."
    case tariff = "Check the tariff, its source and its conditions."
    case payer = "Choose a compatible fee wallet. Included fees use the source wallet."
    case funds = "Insufficient balance."
    case calendar = "Trading calendar unavailable for this year."
    case linked = "This entry belongs to a linked posting."
    case pauseFirst = "Pause the active plan before changing eligibility."
    case backlog = "Process the outstanding schedule before changing it."
    case invalidAmount = "Enter a valid amount with the currency’s allowed precision."
    case positive = "Enter an amount greater than zero."
    case wallet = "Choose an available wallet."
    case destination = "Choose two different wallets."
    case differentAmounts = "For a same-currency transfer, both amounts must match."
    case history = "Remove this wallet’s entries before deleting it or changing its currency."
    case name = "Enter a name."
    case category = "Choose a category for this entry."
    case duplicate = "This category already exists."
    case save = "Couldn’t save changes. Your previous data was kept."
    case rate = "Rates are unavailable. Try refreshing later."
}

enum EntryKind: String, CaseIterable, Identifiable {
    case income = "Income", expense = "Expense", transfer = "Transfer"
    var id: Self { self }
}

struct Posting: Equatable {
    let kind: EntryKind
    let source: UUID
    let sourceCode: String
    let amount: Decimal
    let target: UUID?
    let targetCode: String?
    let received: Decimal
    let fee: Decimal

    init(kind: EntryKind, source: UUID, code: String, amount: Decimal,
         target: UUID? = nil, targetCode: String? = nil, received: Decimal = 0, fee: Decimal = 0) throws {
        guard amount > 0 else { throw LedgerError.positive }
        guard Currency.accepts(amount, code: code) else { throw LedgerError.invalidAmount }
        if kind == .transfer {
            guard let target, target != source, let targetCode else { throw LedgerError.destination }
            guard received > 0, fee >= 0, Currency.accepts(received, code: targetCode),
                  Currency.accepts(fee, code: code) else { throw LedgerError.invalidAmount }
            guard code != targetCode || amount == received else { throw LedgerError.differentAmounts }
        } else if target != nil || targetCode != nil || received != 0 || fee != 0 {
            throw LedgerError.invalidAmount
        }
        self.kind = kind
        self.source = source
        self.sourceCode = code
        self.amount = amount
        self.target = target
        self.targetCode = targetCode
        self.received = received
        self.fee = fee
    }

    var effectiveRate: Decimal? { kind == .transfer ? received / amount : nil }

    func apply(to balances: inout [UUID: Decimal], reversing: Bool = false) {
        let debit = kind == .income ? amount : -(amount + fee)
        balances[source, default: 0] += reversing ? -debit : debit
        if let target { balances[target, default: 0] += reversing ? -received : received }
    }
}

struct FlowTotals: Equatable, Sendable {
    var income: Decimal = 0
    var expense: Decimal = 0

    mutating func add(_ other: FlowTotals) {
        income += other.income
        expense += other.expense
    }

    mutating func include(_ kind: EntryKind, _ amount: Decimal) {
        switch kind {
        case .income: income += amount
        case .expense: expense += amount
        case .transfer: break
        }
    }
}

struct RateTable {
    let base: String
    let rates: [String: Decimal]

    private func legs(from: String, to: String) -> (Decimal, Decimal)? {
        guard Currency.byCode[from] != nil, Currency.byCode[to] != nil else { return nil }
        if from == to { return (1, 1) }
        let a = from == base ? Decimal(1) : rates[from]
        let b = to == base ? Decimal(1) : rates[to]
        guard let a, let b, !a.isNaN, !b.isNaN, a > 0, b > 0 else { return nil }
        return (a, b)
    }

    func rate(from: String, to: String) -> Decimal? {
        guard let (a, b) = legs(from: from, to: to) else { return nil }
        let result = b / a
        return !result.isNaN && result > 0 ? result : nil
    }

    func convert(_ amount: Decimal, from: String, to: String) -> Decimal? {
        guard !amount.isNaN, let (a, b) = legs(from: from, to: to) else { return nil }
        // Divide last so a recurring intermediate rate cannot move a rounding boundary.
        let result = amount * b / a
        return result.isNaN ? nil : result
    }
}
