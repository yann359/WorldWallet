import Foundation

struct Allocation: Identifiable {
    let code: String
    let amount: Decimal
    var id: String { code }
}

struct Portfolio {
    let total: Decimal?
    let missing: [String]
    let assets: [Allocation]

    @MainActor init(model: LedgerViewModel) {
        let table = model.quotation.flatMap { $0.usableForValuation() ? $0.table : nil } ?? RateTable(base: "EUR", rates: [:])
        var sum: Decimal = 0
        var positive: [String: Decimal] = [:]
        var unknown: Set<String> = []
        for wallet in model.wallets {
            let balance = model.balances[wallet.id] ?? 0
            if balance == 0 { continue }
            guard let value = table.convert(balance, from: wallet.code, to: model.settings.base) else {
                unknown.insert(wallet.code)
                continue
            }
            sum += value
            if value > 0 { positive[wallet.code, default: 0] += value }
        }
        total = unknown.isEmpty ? sum : nil
        missing = unknown.sorted()
        assets = positive.map { Allocation(code: $0.key, amount: $0.value) }
            .sorted { $0.amount == $1.amount ? $0.code < $1.code : $0.amount > $1.amount }
    }
}
