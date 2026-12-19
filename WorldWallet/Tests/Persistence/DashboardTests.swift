import XCTest
import SwiftData
import PDFKit
@testable import WorldWallet

final class DashboardTests: XCTestCase {
    let source = UUID(), target = UUID(), category = UUID()
    let now = Date(timeIntervalSince1970: 1_781_234_567)

    private func entry(_ kind: EntryKind, _ amount: Decimal, _ date: Date, _ code: String = "CNY") -> SearchEntry {
        SearchEntry(id: UUID(), source: source, destination: kind == .transfer ? target : nil, code: code,
                    destinationCode: kind == .transfer ? "CNY" : nil, date: date, kind: kind, amount: amount,
                    text: "Lunch · café", facts: EntryFacts(origin: .shortcut, categoryID: category, category: "Food"))
    }

    private func report(_ entries: [SearchEntry], _ filter: DashboardFilter = .init(period: .all)) throws -> DashboardReport {
        try DashboardLedger(entries: entries, names: [source: "Travel", target: "Fund"], base: "CNY").report(filter, now: now)
    }

    func testCompoundFilterFeesFXAndDrillDown() throws {
        var sent = entry(.transfer, 10, now, "USD")
        sent.facts.categoryID = nil
        sent.facts.received = 72; sent.facts.savedBase = "CNY"; sent.facts.savedRate = 8; sent.fee = 1
        var expense = entry(.expense, 2, now, "EUR")
        expense.facts.savedBase = "CNY"; expense.facts.savedRate = 8
        let rows = [sent, expense, entry(.expense, 300, now, "JPY"), entry(.income, 100, now)]
        let r = try report(rows)
        XCTAssertEqual(r.totals, ReportTotals(income: 100, expense: Decimal(string: "23.2")!, transfer: 72,
                                               fees: Decimal(string: "7.2")!, count: 4, missing: 1))
        XCTAssertEqual(r.missingCodes, ["JPY"])
        XCTAssertEqual(r.flows.first?.count, 1)
        XCTAssertEqual(r.wallets.first(where: { $0.id == target })?.received, 72)
        XCTAssertEqual(try report(rows, .init(period: .all, wallet: target)).totals.expense, 0)
        let fees = try report(rows, .init(period: .all, kind: .expense, category: .fee))
        XCTAssertEqual(fees.totals.expense, r.totals.fees)
        XCTAssertEqual(fees.rows.first?.id, sent.id)
        let filter = DashboardFilter(period: .all, kind: .expense, wallet: source, currency: "EUR", category: .named(category),
                                     origin: .shortcut, lower: 15, upper: 16, text: "CAFE", sort: .largest)
        XCTAssertEqual(try report(rows, filter).rows.map(\.id), [expense.id])
        XCTAssertEqual(try report(rows, .init(period: .all, lower: 1)).excludedByRange, 1)
        XCTAssertEqual(r.months.first?.totals, r.totals)
        XCTAssertEqual(r.years.first?.totals, r.totals)
    }

    func testDailyOriginalFlowsAndActualCategories() throws {
        var sent = entry(.transfer, 10, now, "USD")
        sent.facts.received = 72
        sent.fee = 1
        var lunch = entry(.expense, 12, now, "EUR")
        lunch.facts.note = "  Lunch at the station  "
        let earlier = entry(.expense, 25, now.addingTimeInterval(-2 * 86_400))
        let rows = [earlier, sent, lunch, entry(.income, 50, now)]
        let r = try report(rows, DashboardFilter())
        XCTAssertEqual(r.dates.count, 2)
        let day = try XCTUnwrap(r.dates.first)
        let flows = try XCTUnwrap(r.dailyFlows[day])
        XCTAssertEqual(flows["USD"], FlowTotals(income: 0, expense: 1))
        XCTAssertEqual(flows["EUR"], FlowTotals(income: 0, expense: 12))
        XCTAssertEqual(flows["CNY"], FlowTotals(income: 50, expense: 0))
        XCTAssertEqual(r.rows.last?.id, earlier.id)
        XCTAssertEqual(r.rows.first { $0.id == lunch.id }?.purpose, "Lunch at the station")
        XCTAssertEqual(r.rows.first { $0.id == lunch.id }?.symbol, "fork.knife")
        XCTAssertEqual(r.rows.first { $0.id == sent.id }?.path, "Travel → Fund")
        XCTAssertEqual(r.missingCodes, ["EUR"])
        let charges = try report(rows, .init(kind: .expense, currency: "USD"))
        XCTAssertEqual(charges.dailyFlows[day]?["USD"]?.expense, 1)
        XCTAssertEqual(charges.rows.first?.category, .fee)
        XCTAssertTrue(try report(rows, .init(wallet: target)).currencyFlows.isEmpty)
        let ordered = try report(rows, .init(sort: .largest))
        XCTAssertEqual(ordered.totals, r.totals)
        XCTAssertEqual(ordered.currencyFlows, r.currencyFlows)
        XCTAssertEqual(ordered.rows.last?.id, lunch.id)
        XCTAssertEqual(EntrySymbol.category("交通出行"), "tram.fill")
        XCTAssertEqual(EntrySymbol.category("订阅"), "repeat")
        XCTAssertEqual(EntrySymbol.category("购物"), "bag.fill")
        XCTAssertEqual(EntrySymbol.category("返现"), "arrow.uturn.backward.circle.fill")
        XCTAssertEqual(EntrySymbol.category(nil), "questionmark.circle")
        XCTAssertEqual(EntrySymbol.category("Custom"), "tag.fill")
    }

