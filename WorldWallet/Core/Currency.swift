import Foundation

/// The ISO alphabetic code is stable across language or region changes.
struct Currency: Identifiable, Hashable {
    let code: String
    let minorUnits: Int
    let englishName: String
    var id: String { code }

    func name(in locale: Locale) -> String {
        locale.localizedString(forCurrencyCode: code) ?? englishName
    }

    func symbol(in locale: Locale) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .currency
        formatter.currencyCode = code
        return formatter.currencySymbol ?? code
    }

    static let byCode = Dictionary(uniqueKeysWithValues: all.map { ($0.code, $0) })

    static func accepts(_ value: Decimal, code: String) -> Bool {
        guard let currency = byCode[code], !value.isNaN, abs(value) < Decimal(1_000_000_000_000_000) else { return false }
        return AmountFormatter.rounded(value, scale: currency.minorUnits) == value
    }
}
