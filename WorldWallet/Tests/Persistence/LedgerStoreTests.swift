import XCTest
import SwiftData
@testable import WorldWallet

final class LedgerStoreTests: XCTestCase {
    private let locale = Locale(identifier: "en_US_POSIX")

    @MainActor func testDiskMigrationFromV1PreservesUUIDAndBalances() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("fixture.store")
        let id: UUID
        do {
            let schema = Schema(versionedSchema: WalletSchemaV1.self)
            let config = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            let old = try ModelContainer(for: schema, configurations: [config])
            let wallet = Wallet(name: "Migration fixture", code: "USD", rank: 0)
            wallet.openingText = "100"; id = wallet.id
            let entry = Transaction(); entry.wallet = wallet; entry.code = "USD"; entry.amountText = "26.42"
            old.mainContext.insert(wallet); old.mainContext.insert(entry)
            try old.mainContext.save()
        }
        let upgraded = try LocalStore.open(at: url)
        let model = try withExtendedLifetime(upgraded) { try LedgerViewModel(context: upgraded.mainContext) }
        XCTAssertEqual(model.balances[id], Decimal(string: "73.58"))
        XCTAssertEqual(model.entries.count, 1); XCTAssertEqual(model.entries[0].wallet?.id, id)
        XCTAssertTrue(model.plans.isEmpty && model.occurrences.isEmpty && model.feeRules.isEmpty)
    }

    @MainActor func testCatchUpAtomicFeesPendingAndResume() async throws {
        let store = try LocalStore.open(inMemory: true)
        let model = try LedgerViewModel(context: store.mainContext)
        for (name, balance) in [("Alipay","12"),("ETF","0")] {
            var draft = WalletDraft(); draft.name = name; draft.opening = balance
            try model.saveWallet(draft, editing: nil, locale: locale)
        }
        let target = model.wallets[1], source = model.wallets[0]
        var terms = RecurringInvestmentService.defaults(target, model: model)
        XCTAssertEqual(terms.source, source.id)
        terms.amount = "5"; terms.fee = "1"; terms.schedule.zone = "UTC"
        let start = Date(timeIntervalSince1970: 1795651200)
        terms.schedule.start = start
        let now = start.addingTimeInterval(172801)
        try RecurringInvestmentService.save(terms, enabled: true, wallet: target, model: model, now: now)
        try await RecurringInvestmentService.process(model, now: now)
        try await RecurringInvestmentService.process(model, now: now)
        XCTAssertEqual(model.occurrences.count, 3); XCTAssertEqual(model.entries.count, 2)
        XCTAssertEqual(model.balances[source.id], 0); XCTAssertEqual(model.balances[target.id], 10)
        let pending = try XCTUnwrap(model.occurrences.last)
        XCTAssertEqual(pending.problem, LedgerError.funds.rawValue)
        let totals = try SearchResult.build(model.searchRows, filter: EntryFilter()).totals
        XCTAssertEqual(totals["CNY"]?.expense, 2); XCTAssertEqual(totals["CNY"]?.income, 0)
        var deposit = EntryDraft(kind: .income, wallet: source.id); deposit.amount = "6"; deposit.category = "Test"
        try model.saveEntry(deposit, editing: nil, locale: locale)
        try RecurringInvestmentService.retry(pending, model: model)
        try RecurringInvestmentService.retry(pending, model: model)
        XCTAssertNil(pending.problem); XCTAssertEqual(model.balances[target.id], 15)
        XCTAssertThrowsError(try model.deleteEntry(try XCTUnwrap(model.entriesByID[pending.transferID!])))
        try RecurringInvestmentService.save(terms, enabled: false, wallet: target, model: model, now: now)
        let later = now.addingTimeInterval(864000)
        try await RecurringInvestmentService.process(model, now: later)
        try RecurringInvestmentService.save(terms, enabled: true, wallet: target, model: model, now: later)
        XCTAssertGreaterThanOrEqual(model.plans[0].cursor, later)
        let reopened = try LedgerViewModel(context: ModelContext(store))
        XCTAssertEqual(reopened.balances, model.balances)
        XCTAssertEqual(reopened.receipts.count, 3)
    }

    @MainActor func testPendingMissingSourceRateAndTariffRecoverExactlyOnce() async throws {
        let store = try LocalStore.open(inMemory: true), model = try LedgerViewModel(context: store.mainContext)
        for (name, code) in [("Funding","CNY"),("ETF","USD")] {
            var w = WalletDraft(base: code); w.name = name; w.opening = name == "Funding" ? "100" : "0"
            try model.saveWallet(w, editing: nil, locale: locale)
        }
        let target = model.wallets[1], source = model.wallets[0]
        var terms = PlanTerms(); terms.amount = "10"; terms.schedule.zone = "UTC"
        terms.schedule.start = Date(timeIntervalSince1970: 1795651200)
        try RecurringInvestmentService.save(terms, enabled: true, wallet: target, model: model, now: terms.schedule.start)
        try await RecurringInvestmentService.process(model, now: terms.schedule.start)
        let item = try XCTUnwrap(model.occurrences.first)
        XCTAssertEqual(item.problem, LedgerError.wallet.rawValue); XCTAssertTrue(model.entries.isEmpty)
        terms.source = source.id
        try RecurringInvestmentService.retry(item, model: model, replacement: terms)
        XCTAssertEqual(item.problem, LedgerError.rate.rawValue)
        terms.transferRate = "0.14"
        try RecurringInvestmentService.retry(item, model: model, replacement: terms)
        XCTAssertEqual(item.problem, LedgerError.unknownFee.rawValue)
        XCTAssertEqual(model.balances[source.id], 100)
        var tariff = FeeRule(platform: "Fixture", operation: .subscribe, currency: "CNY", fixed: 1,
                             source: "Fictional statement", conditions: "Test purchase")
        try model.storeRule(tariff); terms.ruleID = tariff.id
        try RecurringInvestmentService.retry(item, model: model, replacement: terms)
        let receipt = try XCTUnwrap(model.receipts.values.first)
        XCTAssertEqual(receipt.quote?.fee, 1); XCTAssertNil(item.problem)
        XCTAssertEqual(model.balances[source.id], 89); XCTAssertEqual(model.balances[target.id], Decimal(string: "1.4"))
        tariff.fixed = 3; try model.storeRule(tariff)
        XCTAssertEqual(receipt.quote?.rule?.fixed, 1)
        let booked = try XCTUnwrap(model.entriesByID[receipt.transferID])
        try model.confirmInvestmentFee(booked, fee: "0.50", locale: locale)
        XCTAssertEqual(model.balances[source.id], Decimal(string: "89.5"))
        XCTAssertEqual(receipt.quote?.fee, Decimal(string: "0.5"))
        XCTAssertFalse(try XCTUnwrap(receipt.quote).scheduledEstimate)
        XCTAssertEqual(model.occurrences.count, 1)
        try await RecurringInvestmentService.process(model, now: terms.schedule.start)
        XCTAssertEqual(model.entries.count, 1)
        try model.clear()
        XCTAssertTrue(model.occurrences.isEmpty && model.plans.isEmpty && model.receipts.isEmpty && model.feeRules.isEmpty)
    }

    @MainActor func testSingleWalletDepositWithdrawalAndFeeOverrides() throws {
        let container = try LocalStore.open(inMemory: true)
        let model = try LedgerViewModel(context: container.mainContext)
        var w = WalletDraft(); w.name = "Fee test"; w.opening = "100"
        try model.saveWallet(w, editing: nil, locale: locale)
        let wallet = model.wallets[0]
        let rule = FeeRule(defaultWalletID: wallet.id, platform: "Fixture", operation: .deposit, currency: "CNY",
                           fixed: 1, source: "Fixture", conditions: "Sample only")
        try model.storeRule(rule)
        var d = EntryDraft(kind: .income, wallet: wallet.id)
        d.operation = .deposit; d.chargeEnabled = true; d.amount = "20"; d.category = "Deposit"; d.feeMode = .included
        d.rule = model.defaultRule(wallet: wallet.id, operation: d.operation, payer: nil)
        XCTAssertEqual(d.rule?.id, rule.id)
        try model.saveEntry(d, editing: nil, locale: locale)
        let id = try XCTUnwrap(model.receipts.keys.first), original = try XCTUnwrap(model.entriesByID[id])
        XCTAssertEqual(model.balances[wallet.id], 119)
        let totals = try SearchResult.build(model.searchRows, filter: EntryFilter()).totals["CNY"]
        XCTAssertEqual(totals, FlowTotals(income: 20, expense: 1))
        d = model.transferDraft(original); d.kind = .expense; d.operation = .withdraw; d.fee = "2"; d.category = "Withdrawal"
        try model.saveEntry(d, editing: original, locale: locale)
        XCTAssertEqual(model.entries.count, 2); XCTAssertEqual(model.balances[wallet.id], 80)
        try model.deleteEntry(original)
        XCTAssertEqual(model.balances[wallet.id], 100); XCTAssertTrue(model.entries.isEmpty)
    }

    @MainActor func testExternalFeeSnapshotAndLinkedEdit() throws {
        let store = try LocalStore.open(inMemory: true), model = try LedgerViewModel(context: store.mainContext)
        for code in ["USD","EUR","JPY"] {
            var draft = WalletDraft(base: code); draft.name = code; draft.opening = "100"
            try model.saveWallet(draft, editing: nil, locale: locale)
        }
        let wallets = model.wallets
        var entry = EntryDraft(kind: .transfer, wallet: wallets[0].id)
        entry.amount = "10"; entry.received = "8"; entry.target = wallets[1].id; entry.feePayer = wallets[2].id
        XCTAssertThrowsError(try model.saveEntry(entry, editing: nil, locale: locale))
        XCTAssertTrue(model.entries.isEmpty)
        entry.fee = "2"; try model.saveEntry(entry, editing: nil, locale: locale)
        let receipt = try XCTUnwrap(model.receipts.values.first), transfer = try XCTUnwrap(model.entriesByID[receipt.transferID])
        XCTAssertEqual(model.balances[wallets[2].id], 98); XCTAssertEqual(model.balances[wallets[0].id], 90)
        XCTAssertEqual(model.balances[wallets[1].id], 108)
        XCTAssertEqual(receipt.quote?.rate, Decimal(string: "0.8"))
        XCTAssertThrowsError(try model.deleteEntry(try XCTUnwrap(model.entriesByID[receipt.chargeID!])))
        var updated = model.transferDraft(transfer); updated.fee = "3"
        try model.saveEntry(updated, editing: transfer, locale: locale)
        XCTAssertEqual(model.entries.count, 2); XCTAssertEqual(model.balances[wallets[2].id], 97)
        try model.deleteEntry(transfer)
        XCTAssertTrue(model.entries.isEmpty && model.receipts.isEmpty)
        XCTAssertTrue(model.balances.values.allSatisfy { $0 == 100 })
    }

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