    func testWindowsAndBoundaryInDST() throws {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let day = try XCTUnwrap(c.date(from: DateComponents(year: 2026, month: 3, day: 8)))
        let filter = DashboardFilter(period: .custom, from: day, through: day)
        let window = try XCTUnwrap(filter.windows(now: day, calendar: c).current)
        XCTAssertEqual(window.duration, 23 * 3600)
        let rows = [entry(.income, 2, day.addingTimeInterval(-1)), entry(.expense, 12, day),
                    entry(.income, 3, window.end.addingTimeInterval(-0.5)), entry(.expense, 100, window.end)]
        let ledger = DashboardLedger(entries: rows, names: [:], base: "CNY")
        let r = try ledger.report(filter, now: day, calendar: c)
        XCTAssertEqual(r.daily, 12); XCTAssertEqual(r.totals.net, -9)
        XCTAssertEqual(r.previous.income, 2)
        XCTAssertEqual(ReportTotals.change(r.totals.income, r.previous.income), Decimal(string: "0.5"))
        XCTAssertNil(ReportTotals.change(1, 0))
        for period in DashboardPeriod.allCases where period != .all && period != .custom {
            let dates = DashboardFilter(period: period).windows(now: day, calendar: c)
            XCTAssertTrue(try XCTUnwrap(dates.current).contains(day))
            XCTAssertLessThanOrEqual(try XCTUnwrap(dates.prior).end, try XCTUnwrap(dates.current).start)
        }
    }

    func testRealLocalFilesAndSpreadsheetSafety() throws {
        var e = entry(.expense, 23, now)
        e.facts.note = "=1+1,\n\"测试\" & <tag>"
        let data = try report([e])
        let writer = StatementWriter(report: data, base: "CNY", locale: Locale(identifier: "zh-Hans"))
        let csv = String(decoding: try writer.render(.csv), as: UTF8.self)
        XCTAssertTrue(csv.contains("\"'=1+1,\n\"\"测试\"\" & <tag>\""))
        let xlsx = try writer.render(.xlsx)
        XCTAssertEqual(Array(xlsx.prefix(4)), [80, 75, 3, 4])
        for (name, bytes) in [("ww-report-xlsx", xlsx), ("ww-report-csv", try writer.render(.csv))] {
            let sample = XCTAttachment(data: bytes, uniformTypeIdentifier: "public.data")
            sample.name = name
            sample.lifetime = .keepAlways
            add(sample)
        }
        let xml = String(decoding: xlsx, as: UTF8.self)
        XCTAssertTrue(xml.contains("xl/worksheets/sheet1.xml"))
        XCTAssertTrue(xml.contains("&amp; &lt;tag&gt;"))
        XCTAssertTrue(xml.contains("<v>23</v>"))
        XCTAssertFalse(xml.contains("<f>"))
        let pdf = try XCTUnwrap(PDFDocument(data: writer.render(.pdf)))
        XCTAssertEqual(pdf.pageCount, 1)
        XCTAssertTrue(pdf.string?.contains("WORLD WALLET") == true)
        let long = try report((0..<30).map { _ in entry(.expense, 1, now) })
        let pages = try StatementWriter(report: long, base: "CNY", locale: .current).render(.pdf)
        XCTAssertGreaterThan(PDFDocument(data: pages)?.pageCount ?? 0, 1)
        XCTAssertThrowsError(try Spreadsheet.book(headers: ["Note"], count: 1) { _ in [String(repeating: "A", count: 32768)] })
    }

    func testTenThousandRowsAndCancellation() async throws {
        let rows = (0..<10_000).map { entry(.expense, Decimal($0 + 1), now.addingTimeInterval(-Double($0) * 3600)) }
        let ledger = DashboardLedger(entries: rows, names: [:], base: "CNY")
        let clock = ContinuousClock()
        let start = clock.now
        let result = try ledger.report(.init(period: .all, sort: .largest))
        print("Dashboard 10000 rows, aggregate and sort: \(start.duration(to: clock.now))")
        XCTAssertEqual(result.rows.count, 10_000); XCTAssertEqual(result.rows.first?.amount, 10_000)
        XCTAssertEqual(result.totals.expense, 50_005_000)
        XCTAssertEqual(result.months.reduce(0) { $0 + $1.totals.count }, 10_000)
        let task = Task { try ledger.report(.init(period: .all)) }
        task.cancel()
        do { _ = try await task.value; XCTFail("Cancelled report published") } catch is CancellationError {}
    }

