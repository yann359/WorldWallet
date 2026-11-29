import Foundation
import SwiftData

enum EligibilityOverride: String, CaseIterable {
    case automatic = "Automatic", ordinary = "Ordinary wallet", investment = "Investment", crypto = "Crypto platform"
}

@Model final class WalletClassification {
    @Attribute(.unique) var walletID: UUID
    var choice: String
    init(_ walletID: UUID, _ value: EligibilityOverride) { self.walletID = walletID; choice = value.rawValue }
}

struct PlanTerms: Codable, Equatable {
    var source: UUID?
    var currency = "CNY"
    var amount = ""
    var fundingRate = ""
    var transferRate = ""
    var payerRate = ""
    var fee = ""
    var feeWallet: UUID?
    var ruleID: UUID?
    var feeMode = FeeMode.extra
    var schedule = InvestmentSchedule()
}

@Model final class InvestmentPlan {
    @Attribute(.unique) var walletID: UUID
    var terms: Data
    var enabled: Bool
    var cursor: Date
    init(walletID: UUID, terms: Data, cursor: Date, enabled: Bool) {
        self.walletID = walletID; self.terms = terms; self.cursor = cursor; self.enabled = enabled
    }
}

@Model final class InvestmentOccurrence {
    @Attribute(.unique) var key: String
    var walletID: UUID
    var due: Date
    var terms: Data
    var ruleSnapshot: Data?
    var problem: String?
    var transferID: UUID?
    var credited: String?
    var currency: String?
    init(walletID: UUID, due: Date, terms: Data) {
        self.key = "\(walletID.uuidString)/\(Int(due.timeIntervalSince1970))"
        self.walletID = walletID; self.due = due; self.terms = terms
    }
}

@Model final class StoredFeeRule {
    @Attribute(.unique) var id: UUID
    var contents: Data
    init(_ rule: FeeRule) throws { id = rule.id; contents = try JSONEncoder().encode(rule) }
}

@Model final class TransferReceipt {
    @Attribute(.unique) var transferID: UUID
    var chargeID: UUID?
    var feeWallet: UUID
    var quoteData: Data
    var operation: String
    var occurrence: String?
    init(id: UUID, payer: UUID, quote: FeeQuote, operation: FeeOperation) throws {
        self.transferID = id; self.feeWallet = payer; self.quoteData = try JSONEncoder().encode(quote)
        self.operation = operation.rawValue
    }
    var quote: FeeQuote? { try? JSONDecoder().decode(FeeQuote.self, from: quoteData) }
}

@Model final class CalculationRecord {
    @Attribute(.unique) var id: UUID
    var expression: String
    var result: String
    var date: Date
    init(expression: String, result: String) {
        id = UUID(); self.expression = expression; self.result = result; date = .now
    }
}
