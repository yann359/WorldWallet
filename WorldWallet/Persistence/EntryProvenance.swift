import Foundation
import SwiftData

/// Additive metadata only. Transactions, activity and balances remain in their original models.
@Model final class EntryProvenance {
    @Attribute(.unique) var entryID: UUID
    var origin: String
    var paidIn: String
    var booked: Date
    var base: String?
    var multiplier: String?
    var quoteDay: String?

    init(_ entry: Transaction, origin: RecordOrigin) {
        entryID = entry.id
        self.origin = origin.rawValue
        paidIn = entry.code
        booked = entry.date
    }
}

@MainActor extension LedgerViewModel {
    var dashboardLedger: DashboardLedger {
        DashboardLedger(entries: searchRows, names: Dictionary(uniqueKeysWithValues: wallets.map { ($0.id, $0.name) }),
                        base: settings.base)
    }

    // Stage in the caller's save. Editing notes must not change the original source or reprice a historical posting.
    @discardableResult
    func stageProvenance(_ entry: Transaction, new: Bool, shortcut: Bool, recurring: Bool = false) -> EntryProvenance {
        let origin: RecordOrigin = recurring ? .recurring : (!new ? .legacy : (shortcut ? .shortcut : .manual))
        let item: EntryProvenance
        if let previous = provenance[entry.id] {
            if previous.paidIn == entry.code, previous.booked == entry.date { return previous }
            item = previous
            item.paidIn = entry.code; item.booked = entry.date
            item.base = nil; item.multiplier = nil; item.quoteDay = nil
        } else {
            item = EntryProvenance(entry, origin: origin)
            context.insert(item)
        }
        if entry.code != settings.base, let rate = fx(entry.code, settings.base, at: entry.date) {
            item.base = settings.base
            item.multiplier = AmountFormatter.storage(rate)
            item.quoteDay = quote(for: CurrencyPair(from: entry.code, to: settings.base), at: entry.date)?.quotedDay
        }
        return item
    }

    func facts(for entry: Transaction, posting: Posting) -> EntryFacts {
        let item = provenance[entry.id], receipt = receipts[entry.id], quote = receipt?.quote
        var facts = EntryFacts()
        facts.origin = receipt?.occurrence != nil ? .recurring : (item.flatMap { RecordOrigin(rawValue: $0.origin) } ?? .legacy)
        facts.categoryID = entry.category?.id; facts.category = entry.category?.name
        facts.note = entry.note
        facts.received = posting.received
        facts.rate = entry.rateText.flatMap { Decimal(string: $0, locale: AmountFormatter.posix) } ?? posting.effectiveRate
        facts.savedBase = item?.base
        facts.savedRate = item?.multiplier.flatMap { Decimal(string: $0, locale: AmountFormatter.posix) }
        facts.quotedDay = item?.quoteDay
        facts.chargeID = receipt?.chargeID
        facts.charged = quote?.fee ?? posting.fee
        facts.feeCode = quote?.feeCode
        facts.feeRate = quote?.feeRate
        facts.operation = receipt?.operation
        return facts
    }
}
