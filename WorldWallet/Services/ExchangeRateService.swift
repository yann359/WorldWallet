import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct Quotation: Sendable {
    let provider: String
    let base: String
    let quotedDay: String
    let values: [String: Decimal]

    var table: RateTable { RateTable(base: base, rates: values) }

    func usableForValuation(at date: Date = .now) -> Bool {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = AmountFormatter.posix
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        guard let publication = formatter.date(from: quotedDay) else { return false }
        let age = date.timeIntervalSince(publication)
        return age >= 0 && age < 8 * 86_400
    }
}

protocol ExchangeRateProvider: Sendable {
    func latest() async throws -> Quotation
}

/// Fixed public request. No user-selected codes, amounts, ledger data or identifiers are sent.
struct FrankfurterProvider: ExchangeRateProvider {
    private struct Response: Decodable {
        let base: String
        let date: String
        let rates: [String: Decimal]
    }

    func latest() async throws -> Quotation {
        guard let url = URL(string: "https://api.frankfurter.dev/v1/latest") else { throw LedgerError.rate }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw LedgerError.rate }
        let result = try JSONDecoder().decode(Response.self, from: data)
        guard result.base == "EUR",
              result.date.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil,
              !result.rates.isEmpty, result.rates.values.allSatisfy({ !$0.isNaN && $0 > 0 }) else { throw LedgerError.rate }
        return Quotation(provider: "Frankfurter", base: result.base, quotedDay: result.date, values: result.rates)
    }
}

actor ExchangeRateService {
    private let provider: any ExchangeRateProvider
    init(provider: any ExchangeRateProvider = FrankfurterProvider()) { self.provider = provider }
    func refresh() async throws -> Quotation { try await provider.latest() }
}
