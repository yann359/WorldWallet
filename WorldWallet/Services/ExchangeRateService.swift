import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct CurrencyPair: Hashable, Sendable {
    let from: String
    let to: String
}

struct Quotation: Sendable, Equatable {
    let provider: String
    let base: String
    let quotedDay: String
    let values: [String: Decimal]
    private let publication: Date?

    static func utcFormatter() -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = AmountFormatter.posix
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false
        return formatter
    }

    init(provider: String, base: String, quotedDay: String, values: [String: Decimal]) {
        self.provider = provider
        self.base = base
        self.quotedDay = quotedDay
        self.values = values.filter { code, value in
            Currency.byCode[code] != nil && code != base && !value.isNaN && value > 0
        }
        let formatter = Self.utcFormatter()
        publication = formatter.date(from: quotedDay).flatMap { formatter.string(from: $0) == quotedDay ? $0 : nil }
    }

    var table: RateTable { RateTable(base: base, rates: values) }
    var stamp: String { "\(provider) · \(quotedDay)" }
    var codes: Set<String> { Set(values.keys).union([base]) }

    func valid(at date: Date) -> Bool {
        guard let publication, publication <= date, Currency.byCode[base] != nil else { return false }
        return !values.isEmpty && !provider.isEmpty
    }

    func usableForValuation(at date: Date = .now) -> Bool {
        guard let publication, valid(at: date) else { return false }
        return date.timeIntervalSince(publication) < 8 * 86_400
    }

    // Keep older snapshots only when they can still answer a pair a newer one cannot.
    // Never combine rows across days, providers, or successive partial responses.
    static func ranked(_ snapshots: [Quotation], at now: Date = .now) -> [Quotation] {
        let ordered = snapshots.filter { $0.valid(at: now) }.sorted {
            if $0.quotedDay != $1.quotedDay { return $0.quotedDay > $1.quotedDay }
            if $0.provider == $1.provider { return false }
            if $0.provider == FrankfurterProvider.name { return true }
            if $1.provider == FrankfurterProvider.name { return false }
            return $0.provider < $1.provider
        }
        var kept: [Quotation] = []
        var coverage: [Set<String>] = []
        for snapshot in ordered {
            let codes = snapshot.codes
            if coverage.contains(where: { codes.isSubset(of: $0) }) { continue }
            coverage.append(codes)
            kept.append(snapshot)
        }
        return kept
    }
}

protocol ExchangeRateProvider: Sendable {
    func latest() async throws -> [Quotation]
}

private enum PublicRates {
    // Only a fixed base and public UTC dates. No selected currencies or ledger data.
    static func get(_ address: String) async throws -> Data {
        guard let url = URL(string: address) else { throw LedgerError.rate }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200, data.count <= 1_000_000 else { throw LedgerError.rate }
        return data
    }
}

struct FrankfurterProvider: ExchangeRateProvider {
    static let name = "Frankfurter"
    private struct Row: Decodable {
        let base: String
        let date: String
        let quote: String
        let rate: Decimal
    }

    static func decode(_ data: Data, at now: Date) throws -> [Quotation] {
        let rows = try JSONDecoder().decode([Row].self, from: data)
        var days: [String: [String: Decimal]] = [:]
        for row in rows where Currency.byCode[row.quote] != nil {
            guard row.base == "USD", row.quote != "USD" || row.rate == 1,
                  days[row.date]?[row.quote] == nil else { throw LedgerError.rate }
            days[row.date, default: [:]][row.quote] = row.rate
        }
        let snapshots = days.map { day, values in
            var rates = values
            // SIX amendment 170: since 2021-10-01 both codes denote the redenominated
            // bolívar. Keep the ledger code. Only a published same-day VES quote can supply it.
            if day >= "2021-10-01", rates["VED"] == nil { rates["VED"] = rates["VES"] }
            return Quotation(provider: name, base: "USD", quotedDay: day, values: rates)
        }
        return Quotation.ranked(snapshots, at: now).filter { $0.usableForValuation(at: now) }
    }

    func latest() async throws -> [Quotation] {
        // A short window also finds the last common business day over a holiday.
        let now = Date.now, format = Quotation.utcFormatter()
        let start = format.string(from: now.addingTimeInterval(-7 * 86_400))
        let end = format.string(from: now)
        let data = try await PublicRates.get("https://api.frankfurter.dev/v2/rates?base=USD&from=\(start)&to=\(end)")
        return try Self.decode(data, at: now)
    }
}

struct ExchangeAPIProvider: ExchangeRateProvider {
    static let name = "Exchange API (fawazahmed0)"
    private struct Response: Decodable {
        let date: String
        let usd: [String: Decimal]
    }

    static func decode(_ data: Data, at now: Date) throws -> [Quotation] {
        let result = try JSONDecoder().decode(Response.self, from: data)
        guard result.usd["usd"] == 1 else { throw LedgerError.rate }
        var values: [String: Decimal] = [:]
        // The fallback still quotes old Syrian pounds and differs materially on KPW.
        // Never rescale by guessing or let those two rows replace primary quotes.
        for currency in Currency.all where currency.code != "SYP" && currency.code != "KPW" {
            values[currency.code] = result.usd[currency.code.lowercased()]
        }
        let quote = Quotation(provider: name, base: "USD", quotedDay: result.date, values: values)
        guard quote.usableForValuation(at: now) else { throw LedgerError.rate }
        return [quote]
    }

    func latest() async throws -> [Quotation] {
        for host in ["https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@latest",
                     "https://latest.currency-api.pages.dev"] {
            try Task.checkCancellation()
            if let data = try? await PublicRates.get(host + "/v1/currencies/usd.min.json"),
               let quotes = try? Self.decode(data, at: .now) { return quotes }
        }
        throw LedgerError.rate
    }
}

actor ExchangeRateService {
    private let provider: any ExchangeRateProvider
    private let fallback: (any ExchangeRateProvider)?

    init(provider: any ExchangeRateProvider, fallback: (any ExchangeRateProvider)? = nil) {
        self.provider = provider
        self.fallback = fallback
    }

    init() {
        provider = FrankfurterProvider()
        fallback = ExchangeAPIProvider()
    }

    func refresh() async throws -> [Quotation] {
        var fresh = (try? await provider.latest()) ?? []
        try Task.checkCancellation()
        if let fallback, fresh.first?.codes.count != Currency.all.count {
            fresh += (try? await fallback.latest()) ?? []
        }
        try Task.checkCancellation()
        let valid = Quotation.ranked(fresh)
        guard !valid.isEmpty else { throw LedgerError.rate }
        return valid
    }
}
