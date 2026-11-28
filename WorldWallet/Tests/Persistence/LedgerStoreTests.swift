import XCTest
import SwiftData
@testable import WorldWallet

final class LedgerStoreTests: XCTestCase {
    private let locale = Locale(identifier: "en_US_POSIX")

    @MainActor func testRoundTripEditDeleteAndProtectedWallet() throws {
        let container = try LocalStore.open(inMemory: true)
        let model = try LedgerViewModel(context: ModelContext(container))
        XCTAssertTrue(model.wallets.isEmpty)
        XCTAssertTrue(model.entries.isEmpty)
        XCTAssertEqual(Portfolio(model: model).total, 0)
        XCTAssertEqual(model.settings.base, "CNY")

        var a = WalletDraft(base: "USD")
        a.name = "Test cash"
        a.opening = "100"
        var b = WalletDraft(base: "CNY")
        b.name = "Test bank"
        try model.saveWallet(a, editing: nil, locale: locale)
        try model.saveWallet(b, editing: nil, locale: locale)
        let source = model.wallets[0], target = model.wallets[1]
        XCTAssertNil(Portfolio(model: model).total)
        var entry = EntryDraft(kind: .transfer, wallet: source.id)
        entry.target = target.id
        entry.amount = "10"
        entry.received = "71.50"
        entry.fee = "0.25"
        try model.saveEntry(entry, editing: nil, locale: locale)
        let transfer = try XCTUnwrap(model.entries.first)
        XCTAssertEqual(model.balances[source.id], Decimal(string: "89.75"))
        XCTAssertEqual(model.balances[target.id], Decimal(string: "71.50"))
        XCTAssertEqual(transfer.rateText, "7.15")
        XCTAssertThrowsError(try model.deleteWallet(target))
        b.code = "EUR"
        XCTAssertThrowsError(try model.saveWallet(b, editing: target, locale: locale))
        entry.amount = "20"
        entry.received = "144"
        try model.saveEntry(entry, editing: transfer, locale: locale)
        XCTAssertEqual(model.balances[source.id], Decimal(string: "79.75"))
        XCTAssertEqual(model.balances[target.id], 144)
        let reopened = try LedgerViewModel(context: ModelContext(container))
        XCTAssertEqual(reopened.entries.count, 1)
        XCTAssertEqual(reopened.balances, model.balances)
        entry.kind = .income
        entry.category = "Refund"
        try model.saveEntry(entry, editing: transfer, locale: locale)
        XCTAssertEqual(model.balances[source.id], 120)
        XCTAssertEqual(model.balances[target.id], 0)
        XCTAssertNil(transfer.destination)
        XCTAssertNil(transfer.rateText)
        try model.deleteEntry(transfer)
        XCTAssertEqual(model.balances[source.id], 100)
        try model.deleteWallet(target)
        try model.clear()
        XCTAssertTrue(model.wallets.isEmpty && model.categories.isEmpty && model.entries.isEmpty)
    }

    @MainActor func testInvalidEditPreservesExistingEntry() throws {
        let container = try LocalStore.open(inMemory: true)
        let model = try LedgerViewModel(context: ModelContext(container))
        var wallet = WalletDraft()
        wallet.name = "Sample"
        try model.saveWallet(wallet, editing: nil, locale: locale)
        var draft = EntryDraft(wallet: model.wallets[0].id)
        draft.amount = "0.10"
        draft.category = "Tea"
        try model.saveEntry(draft, editing: nil, locale: locale)
        let id = model.wallets[0].id
        draft.amount = "0.001"
        XCTAssertThrowsError(try model.saveEntry(draft, editing: model.entries[0], locale: locale))
        XCTAssertEqual(model.categories.count, 1)
        XCTAssertEqual(model.balances[id], Decimal(string: "-0.1"))
        XCTAssertEqual(model.entries[0].amountText, "0.1")
    }

    @MainActor func testRateCacheSurvivesFailedRefreshAndClears() async throws {
        let store = try LocalStore.open(inMemory: true)
        let success = ExchangeRateService(provider: StubProvider(succeed: true))
        let first = try LedgerViewModel(context: ModelContext(store), service: success)
        await first.refresh()
        let second = try LedgerViewModel(context: ModelContext(store), service: ExchangeRateService(provider: StubProvider(succeed: false)))
        XCTAssertEqual(second.quotation?.table.rate(from: "EUR", to: "CNY"), 8)
        await second.refresh()
        XCTAssertTrue(second.refreshFailed)
        XCTAssertEqual(second.quotation?.table.rate(from: "EUR", to: "CNY"), 8)
        XCTAssertFalse(try XCTUnwrap(second.quotation).usableForValuation(at: Date(timeIntervalSince1970: 2_000_000_000)))
        try second.clear()
        XCTAssertNil(try LedgerViewModel(context: ModelContext(store)).quotation)
    }
}

private struct StubProvider: ExchangeRateProvider {
    let succeed: Bool
    func latest() async throws -> Quotation {
        guard succeed else { throw LedgerError.rate }
        return Quotation(provider: "Test", base: "EUR", quotedDay: "2020-01-02", values: ["CNY": 8])
    }
}
