import Foundation
import SwiftData

@MainActor enum RecurringInvestmentService {
    static func defaults(_ wallet: Wallet, model: LedgerViewModel) -> PlanTerms {
        var terms = PlanTerms()
        let investment = model.classification(wallet)
        if ["nasdaq","s&p","纳斯达克","标普"].contains(where: wallet.name.lowercased().contains) { terms.schedule.market = .newYork }
        let hints = investment == .crypto ? ["binance","币安"] : ["alipay","支付宝"]
        let matches = model.wallets.filter { $0.id != wallet.id && hints.contains(where: $0.name.lowercased().contains) }
        if matches.count == 1 { terms.source = matches[0].id }
        terms.currency = matches.count == 1 ? matches[0].code : wallet.code
        let operation: FeeOperation = investment == .crypto ? .crypto : .subscribe
        terms.ruleID = model.defaultRule(wallet: terms.source, operation: operation, payer: terms.source)?.id
        return terms
    }

    static func save(_ terms: PlanTerms, enabled: Bool, wallet: Wallet, model: LedgerViewModel, now: Date = .now) throws {
        let bytes = try JSONEncoder().encode(terms)
        let existing = model.plans.first { $0.walletID == wallet.id }
        if enabled {
            guard let scale = Currency.byCode[terms.currency]?.minorUnits,
                  try AmountFormatter.parse(terms.amount, scale: scale, locale: AmountFormatter.posix) > 0,
                  terms.source != wallet.id else { throw LedgerError.invalidAmount }
        }
        if let existing {
            let old = try JSONDecoder().decode(PlanTerms.self, from: existing.terms)
            if existing.enabled && existing.cursor <= now && (old != terms || !enabled) {
                // Known dates must be materialized with the old terms first. An unknown market year can be paused explicitly.
                if (try? old.schedule.isBookable(existing.cursor)) != nil { throw LedgerError.backlog }
            }
            if enabled && !existing.enabled || old.schedule != terms.schedule {
                existing.cursor = terms.schedule.first(onOrAfter: max(now, terms.schedule.calendar.startOfDay(for: terms.schedule.start)))
            }
            existing.terms = bytes; existing.enabled = enabled
        } else {
            // An explicit past start date requests catch-up from that calendar day.
            let cursor = terms.schedule.first(onOrAfter: terms.schedule.calendar.startOfDay(for: terms.schedule.start))
            model.context.insert(InvestmentPlan(walletID: wallet.id, terms: bytes, cursor: cursor, enabled: enabled))
        }
        try model.persist(); try model.reload()
    }

    static func preview(_ terms: PlanTerms, target: Wallet, rule: FeeRule?, date: Date, model: LedgerViewModel) throws -> FeeQuote {
        let source = try model.lookup(terms.source), payer = try model.lookup(terms.feeWallet ?? terms.source)
        guard source.id != target.id else { throw LedgerError.destination }
        guard let unit = Currency.byCode[terms.currency] else { throw LedgerError.invalidAmount }
        let amount = try AmountFormatter.parse(terms.amount, scale: unit.minorUnits, locale: AmountFormatter.posix)
        func rate(_ entered: String, _ from: String, _ to: String) throws -> Decimal? {
            if from == to { return 1 }
            if entered.isEmpty { return model.fx(from, to, at: date) }
            let value = try AmountFormatter.parse(entered, scale: 15, locale: AmountFormatter.posix)
            guard value > 0 else { throw LedgerError.rate }
            return value
        }
        guard let first = try rate(terms.fundingRate, terms.currency, source.code),
              let second = try rate(terms.transferRate, source.code, target.code) else { throw LedgerError.rate }
        let fee = terms.fee.isEmpty ? nil : try AmountFormatter.parse(terms.fee, scale: Currency.byCode[payer.code]!.minorUnits, locale: AmountFormatter.posix)
        var quote = try FeeCalculationService.quote(principal: AmountFormatter.rounded(amount * first, scale: Currency.byCode[source.code]!.minorUnits),
            source: source.code, target: target.code, rate: second, feeCode: payer.code, feeRate: rate(terms.payerRate, source.code, payer.code),
            samePayer: payer.id == source.id, mode: terms.feeMode, actual: fee, rule: rule, reference: model.fx(source.code, target.code, at: date))
        quote.contribution = ContributionSnapshot(amount: amount, currency: terms.currency, fundingRate: first)
        quote.scheduledEstimate = true
        return quote
    }

