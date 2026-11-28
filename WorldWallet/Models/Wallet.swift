import Foundation
import SwiftData

enum AccountType: String, CaseIterable, Identifiable {
    case cash = "Cash", bank = "Bank card", electronic = "E-wallet", payment = "Payment platform"
    case investment = "Investment", crypto = "Crypto platform", other = "Custom account"
    var id: Self { self }
}

@Model final class Wallet {
    @Attribute(.unique) var id: UUID
    var name: String
    var code: String
    var openingText: String
    var icon: String
    var tint: String
    var typeName: String
    var note: String
    var rank: Int
    var createdAt: Date
    var updatedAt: Date
    @Relationship(deleteRule: .nullify, inverse: \Transaction.wallet) var outgoing: [Transaction] = []
    @Relationship(deleteRule: .nullify, inverse: \Transaction.destination) var incoming: [Transaction] = []

    init(name: String, code: String, rank: Int) {
        id = UUID()
        self.name = name
        self.code = code
        self.rank = rank
        openingText = "0"
        icon = "wallet.bifold"
        tint = "jade"
        typeName = AccountType.cash.rawValue
        note = ""
        createdAt = .now
        updatedAt = .now
    }
}
