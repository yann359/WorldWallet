import Foundation

enum CurrencyFormatter {
    static func money(_ amount: Decimal, _ code: String, _ locale: Locale) -> String {
        let digits = Currency.byCode[code]?.minorUnits ?? 2
        return AmountFormatter.rounded(amount, scale: digits).formatted(
            .currency(code: code).precision(.fractionLength(digits)).locale(locale))
    }
    static func rate(_ value: Decimal, _ locale: Locale) -> String {
        value.formatted(.number.precision(.significantDigits(1...10)).locale(locale))
    }
}
