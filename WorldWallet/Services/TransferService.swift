import Foundation
import SwiftData

@MainActor extension LedgerViewModel {
    func lookup(_ id: UUID?) throws -> Wallet {
        guard let wallet = wallets.first(where: { $0.id == id }) else { throw LedgerError.wallet }
        return wallet
    }

    func fx(_ from: String, _ to: String, at date: Date) -> Decimal? {
        if from == to { return 1 }
        guard let quotation, quotation.usableForValuation(at: date) else { return nil }
        return quotation.table.rate(from: from, to: to)
    }

    func isProtected(_ id: UUID) -> Bool {
        receipts[id]?.occurrence != nil || receipts.values.contains { $0.chargeID == id }
    }

    func removeReceipt(_ id: UUID) {
        if let receipt = receipts[id] {
            if let charge = receipt.chargeID.flatMap({ entriesByID[$0] }) { context.delete(charge) }
            context.delete(receipt)
        }
    }

    func transferDraft(_ entry: Transaction) -> EntryDraft {
        var draft = EntryDraft(entry: entry)
        if let receipt = receipts[entry.id], let q = receipt.quote {
            draft.amount = AmountFormatter.storage(q.principal)
            draft.fee = q.actualFee ? AmountFormatter.storage(q.fee) : ""
            draft.rule = q.rule
            draft.feePayer = receipt.feeWallet == entry.wallet?.id ? nil : receipt.feeWallet
            draft.feeExchangeRate = q.feeCode != entry.code ? q.feeRate.map(AmountFormatter.storage) ?? "" : ""
            draft.feeMode = q.mode
            draft.operation = FeeOperation(rawValue: receipt.operation) ?? .transfer
        }
        return draft
    }

    func preview(_ draft: EntryDraft, locale: Locale, saved: TransferReceipt? = nil) throws -> FeeQuote {
        let source = try lookup(draft.source), target = try lookup(draft.target)
        guard source.id != target.id else { throw LedgerError.destination }
        let payer = try lookup(draft.feePayer ?? source.id)
        let amount = try AmountFormatter.parse(draft.amount, scale: Currency.byCode[source.code]!.minorUnits, locale: locale)
        let actual = draft.fee.isEmpty ? nil : try AmountFormatter.parse(draft.fee, scale: Currency.byCode[payer.code]!.minorUnits, locale: locale)
        if actual == nil, let rule = draft.rule, rule.operation != draft.operation { throw LedgerError.tariff }
        let original = saved.flatMap { entriesByID[$0.transferID] }
        let prior = original?.wallet?.id == source.id && original?.destination?.id == target.id &&
            original?.date == draft.date ? saved?.quote : nil
        let reference = prior?.referenceRate ?? fx(source.code, target.code, at: draft.date)
        let feeRate: Decimal?
        if payer.code != source.code && !draft.feeExchangeRate.isEmpty {
            let entered = try AmountFormatter.parse(draft.feeExchangeRate, scale: 15, locale: locale)
            guard entered > 0 else { throw LedgerError.rate }
            feeRate = entered
        } else { feeRate = (saved?.feeWallet == payer.id ? prior?.feeRate : nil) ?? fx(source.code, payer.code, at: draft.date) }
        func quote(_ rate: Decimal) throws -> FeeQuote {
            try FeeCalculationService.quote(principal: amount, source: source.code, target: target.code, rate: rate,
                                            feeCode: payer.code, feeRate: feeRate, samePayer: payer.id == source.id,
                                            mode: draft.feeMode, actual: actual, rule: draft.rule, reference: reference)
        }
        if target.code == source.code { return try quote(1) }
        // The statement's actual arrival takes precedence over the daily reference rate.
        let received = try AmountFormatter.parse(draft.received, scale: Currency.byCode[target.code]!.minorUnits, locale: locale)
        let basis = try FeeCalculationService.quote(principal: amount, source: source.code, target: source.code, rate: 1,
            feeCode: payer.code, feeRate: feeRate, samePayer: payer.id == source.id, mode: draft.feeMode, actual: actual, rule: draft.rule)
        let result = try quote(received / basis.netPrincipal)
        guard result.received == received else { throw LedgerError.invalidAmount }
        return result
    }

