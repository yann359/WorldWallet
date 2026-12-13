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

    func testCalculatorPrecedenceDecimalPercentAndRecovery() {
        func evaluate(_ keys: [String]) -> String {
            var engine = CalculatorEngine()
            keys.forEach { engine.press($0) }
            return engine.result
        }
        XCTAssertEqual(evaluate(["2","+","3","×","4","="]), "14")
        XCTAssertEqual(evaluate(["0",".","1","+","0",".","2","="]), "0.3")
        XCTAssertEqual(evaluate(["5","0","%","±","×","4","="]), "-2")
        XCTAssertEqual(evaluate(["8","+","×","2","⌫","3","=","÷","2","="]), "12")
        XCTAssertEqual(evaluate(["2","÷","0","="]), "—")
        XCTAssertEqual(evaluate(["2","÷","0","=","7",".",".","5","="]), "7.5")
    }

    func testRapidCalculatorInputPerformance() {
        measure {
            var engine = CalculatorEngine()
            for _ in 0..<100 { for key in ["1","+","2","×","3","=","AC"] { XCTAssertTrue(engine.press(key)) } }
            XCTAssertEqual(engine.result, "0")
        }
    }

    func testTariffPrecisionRulesAndUnknownAmounts() throws {
        var rule = FeeRule(platform: "Example", operation: .transfer, currency: "USD", fixed: 1, percent: 2,
                           tiers: [FeeTier(threshold: 100, percent: 1)], minimum: 2, maximum: 4,
                           source: "Fictional test statement", conditions: "Fixture")
        func quote(_ principal: Decimal, actual: Decimal? = nil) throws -> FeeQuote {
            try FeeCalculationService.quote(principal: principal, source: "USD", target: "JPY", rate: 150,
                feeCode: "USD", feeRate: 1, samePayer: true, mode: .included, actual: actual, rule: rule)
        }
        XCTAssertEqual(try quote(20).fee, 2)
        XCTAssertEqual(try quote(150).fee, Decimal(string: "2.5"))
        XCTAssertEqual(try quote(1000).fee, 4)
        XCTAssertEqual(try quote(150, actual: 1).received, 22350)
        XCTAssertEqual(try quote(150, actual: 0).sourceDebit, 150)
        XCTAssertThrowsError(try quote(1))
        rule.minimum = nil; rule.percent = Decimal(string: "0.5")!
        XCTAssertEqual(try quote(1 + Decimal(2)).fee, Decimal(string: "1.02"))
        rule.rounding = .down
        XCTAssertEqual(try quote(3).fee, Decimal(string: "1.01"))
        XCTAssertThrowsError(try FeeCalculationService.quote(principal: 10, source: "USD", target: "USD", rate: 1,
            feeCode: "USD", feeRate: 1, samePayer: true, mode: .extra, actual: nil, rule: nil))
    }

    func testTradingClosuresDSTAndMonthlyAnchor() throws {
        let ny = TradingMarket.newYork
        XCTAssertFalse(try ny.open(year: 2026, month: 11, day: 26, weekday: 5))
        XCTAssertTrue(try ny.open(year: 2026, month: 11, day: 27, weekday: 6))
        XCTAssertFalse(try TradingMarket.shanghai.open(year: 2026, month: 10, day: 5, weekday: 2))
        XCTAssertThrowsError(try TradingMarket.shanghai.open(year: 2027, month: 1, day: 4, weekday: 2))
        var schedule = InvestmentSchedule()
        schedule.frequency = .monthly; schedule.zone = "America/New_York"
        let cal = schedule.calendar
        schedule.start = try XCTUnwrap(cal.date(from: DateComponents(year: 2026, month: 1, day: 31, hour: 9)))
        let feb = schedule.following(schedule.start), mar = schedule.following(feb)
        XCTAssertEqual(cal.component(.day, from: feb), 28); XCTAssertEqual(cal.component(.day, from: mar), 31)
        schedule.frequency = .daily
        schedule.start = try XCTUnwrap(cal.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 2, minute: 30)))
        let gap = schedule.following(schedule.start)
        XCTAssertEqual(cal.component(.day, from: gap), 8)
        XCTAssertEqual(cal.component(.hour, from: schedule.following(gap)), 2)
        XCTAssertEqual(InvestmentClass.classify(type: "Cash", name: "纳斯达克基金"), .investment)
        XCTAssertEqual(InvestmentClass.classify(type: "Crypto platform", name: "ETF"), .crypto)
        XCTAssertNil(InvestmentClass.classify(type: "Payment platform", name: "支付宝"))
    }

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
        let ledger = DashboardLedger(entries: rows, names: [:], base: "CNY")
        let filter = DashboardFilter(period: .all, wallet: target, currency: "CNY", text: "trip")
        let result = try ledger.report(filter)
        XCTAssertEqual(result.rows.map(\.id), rows.map(\.id))
        XCTAssertEqual(result.currencyFlows, ["CNY": FlowTotals(income: 0, expense: 2)])
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now)!
        XCTAssertTrue(try ledger.report(.init(period: .custom, from: yesterday, through: yesterday)).rows.isEmpty)
    }
}
