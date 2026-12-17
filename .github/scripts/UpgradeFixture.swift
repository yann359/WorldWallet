
// Compiled only in the disposable simulator test target by upgrade_smoke.sh.
#if DEBUG && targetEnvironment(simulator)
final class UpgradeFixture: XCTestCase {
    private let request = UUID(uuidString: "D481ED58-6C71-473B-9930-FE88109CE7B4")!
    private let locale = Locale(identifier: "en_US_POSIX")

    @MainActor func testWrite() async throws {
        let model = try PlanRefresh.productionModel()
        guard model.wallets.isEmpty, model.entries.isEmpty else { return XCTFail("Expected fresh simulator") }
        for (name, opening) in [("Alipay", "100"), ("ETF", "0")] {
            var draft = WalletDraft(base: "CNY")
            draft.name = name; draft.opening = opening
            try model.saveWallet(draft, editing: nil, locale: locale)
        }
        let source = model.wallets[0], target = model.wallets[1]
        var income = EntryDraft(kind: .income, wallet: source.id)
        income.category = "Fixture"; income.amount = "20"
        try model.saveEntry(income, editing: nil, locale: locale)
        let action = QuickExpenseIntent()
        action.wallet = ShortcutWallet(source); action.amount = 3; action.newCategory = "Fixture"
        action.requestKey = request.uuidString
        _ = try await action.perform()
        var transfer = EntryDraft(kind: .transfer, wallet: source.id)
        transfer.target = target.id; transfer.amount = "10"; transfer.fee = "1"
        try model.saveEntry(transfer, editing: nil, locale: locale)
        var terms = RecurringInvestmentService.defaults(target, model: model)
        terms.amount = "5"; terms.fee = "1"; terms.schedule.zone = "UTC"
        let now = Date.now
        terms.schedule.start = now
        try RecurringInvestmentService.save(terms, enabled: true, wallet: target, model: model, now: now)
        try await RecurringInvestmentService.process(model, now: now)
        try RecurringInvestmentService.save(terms, enabled: false, wallet: target, model: model, now: now)
        try verify(model)
    }

    @MainActor func testRead() throws {
        let model = try PlanRefresh.productionModel()
        XCTAssertTrue(try QuickLedger.model() === model)
        try verify(model)

        // Only executed on the disposable candidate after a successful upgrade.
        // Keep a due plan, a cached quote and a deliberately undecodable rule.
        let plan = try XCTUnwrap(model.plans.first)
        // This host is still running the healthy WalletShell. Detach only its
        // transient projection before setting the persisted plan due. Otherwise
        // foreground catch-up can post before the failing cold launch.
        model.plans = []
        plan.enabled = true
        plan.cursor = Date.now.addingTimeInterval(-86400)
        let snapshot = ExchangeRateSnapshot(provider: "Fixture", base: "USD", day: "2025-01-01")
        model.context.insert(snapshot)
        let row = ExchangeRate(code: "CNY", rate: 7)
        model.context.insert(row)
        row.snapshot = snapshot
        let bad = try StoredFeeRule(FeeRule())
        bad.contents = Data("invalid-fixture".utf8)
        model.context.insert(bad)
        try model.context.save()
    }

    @MainActor private func verify(_ model: LedgerViewModel) throws {
        XCTAssertEqual(model.wallets.count, 2)
        let source = try XCTUnwrap(model.wallets.first { $0.name == "Alipay" })
        let target = try XCTUnwrap(model.wallets.first { $0.name == "ETF" })
        XCTAssertEqual(model.balances[source.id], 100)
        XCTAssertEqual(model.balances[target.id], 15)
        XCTAssertEqual(model.entries.count, 4)
        XCTAssertEqual(model.categories.count, 2)
        XCTAssertEqual(model.provenance.count, 4)
        XCTAssertEqual(model.entriesByID[request]?.category?.name, "Fixture")
        XCTAssertEqual(model.provenance[request]?.origin, RecordOrigin.shortcut.rawValue)
        XCTAssertEqual(model.receipts.count, 2)
        XCTAssertEqual(model.plans.count, 1)
        XCTAssertEqual(model.plans.first?.walletID, target.id)
        XCTAssertEqual(model.occurrences.count, 1)
        let item = try XCTUnwrap(model.occurrences.first)
        let id = try XCTUnwrap(item.transferID)
        XCTAssertEqual(model.entriesByID[id]?.wallet?.id, source.id)
        XCTAssertEqual(model.entriesByID[id]?.destination?.id, target.id)
        XCTAssertEqual(model.receipts[id]?.occurrence, item.key)
        XCTAssertEqual(model.receipts[id]?.quote?.fee, 1)
        let totals = try model.dashboardLedger.report(.init(period: .all)).totals
        XCTAssertEqual(totals, ReportTotals(income: 20, expense: 5, transfer: 15, fees: 2, count: 4))
    }
}
#endif