    /// Stage both legs and the fee snapshot in the caller's single SwiftData save.
    func stage(_ q: FeeQuote, source: Wallet, target: Wallet, payer: Wallet, date: Date,
               operation: FeeOperation, note: String, existing: Transaction? = nil, occurrence: String? = nil) throws -> Transaction {
        let localFee = source.id == payer.id ? q.fee : 0
        _ = try Posting(kind: .transfer, source: source.id, code: source.code, amount: q.netPrincipal,
                        target: target.id, targetCode: target.code, received: q.received, fee: localFee)
        let entry = existing ?? Transaction()
        let receipt = try TransferReceipt(id: entry.id, payer: payer.id, quote: q, operation: operation)
        if let old = receipts[entry.id] {
            // Reuse the unique receipt when editing instead of deleting and upserting the same key.
            if let charge = old.chargeID.flatMap({ entriesByID[$0] }) { context.delete(charge) }
        }
        let saved = receipts[entry.id] ?? receipt
        saved.quoteData = receipt.quoteData; saved.operation = operation.rawValue
        saved.feeWallet = payer.id; saved.occurrence = occurrence; saved.chargeID = nil
        if existing == nil { context.insert(entry) }
        if receipts[entry.id] == nil { context.insert(saved) }
        entry.wallet = source; entry.destination = target; entry.category = nil
        entry.kindName = EntryKind.transfer.rawValue; entry.code = source.code; entry.destinationCode = target.code
        entry.amountText = AmountFormatter.storage(q.netPrincipal); entry.receivedText = AmountFormatter.storage(q.received)
        entry.rateText = AmountFormatter.storage(q.rate); entry.feeText = AmountFormatter.storage(localFee)
        entry.date = date; entry.note = note; entry.updatedAt = .now
        if payer.id != source.id && q.fee > 0 {
            let charge = Transaction()
            charge.wallet = payer; charge.code = payer.code; charge.kindName = EntryKind.expense.rawValue
            charge.amountText = AmountFormatter.storage(q.fee); charge.date = date; charge.note = "Fee"
            saved.chargeID = charge.id
            context.insert(charge)
        }
        return entry
    }

    func saveTransfer(_ draft: EntryDraft, existing: Transaction?, locale: Locale) throws {
        let q = try preview(draft, locale: locale, saved: existing.flatMap { receipts[$0.id] })
        do {
            _ = try stage(q, source: lookup(draft.source), target: lookup(draft.target),
                          payer: lookup(draft.feePayer ?? draft.source), date: draft.date,
                          operation: draft.operation, note: draft.note, existing: existing)
            try persist()
        } catch { context.rollback(); throw error }
        try reload()
        notice = "Entry saved"
    }

    func confirmInvestmentFee(_ entry: Transaction, fee: String, locale: Locale) throws {
        guard let receipt = receipts[entry.id], let key = receipt.occurrence,
              let item = occurrences.first(where: { $0.key == key }), let old = receipt.quote,
              let source = entry.wallet, let target = entry.destination else { throw LedgerError.linked }
        let payer = try lookup(receipt.feeWallet)
        let actual = try AmountFormatter.parse(fee, scale: Currency.byCode[payer.code]!.minorUnits, locale: locale)
        var new = try FeeCalculationService.quote(principal: old.principal, source: source.code, target: target.code,
            rate: old.rate, feeCode: payer.code, feeRate: old.feeRate, samePayer: payer.id == source.id,
            mode: old.mode, actual: actual, rule: old.rule, reference: old.referenceRate)
        new.contribution = old.contribution
        if new.fee > old.fee && old.mode == .extra && balances[payer.id, default: 0] < new.fee - old.fee {
            throw LedgerError.funds
        }
        do {
            _ = try stage(new, source: source, target: target, payer: payer, date: entry.date,
                          operation: FeeOperation(rawValue: receipt.operation) ?? .subscribe, note: entry.note,
                          existing: entry, occurrence: key)
            item.credited = AmountFormatter.storage(new.received)
            try persist()
        } catch { context.rollback(); throw error }
        try reload()
    }

    func storeRule(_ rule: FeeRule) throws {
        try rule.validate()
        let id = rule.id
        let descriptor = FetchDescriptor<StoredFeeRule>(predicate: #Predicate { $0.id == id })
        if let existing = try context.fetch(descriptor).first {
            existing.contents = try JSONEncoder().encode(rule)
        } else { context.insert(try StoredFeeRule(rule)) }
        try persist()
        feeRules.removeAll { $0.id == id }; feeRules.append(rule)
    }

    func remember(_ expression: String, result: String) throws {
        let item = CalculationRecord(expression: expression, result: result)
        context.insert(item)
        for old in calculations.dropFirst(49) { context.delete(old) }
        try persist()
        calculations = [item] + calculations.prefix(49)
    }
}