    @MainActor func testHistoricalPriceAndOriginSurviveRefreshAndNoteEdit() async throws {
        let store = try LocalStore.open(inMemory: true)
        let model = try LedgerViewModel(context: store.mainContext, service: ExchangeRateService(provider: ReportQuotes()))
        var wallet = WalletDraft(base: "EUR")
        wallet.name = "Travel"
        try model.saveWallet(wallet, editing: nil, locale: .current)
        let payer = try XCTUnwrap(model.wallets.first)
        await model.refresh()
        var d = EntryDraft(wallet: payer.id)
        d.category = "Tea"; d.amount = "10"; d.submissionID = UUID()
        d.date = try XCTUnwrap(ISO8601DateFormatter().date(from: "2025-03-01T12:00:00Z"))
        try QuickLedger.commit(d, source: ShortcutWallet(payer), category: .new(.expense), in: model)
        await model.refresh()
        XCTAssertEqual(model.quotations.first?.values["CNY"], 9)
        let old = try XCTUnwrap(model.entries.first)
        var edit = EntryDraft(entry: old)
        edit.note = "Edited"
        try model.saveEntry(edit, editing: old, locale: .current)
        try model.reload()
        let r = try model.dashboardLedger.report(.init(period: .all, origin: .shortcut, text: "Edited"))
        XCTAssertEqual(r.totals.expense, 80)
        XCTAssertEqual(r.rows.first?.entry.facts.quotedDay, "2025-03-01")
        model.prefer { $0.base = "USD" }
        XCTAssertEqual(try model.dashboardLedger.report(.init(period: .all)).totals.missing, 1)
    }

    @MainActor func testV2UpgradeEditDeleteAndClear() throws {
        let directory = isolatedStoreDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("V2.store")
        let id = UUID()
        do {
            let schema = Schema(versionedSchema: WalletSchemaV2.self)
            let config = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            let old = try ModelContainer(for: schema, configurations: [config])
            let wallet = Wallet(name: "Fixture", code: "CNY", rank: 0)
            old.mainContext.insert(wallet)
            let e = Transaction()
            old.mainContext.insert(e)
            e.wallet = wallet; e.amountText = "12"; e.id = id
            try old.mainContext.save()
        }
        #if !WW_RESCUE
        let vault = BackupFiles(support: directory)
        try BackupMigration.protect(url, files: vault)
        let item = try XCTUnwrap(vault.list().first)
        let archive = try BackupCodec.decode(BackupCodec.read(item.id))
        XCTAssertEqual(archive.model, 2)
        let recovered = try LocalStore.open(inMemory: true)
        try archive.install(into: recovered.mainContext)
        let checked = try LedgerViewModel(context: recovered.mainContext)
        XCTAssertEqual(checked.entries.count, 1)
        #endif
        let store = try LocalStore.open(at: url)
        let model = try LedgerViewModel(context: store.mainContext)
        let wallet = try XCTUnwrap(model.wallets.first)
        XCTAssertEqual(model.balances[wallet.id], -12)
        XCTAssertEqual(model.searchRows.first?.facts.origin, .legacy)
        var draft = EntryDraft(wallet: wallet.id)
        draft.amount = "3"; draft.category = "Meal"
        try model.saveEntry(draft, editing: nil, locale: .current)
        let manual = try XCTUnwrap(model.entries.first { $0.id != id })
        draft.amount = "4"
        try model.saveEntry(draft, editing: manual, locale: .current)
        XCTAssertEqual(try model.dashboardLedger.report(.init(period: .all)).totals.expense, 16)
        try model.deleteEntry(manual)
        XCTAssertEqual(try model.context.fetchCount(FetchDescriptor<EntryProvenance>()), 0)
        try model.saveEntry(draft, editing: nil, locale: .current)
        try model.clear()
        XCTAssertTrue(model.dashboardLedger.entries.isEmpty)
        XCTAssertEqual(try model.context.fetchCount(FetchDescriptor<EntryProvenance>()), 0)
    }
}

private actor ReportQuotes: ExchangeRateProvider {
    private var calls = 0
    func latest() async throws -> [Quotation] {
        calls += 1
        return [Quotation(provider: "Fixture", base: "EUR", quotedDay: calls == 1 ? "2025-03-01" : "2025-03-02",
                         values: ["CNY": calls == 1 ? 8 : 9])]
    }
}
