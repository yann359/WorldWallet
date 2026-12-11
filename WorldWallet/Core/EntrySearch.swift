import Foundation

struct SearchEntry: Sendable {
    let id: UUID
    let source: UUID
    let destination: UUID?
    let code: String
    let destinationCode: String?
    let date: Date
    let kind: EntryKind
    let amount: Decimal
    let text: String
    var fee: Decimal = 0
    var facts = EntryFacts()
}

struct EntryFilter: Equatable, Sendable {
    var query = ""
    var wallet: UUID?
    var currency: String?
    var interval: DateInterval?

    func includes(_ entry: SearchEntry) -> Bool {
        if let interval, entry.date < interval.start || entry.date >= interval.end { return false }
        if let wallet, wallet != entry.source && wallet != entry.destination { return false }
        if let currency, currency != entry.code && currency != entry.destinationCode { return false }
        return query.isEmpty || entry.text.localizedStandardContains(query)
    }
}

struct SearchResult: Sendable {
    var ids: [UUID] = []
    var totals: [String: FlowTotals] = [:]

    static func build(_ entries: [SearchEntry], filter: EntryFilter) throws -> SearchResult {
        var result = SearchResult()
        for (index, entry) in entries.enumerated() {
            if index.isMultiple(of: 256) { try Task.checkCancellation() }
            if filter.includes(entry) {
                result.ids.append(entry.id)
                if entry.fee > 0, filter.wallet == nil || filter.wallet == entry.source,
                   filter.currency == nil || filter.currency == entry.code {
                    result.totals[entry.code, default: FlowTotals()].include(.expense, entry.fee)
                }
                if entry.kind != .transfer { result.totals[entry.code, default: FlowTotals()].include(entry.kind, entry.amount) }
            }
        }
        return result
    }
}
