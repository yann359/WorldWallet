import Foundation
import SwiftData

@Model final class AppSettings {
    @Attribute(.unique) var id: String
    var base: String
    var language: String
    var appearance: String
    var hidden: Bool
    var haptics: Bool
    var favorites: [String]
    var recent: [String]
    var updatedAt: Date

    init() {
        id = "local"
        base = "CNY"
        language = "System"
        appearance = "System"
        hidden = false
        haptics = true
        favorites = []
        recent = []
        updatedAt = .now
    }
}

@Model final class ExchangeRate {
    @Attribute(.unique) var id: UUID
    var code: String
    var value: String
    var snapshot: ExchangeRateSnapshot?
    init(code: String, rate: Decimal) {
        id = UUID()
        self.code = code
        value = AmountFormatter.storage(rate)
    }
}

@Model final class ExchangeRateSnapshot {
    @Attribute(.unique) var id: UUID
    var provider: String
    var base: String
    var quotedDay: String
    var fetchedAt: Date
    @Relationship(deleteRule: .cascade, inverse: \ExchangeRate.snapshot) var quotes: [ExchangeRate] = []

    init(provider: String, base: String, day: String) {
        id = UUID()
        self.provider = provider
        self.base = base
        quotedDay = day
        fetchedAt = .now
    }
}
