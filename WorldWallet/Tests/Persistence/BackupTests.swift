#if !WW_RESCUE
import XCTest
import SwiftData
@testable import WorldWallet

final class BackupTests: XCTestCase {
    @MainActor private func fixture() throws -> LedgerViewModel {
        let container = try LocalStore.open(at: isolatedStoreDirectory().appendingPathComponent("fixture.store"))
        let model = try LedgerViewModel(context: container.mainContext)
        for (name, currency, opening) in [("Bank","USD","53.01"),("Trip","JPY","0"),("Fees","CNY","20.91")] {
            var draft = WalletDraft(base: currency)
            draft.name = name; draft.opening = opening
            try model.saveWallet(draft, editing: nil, locale: AmountFormatter.posix, eligibility: .ordinary)
        }
        var draft = EntryDraft(kind: .transfer, wallet: model.wallets[0].id)
        draft.amount = "11.07"; draft.target = model.wallets[1].id; draft.received = "1750"
        draft.feePayer = model.wallets[2].id; draft.fee = "0.13"; draft.feeExchangeRate = "7.15"
        try model.saveEntry(draft, editing: nil, locale: AmountFormatter.posix)
        var quick = EntryDraft(kind: .expense)
        quick.submissionID = UUID(); quick.amount = "0.03"; quick.category = "Tea"
        try QuickLedger.commit(quick, source: ShortcutWallet(model.wallets[0]), category: .new(.expense),
                               in: model, locale: AmountFormatter.posix)
        try model.remember("1+2", result: "3")
        try model.storeRule(FeeRule(platform: "Example", source: "Fixture", conditions: "Local"))
        model.prefer { $0.base = "JPY"; $0.hidden = true; $0.favorites = ["JPY", "CNY"] }
        let snap = ExchangeRateSnapshot(provider: "Test", base: "USD", day: "2026-08-20")
        let rate = ExchangeRate(code: "JPY", rate: Decimal(15023)/100)
        model.context.insert(snap); model.context.insert(rate); rate.snapshot = snap
        try model.persist()
        return model
    }

    @MainActor func testPortableEncryptedRoundTripAndEmergencyColdOpen() async throws {
        let model = try fixture()
        let archive = try LedgerArchive(model.context, preferred: model.wallets[0].id)
        let phrase = UUID().uuidString + " 测试"
        let file = try BackupCodec.export(archive, phrase: phrase)
        defer { try? FileManager.default.removeItem(at: file) }
        let data = try BackupCodec.imported(file)
        XCTAssertNotEqual(try BackupCodec.seal(archive, phrase: phrase), data)
        XCTAssertThrowsError(try BackupCodec.open(data, phrase: UUID().uuidString))
        var tampered = data; tampered[tampered.count - 1] ^= 1
        XCTAssertThrowsError(try BackupCodec.open(tampered, phrase: phrase))
        XCTAssertThrowsError(try BackupCodec.open(Data(data.prefix(51)), phrase: phrase))
        let decoded = try BackupCodec.open(data, phrase: phrase)
        XCTAssertEqual(decoded, archive)
        let root = isolatedStoreDirectory()
        let defaults = try XCTUnwrap(UserDefaults(suiteName: UUID().uuidString))
        let choice = LocalStore.PrivateLedger(support: root, defaults: defaults)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let damaged = root.appendingPathComponent("WorldWallet.active")
        try Data("broken".utf8).write(to: damaged)
        XCTAssertThrowsError(try choice.selected())
        let target = try await choice.stage(decoded)
        XCTAssertEqual(try BackupCodec.read(file), data)
        XCTAssertThrowsError(try choice.selected()) // interrupted before publication
        _ = try choice.activate(target, expected: decoded)
        let selected = try XCTUnwrap(choice.selected())
        let second = try await choice.stage(decoded)
        XCTAssertThrowsError(try choice.activate(second, expected: decoded) { throw BackupError.invalid })
        XCTAssertEqual(try choice.selected(), selected)
        let again = try choice.activate(second, expected: decoded)
        XCTAssertEqual(again.entries.count, 3)
        let url = try XCTUnwrap(choice.selected())
        let reopened = try LocalStore.open(at: url)
        let after = try LedgerViewModel(context: reopened.mainContext)
        XCTAssertEqual(after.balances, model.balances)
        XCTAssertEqual(after.balances[model.wallets[0].id], Decimal(string: "41.91"))
        XCTAssertEqual(after.balances[model.wallets[1].id], 1750)
        XCTAssertEqual(after.balances[model.wallets[2].id], Decimal(string: "20.78"))
        XCTAssertEqual(try Data(contentsOf: damaged), Data("broken".utf8))
        XCTAssertEqual(defaults.string(forKey: QuickLedger.preferenceKey), archive.preferred?.uuidString)
        let shortcut = try XCTUnwrap(archive.origins.first { $0.origin == RecordOrigin.shortcut.rawValue })
        var duplicate = EntryDraft(kind: .expense)
        duplicate.submissionID = shortcut.entryID; duplicate.amount = "0.03"; duplicate.category = "Tea"
        XCTAssertThrowsError(try QuickLedger.commit(duplicate, source: ShortcutWallet(after.wallets[0]),
                                                    category: .new(.expense), in: after))
        XCTAssertEqual(try LedgerArchive(after.context, preferred: archive.preferred, created: archive.created), archive)
    }

