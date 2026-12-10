import Foundation

enum FeeOperation: String, CaseIterable, Codable, Sendable {
    case transfer = "Transfer", exchange = "Currency exchange", subscribe = "Fund subscription"
    case redeem = "Fund redemption", crypto = "Crypto trade", deposit = "Deposit", withdraw = "Withdrawal", other = "Other operation"
}

enum FeeMode: String, CaseIterable, Codable {
    case extra = "Added to principal", included = "Deducted from principal"
}

struct FeeTier: Codable, Equatable {
    var threshold: Decimal
    var percent: Decimal
}

/// A user-supplied tariff. Thresholds apply to the whole amount, in the fee currency.
struct FeeRule: Identifiable, Codable, Equatable {
    var id = UUID()
    var defaultWalletID: UUID?
    var platform = ""
    var operation = FeeOperation.transfer
    var currency = "CNY"
    var fixed: Decimal = 0
    var percent: Decimal = 0
    var tiers: [FeeTier] = []
    var minimum: Decimal?
    var maximum: Decimal?
    var source = ""
    var conditions = ""
    var updated = Date.now
    var rounding = FeeRounding.nearest

    func validate() throws {
        guard Currency.byCode[currency] != nil, fixed >= 0, percent >= 0,
              !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !platform.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !conditions.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              minimum.map({ $0 >= 0 }) ?? true, maximum.map({ $0 >= (minimum ?? 0) }) ?? true,
              tiers.allSatisfy({ $0.percent >= 0 && $0.threshold >= 0 }),
              zip(tiers, tiers.dropFirst()).allSatisfy({ $0.0.threshold < $0.1.threshold })
        else { throw LedgerError.tariff }
    }
}

enum FeeRounding: String, CaseIterable, Codable {
    case nearest = "Nearest (half up)", bank = "Half to even", up = "Round up", down = "Round down"
    var mode: Decimal.RoundingMode {
        switch self { case .nearest: return .plain; case .bank: return .bankers; case .up: return .up; case .down: return .down }
    }
}

struct ContributionSnapshot: Codable, Equatable {
    let amount: Decimal
    let currency: String
    let fundingRate: Decimal
}

struct FeeQuote: Codable, Equatable {
    var contribution: ContributionSnapshot?
    let principal: Decimal
    let netPrincipal: Decimal
    let received: Decimal
    let fee: Decimal
    let sourceDebit: Decimal
    let rate: Decimal
    let feeRate: Decimal?
    let referenceRate: Decimal?
    let feeCode: String
    let mode: FeeMode
    var scheduledEstimate = false
    let actualFee: Bool
    let rule: FeeRule?
    var rateDifference: Decimal? { referenceRate.map { $0 - rate } }
}

enum FeeCalculationService {
    static func quote(principal: Decimal, source: String, target: String, rate: Decimal,
                      feeCode: String, feeRate: Decimal?, samePayer: Bool, mode: FeeMode,
                      actual: Decimal?, rule: FeeRule?, reference: Decimal? = nil) throws -> FeeQuote {
        guard principal > 0, Currency.accepts(principal, code: source), let targetUnit = Currency.byCode[target],
              let feeUnit = Currency.byCode[feeCode] else { throw LedgerError.invalidAmount }
        guard rate > 0, source != target || rate == 1 else { throw LedgerError.rate }
        guard mode != .included || samePayer, !samePayer || source == feeCode else { throw LedgerError.payer }
        let conversion = source == feeCode ? Decimal(1) : feeRate
        let fee: Decimal
        if let actual {
            guard actual >= 0, Currency.accepts(actual, code: feeCode) else { throw LedgerError.invalidAmount }
            fee = actual
        } else if let rule {
            try rule.validate()
            guard feeCode == rule.currency else { throw LedgerError.payer }
            var basis: Decimal = 0
            if rule.percent != 0 || !rule.tiers.isEmpty {
                guard let conversion, conversion > 0 else { throw LedgerError.rate }
                basis = principal * conversion
                guard !basis.isNaN else { throw LedgerError.invalidAmount }
            }
            let percent = rule.tiers.last(where: { $0.threshold <= basis })?.percent ?? rule.percent
            var calculated = max(rule.minimum ?? 0, rule.fixed + basis * percent / 100)
            if let cap = rule.maximum { calculated = min(cap, calculated) }
            var rounded = Decimal()
            NSDecimalRound(&rounded, &calculated, feeUnit.minorUnits, rule.rounding.mode)
            fee = rounded
        } else { throw LedgerError.unknownFee }
        let net = mode == .included ? principal - fee : principal
        let received = AmountFormatter.rounded(net * rate, scale: targetUnit.minorUnits)
        let debit = net + (samePayer ? fee : 0)
        guard net > 0, received > 0, Currency.accepts(fee, code: feeCode),
              Currency.accepts(debit, code: source), Currency.accepts(received, code: target)
        else { throw LedgerError.invalidAmount }
        return FeeQuote(principal: principal, netPrincipal: net, received: received, fee: fee,
                        sourceDebit: debit, rate: rate, feeRate: conversion, referenceRate: reference,
                        feeCode: feeCode, mode: mode, actualFee: actual != nil, rule: rule)
    }
}