    // Save the cursor, occurrence and ledger entries atomically. Work is bounded between cancellation points.
    static func process(_ model: LedgerViewModel, now: Date = .now) async throws {
        let generation = model.resetID
        var unavailable = Set<UUID>()
        while model.resetID == generation && !model.writesPaused {
            try Task.checkCancellation()
            let next = model.plans.filter { $0.enabled && $0.cursor <= now && !unavailable.contains($0.walletID) }.min {
                $0.cursor == $1.cursor ? $0.walletID.uuidString < $1.walletID.uuidString : $0.cursor < $1.cursor
            }
            guard let plan = next else { return }
            let terms = try JSONDecoder().decode(PlanTerms.self, from: plan.terms)
            let due = plan.cursor
            var added: InvestmentOccurrence?
            do {
                if try terms.schedule.isBookable(due) {
                    let day = terms.schedule.calendar.dateComponents([.year, .month, .day], from: due)
                    let key = "\(plan.walletID.uuidString)/\(day.year!)-\(day.month!)-\(day.day!)"
                    let request = FetchDescriptor<InvestmentOccurrence>(predicate: #Predicate { $0.key == key })
                    if try model.context.fetch(request).isEmpty {
                        let item = InvestmentOccurrence(key: key, walletID: plan.walletID, due: due, terms: plan.terms)
                        item.ruleSnapshot = try model.feeRules.first { $0.id == terms.ruleID }.map { try JSONEncoder().encode($0) }
                        model.context.insert(item)
                        try attempt(item, terms: terms, model: model)
                        added = item
                    }
                }
                plan.cursor = terms.schedule.following(due)
                try model.persist()
                if let added { try model.publishOccurrence(added, new: true) }
            } catch LedgerError.calendar { unavailable.insert(plan.walletID) }
            catch { model.context.rollback(); try model.reload(); throw error }
            await Task.yield()
        }
    }

    static func retry(_ item: InvestmentOccurrence, model: LedgerViewModel, replacement: PlanTerms? = nil) throws {
        guard !model.writesPaused, item.transferID == nil else { return }
        let terms = try replacement ?? JSONDecoder().decode(PlanTerms.self, from: item.terms)
        do {
            if let replacement {
                item.terms = try JSONEncoder().encode(replacement)
                item.ruleSnapshot = try model.feeRules.first { $0.id == terms.ruleID }.map { try JSONEncoder().encode($0) }
            }
            try attempt(item, terms: terms, model: model)
            try model.persist()
        } catch { model.context.rollback(); throw error }
        try model.publishOccurrence(item, new: false)
    }

    private static func attempt(_ item: InvestmentOccurrence, terms: PlanTerms, model: LedgerViewModel) throws {
        guard !model.writesPaused, item.transferID == nil else { return }
        do {
            let target = try model.lookup(item.walletID), source = try model.lookup(terms.source)
            let payer = try model.lookup(terms.feeWallet ?? terms.source)
            let rule = try item.ruleSnapshot.map { try JSONDecoder().decode(FeeRule.self, from: $0) }
            let q = try preview(terms, target: target, rule: rule, date: item.due, model: model)
            guard model.balances[source.id, default: 0] >= q.sourceDebit,
                  payer.id == source.id || model.balances[payer.id, default: 0] >= q.fee else { throw LedgerError.funds }
            let entry = try model.stage(q, source: source, target: target, payer: payer, date: item.due,
                                        operation: rule?.operation ?? .subscribe, note: "Recurring investment", occurrence: item.key)
            item.transferID = entry.id; item.credited = AmountFormatter.storage(q.received); item.currency = target.code
            item.problem = nil
        } catch let issue as LedgerError { item.problem = issue.rawValue }
    }
}
