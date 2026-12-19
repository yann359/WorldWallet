import XCTest
import SwiftData
@testable import WorldWallet

// SwiftData can retain SQLite handles after a test returns. Let the disposable
// simulator reclaim its temporary directory after the host process exits.
func isolatedStoreDirectory() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
}

final class LedgerStoreTests: XCTestCase {
    private let locale = Locale(identifier: "en_US_POSIX")

    #if !WW_RESCUE
    @MainActor func testPrivateLedgerRequiresChoicePreservesExistingFilesAndReopens() throws {
        let support = isolatedStoreDirectory()
        let defaults = try XCTUnwrap(UserDefaults(suiteName: UUID().uuidString))
        let choice = LocalStore.PrivateLedger(support: support, defaults: defaults)
        XCTAssertNil(try choice.selected())
        XCTAssertFalse(FileManager.default.fileExists(atPath: support.path))
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        let originals = ["", "-wal", "-shm"].map { support.appendingPathComponent("default.store" + $0) }
        for file in originals {
            try Data(file.lastPathComponent.utf8).write(to: file, options: .withoutOverwriting)
        }
        XCTAssertNil(try choice.selected())
        let model = try choice.create()
        XCTAssertTrue(model.wallets.isEmpty && model.entries.isEmpty && model.plans.isEmpty)
        var draft = WalletDraft(base: "CNY")
        draft.name = "Separate"
        draft.opening = "12"
        try model.saveWallet(draft, editing: nil, locale: locale)
        let wallet = try XCTUnwrap(model.wallets.first)
        var entry = EntryDraft(kind: .expense, wallet: wallet.id)
        entry.amount = "2"
        entry.category = "Test"
        try model.saveEntry(entry, editing: nil, locale: locale)
        let selected = try XCTUnwrap(choice.selected())
        XCTAssertThrowsError(try choice.create())
        XCTAssertEqual(try choice.selected(), selected)
        let store = try LocalStore.open(at: selected)
        let reopened = try LedgerViewModel(context: store.mainContext)
        XCTAssertEqual(reopened.entries.count, 1)
        XCTAssertEqual(reopened.balances[wallet.id], 10)
        for file in originals {
            XCTAssertEqual(try Data(contentsOf: file), Data(file.lastPathComponent.utf8))
        }
        let missing = LocalStore.PrivateLedger(support: isolatedStoreDirectory(), defaults: defaults)
        XCTAssertThrowsError(try missing.selected())
        XCTAssertThrowsError(try missing.create())
        XCTAssertFalse(FileManager.default.fileExists(atPath: missing.support.path))
    }