    @MainActor func testRetentionStagingCorruptionAndPausedWrites() throws {
        let model = try fixture()
        let archive = try LedgerArchive(model.context, preferred: nil)
        let files = BackupFiles(support: isolatedStoreDirectory())
        let pinned = try files.save(archive, safety: true)
        let partial = files.directory.appendingPathComponent("unfinished.partial")
        try Data("partial".utf8).write(to: partial)
        for _ in 0..<5 { try files.save(archive, safety: false, keep: 2) }
        XCTAssertEqual(try files.list().count, 3)
        XCTAssertEqual(try BackupCodec.decode(BackupCodec.read(pinned)), archive)
        var invalid = try BackupCodec.read(pinned); invalid[45] ^= 1
        XCTAssertThrowsError(try BackupCodec.decode(invalid))
        XCTAssertThrowsError(try BackupFiles.checkSpace(100, available: 90))
        model.writesPaused = true
        XCTAssertThrowsError(try model.remember("3+2", result: "5"))
        model.writesPaused = false
        XCTAssertEqual(try LedgerArchive(model.context, preferred: nil, created: archive.created), archive)
        let receipt = try XCTUnwrap(model.receipts.values.first)
        receipt.chargeID = UUID()
        XCTAssertThrowsError(try LedgerArchive(model.context, preferred: nil))
        model.context.rollback()
        let empty = try LocalStore.open(inMemory: true)
        _ = try LedgerViewModel(context: empty.mainContext)
        XCTAssertThrowsError(try LedgerArchive(empty.mainContext, preferred: nil))
        XCTAssertEqual(try files.list().count, 3)
        try files.delete(try XCTUnwrap(files.list().first))
        XCTAssertEqual(try files.list().count, 2)
    }

    @MainActor func testRecurringPendingAndBookedRoundTrip() async throws {
        let source = try LocalStore.open(inMemory: true)
        let model = try LedgerViewModel(context: source.mainContext)
        for (name, amount) in [("Alipay", "12"), ("ETF", "0")] {
            var w = WalletDraft(); w.name = name; w.opening = amount
            try model.saveWallet(w, editing: nil, locale: AmountFormatter.posix)
        }
        let target = model.wallets[1]
        var terms = RecurringInvestmentService.defaults(target, model: model)
        terms.amount = "5"; terms.fee = "1"; terms.schedule.zone = "UTC"
        terms.schedule.start = Date(timeIntervalSince1970: 1795651200)
        let now = terms.schedule.start.addingTimeInterval(172801)
        try RecurringInvestmentService.save(terms, enabled: true, wallet: target, model: model, now: now)
        try await RecurringInvestmentService.process(model, now: now)
        let value = try LedgerArchive(model.context, preferred: nil)
        let destination = try LocalStore.open(inMemory: true)
        try BackupCodec.decode(BackupCodec.encode(value)).install(into: destination.mainContext)
        let after = try LedgerViewModel(context: destination.mainContext)
        try await RecurringInvestmentService.process(after, now: now)
        XCTAssertEqual(after.balances, model.balances)
        XCTAssertEqual(after.occurrences.count, 3)
        XCTAssertEqual(after.occurrences.last?.problem, LedgerError.funds.rawValue)
        XCTAssertEqual(after.entries.count, 2)
    }

    @MainActor func testLargeLedgerSnapshotAndRestore() async throws {
        let model = try fixture()
        let account = model.wallets[0]
        for _ in 0..<5000 {
            let entry = Transaction()
            model.context.insert(entry)
            entry.wallet = account; entry.code = account.code; entry.amountText = "0.01"
        }
        try model.persist(); try model.reload()
        let start = Date()
        let value = try await model.snapshot()
        let files = BackupFiles(support: isolatedStoreDirectory())
        let url = try files.save(value, safety: false)
        let decoded = try BackupCodec.decode(BackupCodec.read(url))
        let destination = try LocalStore.open(inMemory: true)
        try decoded.install(into: destination.mainContext)
        let after = try LedgerViewModel(context: destination.mainContext)
        XCTAssertEqual(after.balances, model.balances)
        XCTAssertEqual(after.entries.count, 5003)
        print("Synthetic 5003-row snapshot and restore seconds:", Date().timeIntervalSince(start))
    }
}
#endif
