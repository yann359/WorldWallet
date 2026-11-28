import XCTest
#if SWIFT_PACKAGE
@testable import WalletCore
#else
@testable import WorldWallet
#endif

final class LedgerCoreTests: XCTestCase {
    let source = UUID()
    let target = UUID()
    let locale = Locale(identifier: "en_US")

    func testDecimalAndLocalizedInput() throws {
        let a = try AmountFormatter.parse("0.10", scale: 2)
        let b = try AmountFormatter.parse("0,20", scale: 2, locale: Locale(identifier: "fr_FR"))
        XCTAssertEqual(a + b, Decimal(string: "0.30"))
        XCTAssertThrowsError(try AmountFormatter.parse("1.5", scale: 0))
        XCTAssertThrowsError(try AmountFormatter.parse("9.008", scale: 2))
        XCTAssertThrowsError(try AmountFormatter.parse("1e4", scale: 2))
        XCTAssertThrowsError(try AmountFormatter.parse("12abc", scale: 2))
        XCTAssertThrowsError(try AmountFormatter.parse("-1", scale: 2))
        XCTAssertEqual(try AmountFormatter.parse("-1", scale: 2, signed: true), -1)
    }

    func testISOAndMinorUnits() {
        XCTAssertGreaterThan(Currency.all.count, 150)
        XCTAssertEqual(Currency.byCode.count, Currency.all.count)
        XCTAssertEqual(Currency.byCode["JPY"]?.minorUnits, 0)
        XCTAssertEqual(Currency.byCode["KWD"]?.minorUnits, 3)
        XCTAssertTrue(Currency.accepts(Decimal(string: "0.001")!, code: "KWD"))
        XCTAssertFalse(Currency.accepts(Decimal(string: "0.001")!, code: "CNY"))
        XCTAssertNil(Currency.byCode["XTS"])
    }

    func testRatesAreCrossedOnlyThroughSameTable() {
        let rates = RateTable(base: "EUR", rates: ["CNY": 8, "USD": 2])
        XCTAssertEqual(rates.convert(3, from: "USD", to: "CNY"), 12)
        XCTAssertEqual(rates.convert(8, from: "CNY", to: "EUR"), 1)
        XCTAssertNil(rates.rate(from: "JPY", to: "USD"))
        XCTAssertNil(rates.rate(from: "EUR", to: "JPY"))
        XCTAssertEqual(rates.rate(from: "JPY", to: "JPY"), 1)
        XCTAssertNil(rates.rate(from: "BAD", to: "BAD"))
        XCTAssertNil(RateTable(base: "EUR", rates: ["USD": 0]).rate(from: "USD", to: "EUR"))
    }

    func testTransferAndFeeAndRebuild() throws {
        let transfer = try Posting(kind: .transfer, source: source, code: "USD", amount: 10,
                                   target: target, targetCode: "CNY", received: 71, fee: 1)
        let income = try Posting(kind: .income, source: source, code: "USD", amount: 20)
        let expense = try Posting(kind: .expense, source: target, code: "CNY", amount: 4)
        let opening: [UUID: Decimal] = [source: 30, target: 0]
        func balances(_ entries: [Posting]) -> [UUID: Decimal] {
            entries.reduce(into: opening) { $1.apply(to: &$0) }
        }
        XCTAssertEqual(transfer.effectiveRate, Decimal(string: "7.1"))
        XCTAssertEqual(balances([income, expense, transfer]), [source: 39, target: 67])
        XCTAssertEqual(balances([income, expense]), [source: 50, target: -4])
        XCTAssertEqual(balances([]), opening)
    }

    func testInvalidTransfersAndEntries() {
        XCTAssertThrowsError(try Posting(kind: .transfer, source: source, code: "USD", amount: 1, target: source, targetCode: "CNY", received: 7))
        XCTAssertThrowsError(try Posting(kind: .transfer, source: source, code: "USD", amount: 1, target: target, targetCode: "USD", received: 2))
        XCTAssertThrowsError(try Posting(kind: .transfer, source: source, code: "USD", amount: 1, target: target, targetCode: "CNY", received: 7, fee: -1))
        XCTAssertThrowsError(try Posting(kind: .expense, source: source, code: "USD", amount: 0))
        XCTAssertThrowsError(try Posting(kind: .income, source: source, code: "USD", amount: 2, target: target))
    }

    func testEditsAndDeletesMatchFullReplay() throws {
        let original = try Posting(kind: .transfer, source: source, code: "USD", amount: 13,
                                   target: target, targetCode: "JPY", received: 1900, fee: Decimal(string: "0.27")!)
        let replacement = try Posting(kind: .income, source: target, code: "JPY", amount: 42)
        let opening: [UUID: Decimal] = [source: 0, target: 3]
        var projected = opening
        original.apply(to: &projected)
        original.apply(to: &projected, reversing: true)
        replacement.apply(to: &projected)
        var replayed = opening
        replacement.apply(to: &replayed)
        XCTAssertEqual(projected, replayed)
        replacement.apply(to: &projected, reversing: true)
        XCTAssertEqual(projected, opening)
    }

    func testFilterIncludesDestinationAndExcludesTransferFromStatistics() throws {
        let now = Date()
        let rows = [
            SearchEntry(id: UUID(), source: source, destination: target, code: "USD", destinationCode: "CNY", date: now,
                        kind: .transfer, amount: 5, text: "Trip"),
            SearchEntry(id: UUID(), source: target, destination: nil, code: "CNY", destinationCode: nil, date: now,
                        kind: .expense, amount: 2, text: "Trip lunch")]
        let filter = EntryFilter(query: "trip", wallet: target, currency: "CNY",
                                 interval: DateInterval(start: now, duration: 10))
        let result = try SearchResult.build(rows, filter: filter)
        XCTAssertEqual(result.ids, rows.map(\.id))
        XCTAssertEqual(result.totals, ["CNY": FlowTotals(income: 0, expense: 2)])
        let ended = EntryFilter(interval: DateInterval(start: now.addingTimeInterval(-10), end: now))
        XCTAssertTrue(try SearchResult.build(rows, filter: ended).ids.isEmpty)
    }
}
