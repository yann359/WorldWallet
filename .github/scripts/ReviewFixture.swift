// Appended only to the candidate XCTest target in a disposable simulator.
#if DEBUG && targetEnvironment(simulator)
extension UpgradeFixture {
    #if WW_RESCUE
    @MainActor func testIsolatedReview() async throws {
        let source = try LocalStore.reviewSource()
        let work = try LocalStore.checkedCopy(of: source)
        XCTAssertNotEqual(work.deletingLastPathComponent(), source.deletingLastPathComponent())
        let review = try LocalStore.reviewCopy(work)
        XCTAssertEqual(review.accounts.map { $0.balance }, [100, 15])
        XCTAssertEqual(review.rows.count, 4)
        let missing = isolatedStoreDirectory().appendingPathComponent("default.store")
        XCTAssertThrowsError(try LocalStore.checkedCopy(of: missing))
        XCTAssertFalse(FileManager.default.fileExists(atPath: missing.path))
        XCTAssertThrowsError(try LocalStore.open())
        XCTAssertThrowsError(try PlanRefresh.productionModel(retry: true, foreground: true))
        await PlanRefresh.run()
        do {
            _ = try await QuickExpenseIntent().perform()
            XCTFail("Recovery allowed an expense")
        } catch let issue as StartupIssue { XCTAssertEqual(issue.cause, .reviewOnly) }
        do {
            _ = try await QuickLedgerIntent().perform()
            XCTFail("Recovery allowed an entry")
        } catch let issue as StartupIssue { XCTAssertEqual(issue.cause, .reviewOnly) }
        XCTAssertNil(PlanRefresh.shared)
        let damaged = isolatedStoreDirectory().appendingPathComponent("default.store")
        try FileManager.default.createDirectory(at: damaged.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: source, to: damaged)
        try Data("incomplete".utf8).write(to: URL(fileURLWithPath: damaged.path + "-wal"), options: .withoutOverwriting)
        XCTAssertThrowsError(try LocalStore.checkedCopy(of: damaged)) {
            XCTAssertEqual(($0 as? StartupIssue)?.diagnostic, "WW-files-incomplete-wal")
        }
    }
    #endif

    @MainActor func testReview() async throws {
        let expected = "WW-rules-integrity-decode"
        XCTAssertThrowsError(try PlanRefresh.productionModel()) {
            XCTAssertEqual(($0 as? StartupIssue)?.diagnostic, expected)
        }
        let saved = try XCTUnwrap(PlanRefresh.review)
        XCTAssertEqual(saved.accounts.map { $0.balance }, [100, 15])
        XCTAssertEqual(saved.rows.count, 4)
        XCTAssertNil(PlanRefresh.shared)
        await PlanRefresh.run()
        do {
            _ = try await QuickExpenseIntent().perform()
            XCTFail("Quick expense accessed a writable model")
        } catch let issue as StartupIssue { XCTAssertEqual(issue.diagnostic, expected) }
        do {
            _ = try await QuickLedgerIntent().perform()
            XCTFail("Quick entry accessed a writable model")
        } catch let issue as StartupIssue { XCTAssertEqual(issue.diagnostic, expected) }
        do {
            _ = try await WalletQuery().suggestedEntities()
            XCTFail("Wallet query bypassed startup failure")
        } catch let issue as StartupIssue { XCTAssertEqual(issue.diagnostic, expected) }
        do {
            _ = try await CategoryQuery().suggestedEntities()
            XCTFail("Category query bypassed startup failure")
        } catch let issue as StartupIssue { XCTAssertEqual(issue.diagnostic, expected) }
        try await Task.sleep(nanoseconds: 2_000_000_000)
        XCTAssertEqual(PlanRefresh.review?.id, saved.id)
        XCTAssertNil(PlanRefresh.shared)
        XCTAssertThrowsError(try PlanRefresh.productionModel(retry: true)) {
            XCTAssertEqual(($0 as? StartupIssue)?.diagnostic, expected)
        }
        XCTAssertNil(PlanRefresh.shared)
        XCTAssertEqual(PlanRefresh.review?.rows.count, 4)
    }
}
#endif
