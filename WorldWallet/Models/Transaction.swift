import Foundation
import SwiftData

@Model final class TransactionCategory {
    @Attribute(.unique) var id: UUID
    var name: String
    var kindName: String
    var createdAt: Date
    @Relationship(deleteRule: .nullify, inverse: \Transaction.category) var entries: [Transaction] = []

    init(name: String, kind: EntryKind) {
        id = UUID()
        self.name = name
        kindName = kind.rawValue
        createdAt = .now
    }
}

@Model final class Transaction {
    @Attribute(.unique) var id: UUID
    var wallet: Wallet?
    var destination: Wallet?
    var category: TransactionCategory?
    var kindName: String
    var code: String
    var amountText: String
    var destinationCode: String?
    var receivedText: String
    var feeText: String
    var rateText: String?
    var date: Date
    var note: String
    var createdAt: Date
    var updatedAt: Date

    init() {
        id = UUID()
        kindName = EntryKind.expense.rawValue
        code = "CNY"
        amountText = "0"
        receivedText = "0"
        feeText = "0"
        date = .now
        note = ""
        createdAt = .now
        updatedAt = .now
    }

    func posting() throws -> Posting {
        guard let wallet, wallet.code == code, destination?.code == destinationCode,
              let kind = EntryKind(rawValue: kindName),
              let amount = Decimal(string: amountText, locale: AmountFormatter.posix),
              let received = Decimal(string: receivedText, locale: AmountFormatter.posix),
              let fee = Decimal(string: feeText, locale: AmountFormatter.posix) else { throw LedgerError.invalidAmount }
        return try Posting(kind: kind, source: wallet.id, code: code, amount: amount,
                           target: destination?.id, targetCode: destinationCode, received: received, fee: fee)
    }
}