    @MainActor func testInvalidPrivateSelectionCannotCreateAReplacement() throws {
        let support = isolatedStoreDirectory()
        let defaults = try XCTUnwrap(UserDefaults(suiteName: UUID().uuidString))
        let choice = LocalStore.PrivateLedger(support: support, defaults: defaults)
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        let marker = support.appendingPathComponent("WorldWallet.active")
        try Data("../default.store".utf8).write(to: marker, options: .withoutOverwriting)
        XCTAssertThrowsError(try choice.selected())
        XCTAssertThrowsError(try choice.create())
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: support.path), ["WorldWallet.active"])
        XCTAssertTrue(StartupIssue(.files, .access, codes: ["location"]).locationConflict)
        XCTAssertFalse(StartupIssue(.files, .access).locationConflict)
        XCTAssertFalse(StartupIssue(.protection, .locked).locationConflict)
        XCTAssertFalse(StartupIssue(.container, .migration).locationConflict)
    }
    #endif

    func testAccessRecheckDoesNotBypassOtherFailuresOrAnUnexpectedLocation() throws {
        XCTAssertTrue(StartupIssue(.container, .access).canRecheckOnActivation)
        XCTAssertFalse(StartupIssue(.saveSettings, .access).canRecheckOnActivation)
        XCTAssertFalse(StartupIssue(.container, .migration).canRecheckOnActivation)
        XCTAssertFalse(StartupIssue(.posting, .integrity).canRecheckOnActivation)
        let support = isolatedStoreDirectory()
        let other = isolatedStoreDirectory().appendingPathComponent("default.store")
        try FileManager.default.createDirectory(at: other.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("unrelated".utf8).write(to: other, options: .withoutOverwriting)
        XCTAssertNoThrow(try LocalStore.requireLocation(support.appendingPathComponent("default.store"), support: support))
        XCTAssertThrowsError(try LocalStore.requireLocation(other, support: support)) {
            XCTAssertEqual(($0 as? StartupIssue)?.canRecheckOnActivation, false)
        }
        XCTAssertEqual(try Data(contentsOf: other), Data("unrelated".utf8))
    }

    func testStartupErrorChainIsRedactedAndSpecific() {
        XCTAssertTrue(StartupIssue.classify(SwiftDataError.loadIssueModelContainer, at: .container).needsExplicitRetry)
        XCTAssertEqual(StartupIssue.classify(SwiftDataError.backwardMigration, at: .container).cause, .migration)
        XCTAssertFalse(StartupIssue(.protection, .locked).needsExplicitRetry)
        XCTAssertFalse(StartupIssue(.container, .busy).needsExplicitRetry)
        let secret = "Synthetic-private-value"
        let disk = NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC), userInfo: [NSFilePathErrorKey: secret])
        let inner = NSError(domain: NSCocoaErrorDomain, code: 134060, userInfo: [NSUnderlyingErrorKey: disk])
        let outer = NSError(domain: secret, code: 987654, userInfo: [
            NSLocalizedDescriptionKey: secret, "NSDetailedErrors": [inner]
        ])
        let issue = StartupIssue.classify(outer, at: .container)
        XCTAssertEqual(issue.cause, .space)
        XCTAssertEqual(issue.diagnostic, "WW-container-space-other-C134060-P\(ENOSPC)")
        for (code, expected) in [(517, StartupIssue.Cause.busy), (6, .busy), (8, .access),
                                 (11, .integrity), (13, .space), (14, .unknown)] {
            let sql = NSError(domain: "NSSQLiteErrorDomain", code: code)
            let wrapped = NSError(domain: NSCocoaErrorDomain, code: 134060, userInfo: [NSUnderlyingErrorKey: sql])
            XCTAssertEqual(StartupIssue.classify(wrapped, at: .container).cause, expected)
        }
        XCTAssertEqual(StartupIssue.classify(CocoaError(.fileReadNoPermission), at: .files).cause, .access)
        XCTAssertEqual(StartupIssue.classify(NSError(domain: NSCocoaErrorDomain, code: 134100), at: .container).cause, .migration)
        XCTAssertEqual(StartupIssue.classify(NSError(domain: secret, code: 13), at: .container).cause, .unknown)
    }

    @MainActor func testIncompleteFilesStopBeforeSwiftDataCreatesAStore() throws {
        let directory = isolatedStoreDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("synthetic.store")
        try LocalStore.checkFiles(at: url, expected: false)
        XCTAssertThrowsError(try LocalStore.checkFiles(at: url, expected: true))
        for (index, suffix) in ["-shm", "-wal", "-journal", ""].enumerated() {
            let url = directory.appendingPathComponent("fixture-\(index).store")
            let file = URL(fileURLWithPath: url.path + suffix)
            let bytes = suffix.isEmpty ? Data() : Data("fixture".utf8)
            try bytes.write(to: file, options: .withoutOverwriting)
            XCTAssertThrowsError(try LocalStore.open(at: url)) {
                XCTAssertEqual(($0 as? StartupIssue)?.cause, .incomplete)
            }
            XCTAssertEqual(try Data(contentsOf: file), bytes)
            if !suffix.isEmpty { XCTAssertFalse(FileManager.default.fileExists(atPath: url.path)) }
        }
    }

    @MainActor func testFailedReloadNeverSeedsSettingsOrDropsBrokenRows() throws {
        for invalidRule in [true, false] {
            let store = try LocalStore.open(inMemory: true)
            let context = store.mainContext
            if invalidRule {
                let rule = try StoredFeeRule(FeeRule())
                rule.contents = Data("Synthetic-private-value".utf8)
                context.insert(rule)
            } else {
                context.insert(Transaction()) // orphan with no wallet
            }
            try context.save()
            XCTAssertThrowsError(try LedgerViewModel(context: context)) {
                let issue = $0 as? StartupIssue
                XCTAssertEqual(issue?.stage, invalidRule ? .rules : .posting)
                XCTAssertEqual(issue?.cause, .integrity)
                XCTAssertFalse(issue?.diagnostic.contains("Synthetic-private-value") ?? true)
            }
            let verification = ModelContext(store)
            XCTAssertEqual(try verification.fetchCount(FetchDescriptor<AppSettings>()), 0)
            XCTAssertEqual(try verification.fetchCount(FetchDescriptor<StoredFeeRule>()), invalidRule ? 1 : 0)
            XCTAssertEqual(try verification.fetchCount(FetchDescriptor<Transaction>()), invalidRule ? 0 : 1)
        }
    }

    @MainActor func testBusyOpenRetriesAreBoundedAndNeverReplaySaves() async throws {
        var calls = 0
        let opened = try await StartupIssue.openWithRetry {
            calls += 1
            if calls == 1 { throw StartupIssue(.container, .busy) }
            return true
        }
        XCTAssertTrue(opened)
        XCTAssertEqual(calls, 2)
        for failure in [StartupIssue(.container, .busy), StartupIssue(.saveSettings, .busy),
                        StartupIssue(.container, .migration), StartupIssue(.ledger, .integrity),
                        StartupIssue(.container, .unknown), StartupIssue(.protection, .locked)] {
            calls = 0
            do {
                try await StartupIssue.openWithRetry { () throws -> Void in
                    calls += 1
                    throw failure
                }
                XCTFail("Unexpected open")
            } catch let caught as StartupIssue {
                XCTAssertEqual(caught.diagnostic, failure.diagnostic)
            }
            XCTAssertEqual(calls, failure.cause == .busy && failure.stage == .container ? 3 : 1)
        }
    }

    @MainActor func testInvalidRuleOffersOnlyVerifiedSavedBalancesAndDoesNotChangeRows() throws {
        let store = try LocalStore.open(at: isolatedStoreDirectory().appendingPathComponent("review.store"))
        let original = try LedgerViewModel(context: store.mainContext)
        for (name, opening) in [("First", "100"), ("Second", "0")] {
            var draft = WalletDraft(base: "CNY"); draft.name = name; draft.opening = opening
            try original.saveWallet(draft, editing: nil, locale: locale)
        }
        let first = original.wallets[0], second = original.wallets[1]
        var transfer = EntryDraft(kind: .transfer, wallet: first.id)
        transfer.target = second.id; transfer.amount = "10"; transfer.fee = "1"
        try original.saveEntry(transfer, editing: nil, locale: locale)
        let rule = try StoredFeeRule(FeeRule())
        let bad = Data("test-only".utf8)
        rule.contents = bad
        original.settings.hidden = true
        original.context.insert(rule)
        try original.context.save()
        let reader = ModelContext(store)
        var result: LedgerReview?
        XCTAssertThrowsError(try LedgerViewModel(context: reader, onReview: { result = $0 })) {
            XCTAssertEqual(($0 as? StartupIssue)?.stage, .rules)
        }
        let review = try XCTUnwrap(result)
        XCTAssertTrue(review.hidden)
        XCTAssertEqual(review.accounts.map { $0.balance }, [89, 10])
        XCTAssertEqual(review.rows.count, 1)
        XCTAssertEqual(review.rows.first?.fee, 1)
        XCTAssertEqual(review.rows.first?.destination, second.id)
        XCTAssertFalse(reader.autosaveEnabled)
        XCTAssertFalse(reader.hasChanges)
        XCTAssertEqual(try reader.fetch(FetchDescriptor<StoredFeeRule>()).first?.contents, bad)
        XCTAssertEqual(try reader.fetchCount(FetchDescriptor<TransferReceipt>()), 1)
        // A second failure in the actual postings must suppress even the review.
        original.context.insert(Transaction())
        try original.context.save()
        XCTAssertThrowsError(try LedgerViewModel(context: ModelContext(store), onReview: { _ in
            XCTFail("Never show partial balances")
        })) {
            XCTAssertEqual(($0 as? StartupIssue)?.stage, .posting)
        }
    }

    @MainActor func testConcurrentQuickEntryAndPlanCatchUpOnDisk() async throws {
        let directory = isolatedStoreDirectory()
        let url = directory.appendingPathComponent("concurrency.store")
        let previous = PlanRefresh.shared
        defer { PlanRefresh.shared = previous }
        let request = UUID()
        do {
            let store = try LocalStore.open(at: url)
            let model = try LedgerViewModel(context: store.mainContext)
            PlanRefresh.shared = model
            for (name, opening) in [("Alipay", "100"), ("ETF", "0")] {
                var wallet = WalletDraft(); wallet.name = name; wallet.opening = opening
                try model.saveWallet(wallet, editing: nil, locale: locale)
            }
            let target = model.wallets[1]
            var terms = RecurringInvestmentService.defaults(target, model: model)
            terms.amount = "5"; terms.fee = "1"; terms.schedule.zone = "UTC"
            terms.schedule.start = Date(timeIntervalSince1970: 1795651200)
            let now = terms.schedule.start.addingTimeInterval(86401)
            try RecurringInvestmentService.save(terms, enabled: true, wallet: target, model: model, now: now)
            let tasks = (0..<2).map { _ in
                Task { @MainActor in
                    let shared = try QuickLedger.model()
                    XCTAssertTrue(shared === model)
                    try await RecurringInvestmentService.process(shared, now: now)
                    let action = QuickExpenseIntent()
                    action.wallet = ShortcutWallet(shared.wallets[0])
                    action.requestKey = request.uuidString; action.amount = 3; action.newCategory = "Fixture"
                    do { _ = try await action.perform(); return 1 }
                    catch QuickEntryError.duplicate { return 0 }
                }
            }
            var accepted = 0
            for task in tasks { accepted += try await task.value }
            XCTAssertEqual(accepted, 1)
            PlanRefresh.shared = previous
        }
        let store = try LocalStore.open(at: url)
        let reopened = try LedgerViewModel(context: store.mainContext)
        XCTAssertEqual(reopened.entries.count, 3)
        XCTAssertEqual(reopened.occurrences.count, 2)
        XCTAssertEqual(reopened.balances[reopened.wallets[0].id], 85)
        XCTAssertEqual(reopened.balances[reopened.wallets[1].id], 10)
        XCTAssertNotNil(reopened.entriesByID[request])
        for item in reopened.occurrences {
            let id = try XCTUnwrap(item.transferID)
            XCTAssertEqual(reopened.receipts[id]?.occurrence, item.key)
            XCTAssertEqual(reopened.entriesByID[id]?.destination?.id, item.walletID)
        }
    }

    @MainActor func testShortcutDecimalNumberBridge() throws {
        // A Shortcuts Number can come from decimal text via NSNumber, not a Swift literal.
        for text in ["0.01", "0.1", "0.29", "1", "10", "12.34", "18.99", "20.20", "100", "999.99", "4.56", "8.03", "19.90"] {
            let expected = try AmountFormatter.parse(text, scale: 2, locale: locale)
            let bridged = NSDecimalNumber(decimal: expected).doubleValue
            let fixed = try XCTUnwrap(Double(text))
            for input in [fixed, bridged] {
                XCTAssertEqual(try AmountFormatter.parse(QuickLedger.amountText(input, code: "CNY"), scale: 2, locale: locale),
                               expected, "Number \(input) from \(text)")
            }
        }
    }

    @MainActor func testNumericShortcutInputPreservesDecimalScale() throws {
        let keyboard = Double(1899) * 0.01
        XCTAssertEqual(String(keyboard), "18.990000000000002")
        // v0.6.0 sent this spelling directly into the scale check.
        XCTAssertThrowsError(try AmountFormatter.parse(String(keyboard), scale: 2, locale: locale))
        XCTAssertEqual(try QuickLedger.amountText(keyboard, code: "CNY"), "18.99")
        for bad in [18.991, 18.995, 18.99.nextUp.nextUp, 0.00001, 0, -18.99, 1.0.nextUp] {
            XCTAssertThrowsError(try QuickLedger.amountText(bad, code: "CNY"))
        }
        XCTAssertThrowsError(try QuickLedger.amountText(18.99, code: "JPY"))
        XCTAssertEqual(try QuickLedger.amountText(12.50, code: "CNY"), "12.5")
        XCTAssertEqual(try QuickLedger.amountText(0.29, code: "CNY"), "0.29")
        XCTAssertEqual(try QuickLedger.amountText(0, code: "CNY", allowZero: true), "0")
        XCTAssertThrowsError(try AmountFormatter.parse(QuickLedger.amountText(1.005, code: "CNY"), scale: 2))
        XCTAssertThrowsError(try AmountFormatter.parse(QuickLedger.amountText(-1, code: "CNY"), scale: 2))
        XCTAssertThrowsError(try QuickLedger.amountText(.infinity, code: "CNY"))
        XCTAssertThrowsError(try QuickLedger.amountText(.nan, code: "CNY"))
        XCTAssertThrowsError(try QuickLedger.amountText(1e15, code: "CNY"))
    }

    @MainActor func testManualFixedAndPromptedAmountsReconcile() async throws {
        let store = try LocalStore.open(inMemory: true)
        let model = try LedgerViewModel(context: store.mainContext)
        let previous = PlanRefresh.shared; PlanRefresh.shared = model
        defer { PlanRefresh.shared = previous }
        model.prefer { $0.base = "CNY" }
        var w = WalletDraft(base: "CNY"); w.name = "Fixture"; w.opening = "5000"
        try model.saveWallet(w, editing: nil, locale: locale)
        let wallet = ShortcutWallet(try XCTUnwrap(model.wallets.first))
        var total: Decimal = 0
        let comma = Locale(identifier: "de_DE")
        let values = ["0.01", "0.1", "1", "10", "12.34", "18.99", "20.20", "100", "999.99"]
        for text in values {
            let expected = try AmountFormatter.parse(text, scale: 2, locale: locale)
            total += expected
            var manual = EntryDraft(kind: .expense, wallet: wallet.id)
            manual.category = "Fixture"; manual.amount = text.replacingOccurrences(of: ".", with: ",")
            try model.saveEntry(manual, editing: nil, locale: comma)

            let fixed = QuickLedgerIntent()
            fixed.kind = .income; fixed.wallet = wallet; fixed.newCategory = "Test income"
            fixed.amount = try XCTUnwrap(Double(text)); fixed.note = ""; fixed.feeRate = "  "
            _ = try await fixed.perform()

            let prompted = QuickLedgerIntent()
            prompted.kind = .expense; prompted.wallet = wallet; prompted.newCategory = "Fixture"
            var requests = 0
            try await prompted.record {
                requests += 1
                // Model the system's numeric result after interpreting a localized answer.
                if text == "18.99" { return Double(1899) * 0.01 }
                return NSDecimalNumber(string: manual.amount, locale: comma).doubleValue
            }
            XCTAssertEqual(requests, 1)
            XCTAssertEqual(try model.entries.first?.posting().amount, expected)
            XCTAssertEqual(model.balances[wallet.id], 5000 - total)
        }
        try model.reload()
        XCTAssertEqual(model.entries.count, 3 * values.count)
        XCTAssertTrue(model.receipts.isEmpty)
        XCTAssertEqual(model.balances[wallet.id], 5000 - total)
        let all = try model.dashboardLedger.report(.init())
        XCTAssertEqual(all.totals.income, total)
        XCTAssertEqual(all.totals.expense, 2 * total)
        let shortcuts = try model.dashboardLedger.report(.init(origin: .shortcut))
        XCTAssertEqual(shortcuts.totals.count, 2 * values.count)
        XCTAssertEqual(shortcuts.currencyFlows["CNY"]?.expense, total)
        XCTAssertEqual(shortcuts.currencyFlows["CNY"]?.income, total)
    }

    @MainActor func testShortcutWalletPrecisionAndNoPartialWrites() async throws {
        let store = try LocalStore.open(inMemory: true)
        let service = ExchangeRateService(provider: StubProvider(succeed: false), fallback: StubProvider(succeed: false))
        let model = try LedgerViewModel(context: store.mainContext, service: service)
        let previous = PlanRefresh.shared; PlanRefresh.shared = model
        defer { PlanRefresh.shared = previous }
        model.prefer { $0.base = "JPY" }
        for code in ["CNY", "JPY", "TRY", "USD", "HKD", "TWD"] {
            var draft = WalletDraft(base: code); draft.name = code; draft.opening = "100"
            try model.saveWallet(draft, editing: nil, locale: locale)
            let wallet = ShortcutWallet(try XCTUnwrap(model.wallets.first { $0.code == code }))
            let expense = QuickExpenseIntent()
            expense.wallet = wallet; expense.newCategory = "Food"
            expense.amount = code == "JPY" ? 10 : 12.34
            _ = try await expense.perform()
            XCTAssertEqual(model.balances[wallet.id], code == "JPY" ? 90 : Decimal(string: "87.66", locale: locale))
            let invalid = QuickLedgerIntent()
            invalid.kind = .expense; invalid.wallet = wallet; invalid.newCategory = "Invalid"
            invalid.amount = code == "JPY" ? 1.1 : 1.005
            do { _ = try await invalid.perform(); XCTFail("Excess precision in \(code)") }
            catch LedgerError.invalidAmount {}
        }
        let cny = ShortcutWallet(try XCTUnwrap(model.wallets.first { $0.code == "CNY" }))
        let jpy = ShortcutWallet(try XCTUnwrap(model.wallets.first { $0.code == "JPY" }))
        let transfer = QuickLedgerIntent()
        transfer.kind = .transfer; transfer.wallet = cny; transfer.destination = jpy
        transfer.amount = 10.01; transfer.received = 201.1; transfer.fee = 0
        let original = model.balances
        do { _ = try await transfer.perform(); XCTFail("Fractional arrival") }
        catch LedgerError.invalidAmount {}
        transfer.received = 201; transfer.payer = jpy; transfer.fee = 0.1
        do { _ = try await transfer.perform(); XCTFail("Fractional JPY fee") }
        catch LedgerError.invalidAmount {}
        let invalid = QuickLedgerIntent()
        invalid.wallet = cny; invalid.kind = .income; invalid.newCategory = "Invalid"
        do { try await invalid.record { throw CancellationError() }; XCTFail("Missing input") }
        catch is CancellationError {}
        for amount in [0.0, -1.0, 0.001] {
            invalid.amount = amount
            do { _ = try await invalid.perform(); XCTFail("Invalid amount") }
            catch LedgerError.positive {} catch LedgerError.invalidAmount {}
        }
        var manual = EntryDraft(kind: .expense, wallet: cny.id)
        manual.category = "Invalid"
        for text in ["", "  ", "0", "-1", "1.001", "1,23.4"] {
            manual.amount = text
            XCTAssertThrowsError(try model.saveEntry(manual, editing: nil, locale: locale))
        }
        try model.reload()
        XCTAssertEqual(model.entries.count, 6)
        XCTAssertEqual(model.balances, original)
        XCTAssertTrue(model.receipts.isEmpty)
        XCTAssertFalse(model.categories.contains { $0.name == "Invalid" })
        transfer.payer = nil; transfer.fee = 0.01; transfer.requestKey = UUID().uuidString
        _ = try await transfer.perform()
        do { _ = try await transfer.perform(); XCTFail("Duplicate transfer") }
        catch QuickEntryError.duplicate {}
        try model.reload()
        XCTAssertEqual(model.entries.count, 7)
        XCTAssertEqual(model.receipts.count, 1)
        XCTAssertEqual(model.balances[cny.id], Decimal(string: "77.64", locale: locale))
        XCTAssertEqual(model.balances[jpy.id], 291)
        let flows = try model.dashboardLedger.report(.init()).currencyFlows
        XCTAssertEqual(flows["CNY"]?.expense, Decimal(string: "12.35", locale: locale))
        XCTAssertEqual(flows["JPY"]?.expense, 10)

        // Exercise the same numeric transport for principal, arrival and fee.
        let usd = ShortcutWallet(try XCTUnwrap(model.wallets.first { $0.code == "USD" }))
        let paid = QuickLedgerIntent()
        paid.kind = .transfer; paid.wallet = usd; paid.destination = cny
        paid.amount = Double(456) * 0.01
        paid.received = Double(1899) * 0.01
        paid.fee = Double(29) / 10 / 10
        _ = try await paid.perform()
        try model.reload()
        XCTAssertEqual(model.balances[usd.id], Decimal(string: "82.81", locale: locale))
        XCTAssertEqual(model.balances[cny.id], Decimal(string: "96.63", locale: locale))
        let report = try model.dashboardLedger.report(.init())
        XCTAssertEqual(report.currencyFlows["USD"]?.expense, Decimal(string: "12.63", locale: locale))
        XCTAssertEqual(report.currencyFlows["CNY"]?.expense, Decimal(string: "12.35", locale: locale))
    }

    @MainActor func testShortcutActionsUseTheSameLedgerAndSurviveReopening() async throws {
        let directory = isolatedStoreDirectory()
        let url = directory.appendingPathComponent("shortcut-fixture.store")
        let request = UUID()
        let previous = PlanRefresh.shared
        defer { PlanRefresh.shared = previous }
        do {
            let store = try LocalStore.open(at: url)
            let model = try LedgerViewModel(context: store.mainContext)
            PlanRefresh.shared = model
            var w = WalletDraft(base: "USD"); w.name = "Fixture"; w.opening = "100"
            try model.saveWallet(w, editing: nil, locale: locale)
            let src = ShortcutWallet(model.wallets[0])
            var jpy = WalletDraft(base: "JPY"); jpy.name = "Test target"
            try model.saveWallet(jpy, editing: nil, locale: locale)
            let target = ShortcutWallet(model.wallets[1])

            let expense = QuickExpenseIntent()
            expense.wallet = src; expense.amount = 3; expense.newCategory = "Lunch"
            expense.requestKey = request.uuidString
            _ = try await expense.perform()
            XCTAssertEqual(model.balances[src.id], 97)
            do { _ = try await expense.perform(); XCTFail("Replayed request") }
            catch QuickEntryError.duplicate { }
            let category = try XCTUnwrap(model.categories.first)

            w.name = "Renamed"
            try model.saveWallet(w, editing: model.wallets[0], locale: locale)
            let resolved = try await WalletQuery().entities(for: [src.id])
            XCTAssertEqual(resolved.first?.name, "Renamed")
            let categories = try await CategoryQuery().entities(for: [category.id.uuidString])
            XCTAssertEqual(categories.first?.name, "Lunch")
            let income = QuickLedgerIntent()
            income.kind = .income; income.wallet = src; income.amount = 5; income.newCategory = "Test income"
            _ = try await income.perform()
            XCTAssertEqual(model.balances[src.id], 102)

            let transfer = QuickLedgerIntent()
            transfer.kind = .transfer; transfer.wallet = src; transfer.destination = target
            transfer.amount = 10; transfer.received = 1500; transfer.fee = 1
            _ = try await transfer.perform()
            XCTAssertEqual(model.entries.count, 3); XCTAssertEqual(model.receipts.count, 1)
            XCTAssertEqual(model.balances[src.id], 91); XCTAssertEqual(model.balances[target.id], 1500)
            let totals = try model.dashboardLedger.report(.init(period: .all)).currencyFlows
            XCTAssertEqual(totals["USD"]?.income, 5); XCTAssertEqual(totals["USD"]?.expense, 4)
            PlanRefresh.shared = nil
        }
        let reopened = try LocalStore.open(at: url)
        let restored = try LedgerViewModel(context: reopened.mainContext)
        PlanRefresh.shared = restored
        XCTAssertEqual(restored.entries.count, 3)
        XCTAssertEqual(restored.balances[restored.wallets[0].id], 91)
        XCTAssertNotNil(restored.entriesByID[request])
        restored.prefer { $0.base = "USD" }
        let report = try restored.dashboardLedger.report(DashboardFilter(period: .all, origin: .shortcut))
        XCTAssertEqual(report.totals, ReportTotals(income: 5, expense: 4, transfer: 10, fees: 1, count: 3))
        let replay = QuickExpenseIntent()
        replay.amount = 3; replay.wallet = ShortcutWallet(restored.wallets[0])
        replay.newCategory = "Lunch"; replay.requestKey = request.uuidString
        do { _ = try await replay.perform(); XCTFail("Replayed after reopening") }
        catch QuickEntryError.duplicate { }
    }

    @MainActor func testShortcutRejectsInvalidStaleAndCancelledInputsBeforeWriting() async throws {
        let store = try LocalStore.open(inMemory: true)
        let model = try LedgerViewModel(context: store.mainContext)
        let previous = PlanRefresh.shared; PlanRefresh.shared = model
        defer { PlanRefresh.shared = previous }
        var w = WalletDraft(base: "JPY"); w.name = "Disposable"
        try model.saveWallet(w, editing: nil, locale: locale)
        let wallet = ShortcutWallet(model.wallets[0])
        let expense = QuickExpenseIntent()
        expense.wallet = wallet; expense.newCategory = "Sample"; expense.amount = 2.5
        do { _ = try await expense.perform(); XCTFail("Fractional JPY") }
        catch LedgerError.invalidAmount { }
        expense.amount = 2
        let cancelled = Task { @MainActor in try await expense.perform() }
        cancelled.cancel()
        do { _ = try await cancelled.value; XCTFail("Cancelled before commit") }
        catch is CancellationError { }
        var draft = EntryDraft(kind: .expense); draft.amount = "2"; draft.submissionID = UUID()
        let missing = ShortcutCategory(id: UUID().uuidString, name: "Removed", kind: .expense)
        XCTAssertThrowsError(try QuickLedger.commit(draft, source: wallet, category: missing, in: model))
        try model.deleteWallet(model.wallets[0])
        let wallets = try await WalletQuery().entities(for: [wallet.id])
        XCTAssertTrue(wallets.isEmpty)
        XCTAssertThrowsError(try QuickLedger.commit(draft, source: wallet, category: .new(.expense), in: model))
        XCTAssertTrue(model.entries.isEmpty && model.categories.isEmpty && model.receipts.isEmpty)
    }

    @MainActor func testDiskMigrationFromV1PreservesUUIDAndBalances() throws {
        let directory = isolatedStoreDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("fixture.store")
        let id: UUID
        do {
            let schema = Schema(versionedSchema: WalletSchemaV1.self)
            let config = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            let old = try ModelContainer(for: schema, configurations: [config])
            let wallet = Wallet(name: "Migration fixture", code: "USD", rank: 0)
            wallet.openingText = "100"; id = wallet.id
            // Register each V1 fixture once before assigning the inverse relationship on iOS 17.
            old.mainContext.insert(wallet)
            let entry = Transaction()
            old.mainContext.insert(entry)
            entry.wallet = wallet; entry.code = "USD"; entry.amountText = "26.42"
            try old.mainContext.save()
        }
        #if !WW_RESCUE
        let vault = BackupFiles(support: directory)
        try BackupMigration.protect(url, files: vault)
        let item = try XCTUnwrap(vault.list().first)
        let archive = try BackupCodec.decode(BackupCodec.read(item.id))
        XCTAssertEqual(archive.model, 1)
        let recovered = try LocalStore.open(inMemory: true)
        try archive.install(into: recovered.mainContext)
        let checked = try LedgerViewModel(context: recovered.mainContext)
        XCTAssertEqual(checked.entries.count, 1)
        #endif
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
        XCTAssertEqual(try model.dashboardLedger.report(DashboardFilter(period: .all, origin: .recurring)).totals,
                       ReportTotals(expense: 2, transfer: 10, fees: 2, count: 2))
        XCTAssertEqual(model.balances[source.id], 0); XCTAssertEqual(model.balances[target.id], 10)
        let pending = try XCTUnwrap(model.occurrences.last)
        XCTAssertEqual(pending.problem, LedgerError.funds.rawValue)
        let totals = try model.dashboardLedger.report(.init(period: .all)).currencyFlows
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
        let totals = try model.dashboardLedger.report(.init(period: .all)).currencyFlows["CNY"]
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
        model.prefer { $0.base = "EUR" }
        let summary = try model.dashboardLedger.report(DashboardFilter(period: .all))
        XCTAssertEqual(summary.totals.transfer, 8)
        XCTAssertEqual(summary.totals.missing, 1)
        XCTAssertEqual(summary.totals.expense, 0)
        XCTAssertEqual(summary.rows.filter { $0.category == .fee }.count, 1)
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

    func testDailySourcesRejectInvalidRowsAndNeverMixDays() throws {
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-13T12:00:00Z"))
        let json = """
        [{"base":"USD","quote":"CNY","date":"2026-12-13","rate":7.123456789012345},
         {"base":"USD","quote":"TWD","date":"2026-12-12","rate":32},
         {"base":"USD","quote":"HKD","date":"2026-12-14","rate":7},
         {"base":"USD","quote":"MOP","date":"2026-12-13","rate":0},
         {"base":"USD","quote":"EGP","date":"2026-12-13","rate":-2},
         {"base":"USD","quote":"XAU","date":"2026-12-13","rate":9},
         {"base":"USD","quote":"BTC","date":"2026-12-13","rate":9}]
        """
        let quotes = try FrankfurterProvider.decode(Data(json.utf8), at: now)
        XCTAssertEqual(quotes.count, 2)
        XCTAssertNil(quotes.first?.values["VED"])
        let bolivar = #"[{"base":"USD","quote":"VES","date":"2026-12-11","rate":123}]"#
        let ves = try FrankfurterProvider.decode(Data(bolivar.utf8), at: now)
        XCTAssertEqual(ves.first?.table.convert(2, from: "USD", to: "VED"), 246)
        XCTAssertEqual(quotes[0].values, ["CNY": try XCTUnwrap(Decimal(string: "7.123456789012345"))])
        XCTAssertFalse(quotes.contains { $0.table.rate(from: "TWD", to: "CNY") != nil })
        XCTAssertThrowsError(try FrankfurterProvider.decode(Data(json.replacingOccurrences(of: "USD", with: "EUR").utf8), at: now))
        let backup = #"{"date":"2026-12-11","usd":{"usd":1,"twd":32,"cny":7,"btc":1,"xag":5,"syp":9999,"kpw":900}}"#
        let valid = try ExchangeAPIProvider.decode(Data(backup.utf8), at: now)
        XCTAssertEqual(valid.first?.values, ["CNY": 7, "TWD": 32])
        for day in ["2026-02-30", "2026-12-14", "2026-12-01", "bad"] {
            let invalid = backup.replacingOccurrences(of: "2026-12-11", with: day)
            XCTAssertThrowsError(try ExchangeAPIProvider.decode(Data(invalid.utf8), at: now))
        }
    }

    @MainActor func testFallbackCachePortfolioAndRefreshFeedback() async throws {
        let today = Quotation.utcFormatter().string(from: .now)
        let partial = Quotation(provider: FrankfurterProvider.name, base: "USD", quotedDay: today, values: ["CNY": 8])
        let backup = Quotation(provider: ExchangeAPIProvider.name, base: "USD", quotedDay: today, values: ["CNY": 7, "TWD": 32])
        let pair = CurrencyPair(from: "TWD", to: "CNY")
        let store = try LocalStore.open(inMemory: true)
        let service = ExchangeRateService(provider: FixedQuotes(values: [partial]), fallback: FixedQuotes(values: [backup]))
        let model = try LedgerViewModel(context: store.mainContext, service: service)
        var wallet = WalletDraft(base: "TWD")
        wallet.name = "Test"; wallet.opening = "320"
        try model.saveWallet(wallet, editing: nil, locale: locale)
        await model.refresh(pairs: [pair])
        XCTAssertEqual(model.notice, "Rates updated")
        XCTAssertEqual(model.quote(for: pair)?.provider, backup.provider)
        XCTAssertEqual(model.fx("TWD", "CNY", at: .now), Decimal(7) / 32)
        XCTAssertEqual(model.fx("USD", "CNY", at: .now), 8)
        XCTAssertEqual(Portfolio(model: model).total, 70)
        await model.refresh(pairs: [pair])
        XCTAssertEqual(model.notice, "No new rates")
        let reopened = try LedgerViewModel(context: ModelContext(store), service: ExchangeRateService(provider: FixedQuotes(values: [partial])))
        await reopened.refresh(pairs: [pair])
        XCTAssertTrue(reopened.refreshFailed)
        XCTAssertNil(reopened.notice)
        XCTAssertTrue(reopened.showingCache(for: pair))
        XCTAssertEqual(reopened.quote(for: pair), backup)
        XCTAssertEqual(Portfolio(model: reopened).total, 70)
        let failed = ExchangeRateService(provider: StubProvider(succeed: false), fallback: FixedQuotes(values: [backup]))
        let recovered = try await failed.refresh()
        XCTAssertEqual(recovered, [backup])
    }

    @MainActor func testAutomaticReuseAndConfirmedTransferSurviveRepricing() async throws {
        let store = try LocalStore.open(inMemory: true)
        let provider = ChangingQuotes()
        let service = ExchangeRateService(provider: provider)
        let model = try LedgerViewModel(context: store.mainContext, service: service)
        for code in ["TWD", "CNY"] {
            var draft = WalletDraft(base: code)
            draft.name = code; draft.opening = "320"
            try model.saveWallet(draft, editing: nil, locale: locale)
        }
        let pair = CurrencyPair(from: "TWD", to: "CNY")
        await model.refreshIfNeeded([pair])
        await model.refreshIfNeeded([CurrencyPair(from: "CNY", to: "TWD")])
        let calls = await provider.calls
        XCTAssertEqual(calls, 1)
        var draft = EntryDraft(kind: .transfer, wallet: model.wallets[0].id)
        draft.target = model.wallets[1].id; draft.amount = "32"; draft.received = "6"; draft.fee = "0"
        try model.saveEntry(draft, editing: nil, locale: locale)
        let entry = try XCTUnwrap(model.entries.first)
        XCTAssertEqual(model.receipts[entry.id]?.quote?.referenceRate, Decimal(7) / 32)
        await model.refresh(pairs: [pair])
        XCTAssertEqual(model.fx("TWD", "CNY", at: .now), Decimal(8) / 32)
        let reopened = try LedgerViewModel(context: ModelContext(store), service: service)
        let saved = try XCTUnwrap(reopened.entries.first)
        XCTAssertEqual(saved.amountText, "32")
        XCTAssertEqual(saved.receivedText, "6")
        XCTAssertEqual(reopened.receipts[saved.id]?.quote?.rate, Decimal(6) / 32)
        XCTAssertEqual(reopened.receipts[saved.id]?.quote?.referenceRate, Decimal(7) / 32)
        XCTAssertEqual(reopened.fx("TWD", "CNY", at: .now), Decimal(8) / 32)
    }

    func testEveryCurrencyInBothDirections() throws {
        var values: [String: Decimal] = [:]
        for (index, currency) in Currency.all.enumerated() { values[currency.code] = Decimal(index + 2) }
        values["USD"] = 1
        let quote = Quotation(provider: "Fixture", base: "USD", quotedDay: "2026-12-11", values: values)
        let table = quote.table
        XCTAssertEqual(quote.codes.count, 155)
        for (source, amount) in values {
            for (target, expected) in values {
                XCTAssertEqual(table.convert(amount, from: source, to: target), expected, "\(source) → \(target)")
                XCTAssertEqual(table.rate(from: source, to: target), expected / amount)
            }
        }
        XCTAssertNil(table.convert(1, from: "BTC", to: "CNY"))
        XCTAssertNil(table.convert(1, from: "USD", to: "XAU"))
    }

    @MainActor func testRateCacheSurvivesFailedRefreshAndClears() async throws {
        let store = try LocalStore.open(inMemory: true)
        let success = ExchangeRateService(provider: StubProvider(succeed: true))
        let first = try LedgerViewModel(context: ModelContext(store), service: success)
        await first.refresh()
        let second = try LedgerViewModel(context: ModelContext(store), service: ExchangeRateService(provider: StubProvider(succeed: false)))
        XCTAssertEqual(second.quotations.first?.table.rate(from: "EUR", to: "CNY"), 8)
        await second.refresh()
        XCTAssertTrue(second.refreshFailed)
        XCTAssertEqual(second.quotations.first?.table.rate(from: "EUR", to: "CNY"), 8)
        XCTAssertFalse(try XCTUnwrap(second.quotations.first).usableForValuation(at: Date(timeIntervalSince1970: 2_000_000_000)))
        try second.clear()
        XCTAssertNil(try LedgerViewModel(context: ModelContext(store)).quotations.first)
    }
}

private actor ChangingQuotes: ExchangeRateProvider {
    private(set) var calls = 0
    func latest() async throws -> [Quotation] {
        calls += 1
        return [Quotation(provider: "Fixture", base: "USD", quotedDay: Quotation.utcFormatter().string(from: .now),
                          values: ["TWD": 32, "CNY": calls == 1 ? 7 : 8])]
    }
}

private struct FixedQuotes: ExchangeRateProvider {
    let values: [Quotation]
    func latest() async throws -> [Quotation] { values }
}

private struct StubProvider: ExchangeRateProvider {
    let succeed: Bool
    func latest() async throws -> [Quotation] {
        guard succeed else { throw LedgerError.rate }
        return [Quotation(provider: "Test", base: "EUR", quotedDay: "2020-01-02", values: ["CNY": 8])]
    }
}
