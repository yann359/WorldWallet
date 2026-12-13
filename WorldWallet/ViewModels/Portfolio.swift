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
    let sources: [String]

    @MainActor init(model: LedgerViewModel) {
        let now = Date.now
        var stamps = Set<String>()
        var sum: Decimal = 0
        var positive: [String: Decimal] = [:]
        var unknown: Set<String> = []
        for wallet in model.wallets {
            let balance = model.balances[wallet.id] ?? 0
            if balance == 0 { continue }
            let pair = CurrencyPair(from: wallet.code, to: model.settings.base)
            let quote = model.quote(for: pair, at: now)
            let table = quote?.table ?? RateTable(base: pair.to, rates: [:])
            guard let value = table.convert(balance, from: pair.from, to: pair.to) else {
                unknown.insert(wallet.code)
                continue
            }
            if let quote { stamps.insert(quote.stamp) }
            sum += value
            if value > 0 { positive[wallet.code, default: 0] += value }
        }
        sources = stamps.sorted()
        total = unknown.isEmpty ? sum : nil
        missing = unknown.sorted()
        assets = positive.map { Allocation(code: $0.key, amount: $0.value) }
            .sorted { $0.amount == $1.amount ? $0.code < $1.code : $0.amount > $1.amount }
    }
}
