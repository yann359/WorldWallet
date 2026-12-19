import XCTest
#if canImport(AppIntentsTesting)
import AppIntentsTesting
#endif

final class WalletUITests: XCTestCase {
    @MainActor func testPrivateLedgerIsOptInAndSurvivesColdLaunch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["WW_TEST_PRIVATE_LEDGER"] = UUID().uuidString
        app.launch()
        let start = app.buttons["ledger.private.start"]
        let add = app.buttons["wallet.add.first"]
        XCTAssertTrue(start.waitForExistence(timeout: 12))
        XCTAssertFalse(add.exists)
        start.tap()
        app.alerts.buttons["Cancel"].tap()
        app.terminate()
        app.launch()
        XCTAssertTrue(start.waitForExistence(timeout: 12))
        XCTAssertFalse(add.exists)
        start.tap()
        app.alerts.buttons["Create and use new ledger"].tap()
        XCTAssertTrue(add.waitForExistence(timeout: 12))
        add.tap()
        app.textFields["Wallet name"].tap()
        app.textFields["Wallet name"].typeText("Private fixture")
        app.buttons["Save"].tap()
        let card = app.buttons["wallet.card.Private fixture"]
        XCTAssertTrue(card.waitForExistence(timeout: 6))
        app.terminate()
        app.launch()
        XCTAssertTrue(card.waitForExistence(timeout: 12))
        XCTAssertFalse(start.exists)
    }

    @MainActor func testBackupEmergencyRestoreAndRelaunch() throws {
        let app = XCUIApplication()
        app.launchEnvironment["WW_TEST_PRIVATE_LEDGER"] = UUID().uuidString
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        func captureBackup(_ name: String) {
            let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            image.name = "ww-backup-" + name
            image.lifetime = .keepAlways
            add(image)
        }
        func tap(_ name: String) throws {
            let control = app.buttons[name].firstMatch
            if name == "backup.history" || name == "backup.restore" || name == "backup.now" {
                if !control.waitForExistence(timeout: 3) || !control.isHittable { app.swipeUp() }
            }
            guard control.waitForExistence(timeout: 12), control.isHittable else {
                XCTFail("Missing " + name + " in " + app.debugDescription)
                throw CocoaError(.fileNoSuchFile)
            }
            control.tap()
        }
        app.launch()
        try tap("ledger.private.start")
        app.alerts.buttons["Create and use new ledger"].tap()
        try tap("wallet.add.first")
        app.textFields["Wallet name"].tap()
        app.textFields["Wallet name"].typeText("Backup fixture")
        app.buttons["Save"].tap()
        let card = app.buttons["wallet.card.Backup fixture"]
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        tapTab("Settings", in: app)
        XCTAssertTrue(app.buttons["settings.backup"].waitForExistence(timeout: 6))
        captureBackup("settings")
        try tap("settings.backup")
        XCTAssertTrue(app.navigationBars["Backup & Restore"].waitForExistence(timeout: 8))
        let verified = app.descendants(matching: .any)["backup.verified"].firstMatch
        XCTAssertTrue(verified.waitForExistence(timeout: 15))
        captureBackup("home")
        try tap("backup.now")
        try tap("backup.history")
        XCTAssertTrue(app.buttons["backup.open"].firstMatch.waitForExistence(timeout: 8))
        app.terminate()
        app.launchArguments.append("-WWUnavailableFixture")
        app.launch()
        XCTAssertTrue(app.buttons["backup.emergency"].waitForExistence(timeout: 10))
        captureBackup("emergency")
        try tap("backup.emergency")
        try tap("backup.history")
        try tap("backup.open")
        try tap("backup.restore")
        app.alerts.buttons["Confirm restore"].tap()
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        app.terminate()
        app.launch()
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["backup.emergency"].exists)
    }

    #if canImport(AppIntentsTesting)
    @available(iOS 27.0, *)
    @MainActor func testSystemQuickExpensePostsToTheVisibleLedger() async throws {
        let app = XCUIApplication()
        app.launchArguments = ["-WorldWalletUITests", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let add = app.buttons["wallet.add.first"]
        XCTAssertTrue(add.waitForExistence(timeout: 12))
        add.tap()
        app.textFields["Wallet name"].tap()
        app.textFields["Wallet name"].typeText("Background fixture")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["wallet.card.Background fixture"].waitForExistence(timeout: 5))
        let definitions = IntentDefinitions(bundleIdentifier: "app.worldwallet.personal")
        let action = definitions.intents["QuickExpenseIntent"]
            .makeIntent(amount: 2.50, newCategory: "Background sample")
        // This simulator test checks system dispatch and posting. The signed-device checklist
        // separately verifies keeping the payment app in front when using the Action Button.
        _ = try await action.run()
        let kind = definitions.enums["QuickEntryKind"].makeCase("expense")
        let quick = definitions.intents["QuickLedgerIntent"]
            .makeIntent(kind: kind, amount: 18.99, newCategory: "Decimal sample")
        _ = try await quick.run()
        let legacy = definitions.intents["QuickExpenseIntent"]
            .makeIntent(amount: "12.34", newCategory: "Text variable")
        _ = try await legacy.run()
        tapTab("Transactions", in: app)
        XCTAssertTrue(app.buttons["statement.entry.Background sample"].waitForExistence(timeout: 8))
        let decimalEntry = app.buttons["statement.entry.Decimal sample"]
        XCTAssertTrue(decimalEntry.waitForExistence(timeout: 8))
        XCTAssertTrue(decimalEntry.label.contains("18.99"))
        let textEntry = app.buttons["statement.entry.Text variable"]
        XCTAssertTrue(textEntry.waitForExistence(timeout: 8))
        XCTAssertTrue(textEntry.label.contains("12.34"))
    }
    #endif

    func testReadOnlyReviewCannotPostOrReplaceTheLedger() {
        let app = XCUIApplication()
        app.launchArguments = ["-WorldWalletUITests", "-WorldWalletShowcase", "-WorldWalletReadOnlyFixture",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let review = app.buttons["Review saved entries"]
        XCTAssertTrue(review.waitForExistence(timeout: 12))
        XCTAssertFalse(app.buttons["wallet.add.first"].exists)
        review.tap()
        XCTAssertTrue(app.navigationBars["Read-only ledger"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.descendants(matching: .any)["review.account"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["ledger.add"].exists)
        XCTAssertFalse(app.buttons["wallet.add.first"].exists)
        app.buttons["Done"].tap()
        XCTAssertTrue(review.waitForExistence(timeout: 5))
    }

    func testCachedExchangePickerTypingAndSwap() {
        let app = XCUIApplication()
        app.launchArguments = ["-WorldWalletUITests", "-WorldWalletShowcase", "-WorldWalletFXTests",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.buttons["wallet.card.Everyday"].waitForExistence(timeout: 12))
        tapTab("Exchange", in: app)
        app.buttons["exchange.from"].tap()
        let twd = app.buttons["currency.TWD"].firstMatch
        XCTAssertTrue(twd.waitForExistence(timeout: 5))
        twd.tap()
        let input = app.textFields["exchange.source.amount"]
        let output = app.textFields["exchange.target.amount"]
        func checkValue(_ element: XCUIElement, _ expected: String) {
            let match = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", expected), object: element)
            XCTAssertEqual(XCTWaiter.wait(for: [match], timeout: 5), .completed)
            XCTAssertEqual(element.value as? String, expected)
        }
        checkValue(output, "0.24")
        input.tap()
        app.keyboards.firstMatch.keys["0"].tap()
        checkValue(output, "2.44")
        app.buttons["Swap currencies"].tap()
        checkValue(input, "10")
        checkValue(output, "40.97")
    }

    func testDashboardFirstLaunchAndStatement() {
        let app = XCUIApplication()
        app.launchArguments = ["-WorldWalletUITests", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.buttons["wallet.add.first"].waitForExistence(timeout: 12))
        tapTab("Settings", in: app)
        XCTAssertFalse(app.buttons["settings.dashboard"].exists)
        tapTab("Transactions", in: app)
        XCTAssertTrue(app.navigationBars["Transactions"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["No entries yet"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["dashboard.export"].exists)
        XCTAssertTrue(app.buttons["ledger.calculator"].isHittable)
        XCTAssertTrue(app.buttons["ledger.add"].isHittable)
        app.terminate()
        app.launchArguments.append("-WorldWalletShowcase")
        app.launch()
        XCTAssertTrue(app.buttons["wallet.card.Everyday"].waitForExistence(timeout: 12))
        tapTab("Transactions", in: app)
        XCTAssertTrue(app.buttons["statement.entry.Coffee & treats"].firstMatch.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["dashboard.List"].isSelected)
        XCTAssertTrue(app.buttons["dashboard.period"].waitForExistence(timeout: 6))
        app.buttons["dashboard.period"].tap()
        app.buttons["Today"].firstMatch.tap()
        let coffee = app.buttons["statement.entry.Coffee & treats"].firstMatch
        XCTAssertTrue(coffee.waitForExistence(timeout: 6))
        coffee.tap()
        XCTAssertTrue(app.navigationBars["Entry details"].waitForExistence(timeout: 5))
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.008, dy: 0.45))
        edge.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.45)))
        let table = app.buttons["dashboard.Table"]
        if !table.waitForExistence(timeout: 3) {
            app.navigationBars["Entry details"].buttons.matching(NSPredicate(format: "label != %@", "Edit")).firstMatch.tap()
        }
        XCTAssertTrue(table.waitForExistence(timeout: 5))
        table.tap()
        XCTAssertTrue(app.descendants(matching: .any)["statement.table"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["dashboard.filters"].tap()
        XCTAssertTrue(app.navigationBars["Filters"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        app.buttons["dashboard.export"].tap()
        let share = app.buttons["statement.share"]
        XCTAssertTrue(share.waitForExistence(timeout: 6))
        XCTAssertTrue(share.isHittable)
    }

    func testDashboardChartAndCategoryOpenMatchingRows() {
        let app = XCUIApplication()
        app.launchArguments = ["-WorldWalletUITests", "-WorldWalletShowcase", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.buttons["wallet.card.Everyday"].waitForExistence(timeout: 12))
        tapTab("Transactions", in: app)
        app.buttons["dashboard.Overview"].tap()
        let bucket = app.buttons["dashboard.bucket"]
        XCTAssertTrue(bucket.waitForExistence(timeout: 8))
        if !bucket.isHittable { app.swipeUp() }
        bucket.tap()
        let coffee = app.buttons["statement.entry.Coffee & treats"].firstMatch
        XCTAssertTrue(coffee.waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["statement.entry.Design project"].exists)
        app.buttons["dashboard.Overview"].tap()
        let categories = app.segmentedControls.buttons["Categories"].firstMatch
        XCTAssertTrue(categories.waitForExistence(timeout: 5))
        categories.tap()
        let ranked = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Coffee & treats")).firstMatch
        // The ranking uses a lazy stack below the ring. Reveal it before asserting existence.
        if !ranked.exists || !ranked.isHittable { app.swipeUp() }
        XCTAssertTrue(ranked.waitForExistence(timeout: 6))
        ranked.tap()
        XCTAssertTrue(coffee.waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["statement.entry.Groceries"].exists)
        app.buttons["dashboard.reset"].tap()
        app.buttons["dashboard.search"].tap()
        let search = app.textFields["Search entries"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("unmatchedzz")
        XCTAssertTrue(app.staticTexts["No matching entries"].waitForExistence(timeout: 6))
        app.buttons["dashboard.reset"].tap()
        XCTAssertTrue(coffee.waitForExistence(timeout: 6))
    }

    func testCalculatorStaysIndependentAndPrefillsWithoutPosting() {
        let app = XCUIApplication()
        app.launchArguments = ["-WorldWalletUITests","-AppleLanguages","(en)","-AppleLocale","en_US"]
        app.launch()
        let add = app.buttons["wallet.add.first"]; XCTAssertTrue(add.waitForExistence(timeout: 12)); add.tap()
        app.textFields["Wallet name"].tap(); app.textFields["Wallet name"].typeText("Calculator fixture")
        app.buttons["Save"].tap()
        tapTab("Transactions", in: app)
        app.buttons["ledger.calculator"].tap()
        for key in ["2","+","3","×","4","="] { app.buttons["calc." + key].tap() }
        XCTAssertEqual(app.staticTexts["calc.result"].label, "14")
        app.buttons["Use amount"].tap(); app.buttons["Expense"].tap()
        XCTAssertTrue(app.textFields["Amount"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["Amount"].value as? String, "14")
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.staticTexts["No entries yet"].exists)
    }

    func testOpeningBalanceDecimalKeypadAndSign() {
        let app = XCUIApplication()
        app.launchArguments = ["-WorldWalletUITests", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let add = app.buttons["wallet.add.first"]
        XCTAssertTrue(add.waitForExistence(timeout: 12))
        add.tap()
        let balance = app.textFields["Opening balance"]
        XCTAssertTrue(balance.waitForExistence(timeout: 5))
        balance.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.keys["."].waitForExistence(timeout: 5))
        XCTAssertGreaterThan(keyboard.keys["4"].frame.midY, keyboard.keys["1"].frame.midY)
        for (key, expected) in [(".", "0."), ("2", "0.2"), ("9", "0.29")] {
            keyboard.keys[key].tap()
            let updated = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", expected), object: balance)
            XCTAssertEqual(XCTWaiter.wait(for: [updated], timeout: 4), .completed)
        }
        XCTAssertEqual(balance.value as? String, "0.29")
        let sign = app.buttons["Toggle balance sign"]
        sign.tap()
        XCTAssertEqual(balance.value as? String, "-0.29")
        sign.tap()
        XCTAssertEqual(balance.value as? String, "0.29")
    }

    func testFourTabsAndFirstWallet() {
        let app = XCUIApplication()
        app.launchArguments = ["-WorldWalletUITests", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let addWallet = app.buttons["wallet.add.first"]
        guard addWallet.waitForExistence(timeout: 12) else {
            XCTFail("The empty wallet screen did not appear")
            return
        }
        addWallet.tap()
        let name = app.textFields["Wallet name"]
        XCTAssertTrue(name.waitForExistence(timeout: 3))
        name.tap()
        name.typeText("Test cash")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Test cash"].waitForExistence(timeout: 3))
        // Verify a real handoff to another foreground app. A cold relaunch would
        // lose this in-memory wallet, so its presence after activation proves continuity.
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.activate()
        XCTAssertTrue(settings.wait(for: .runningForeground, timeout: 12))
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 8))
        XCTAssertTrue(app.buttons["wallet.card.Test cash"].waitForExistence(timeout: 8))
        for title in ["Exchange", "Transactions", "Settings", "Wallet"] {
            tapTab(title, in: app)
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 3))
        }
    }
    private func tapTab(_ title: String, in app: XCUIApplication) {
        let legacy = app.tabBars.buttons[title]
        if legacy.exists { legacy.tap(); return }
        let control = app.descendants(matching: .any).matching(
            NSPredicate(format: "label == %@", title)
        ).allElementsBoundByIndex.first { $0.isHittable }
        guard let control else { XCTFail("Missing tab \(title): \(app.debugDescription)"); return }
        control.tap()
    }

}

/// Run explicitly on the macOS showcase workflow. Ordinary CI exercises WalletUITests only.
final class WalletShowcaseTests: XCTestCase {
    private var chinese = false
    private var app: XCUIApplication { XCUIApplication() }

    override func setUp() {
        continueAfterFailure = false
    }

    private var selectedScreens: Set<String>?

    func testSelectedScreens() throws {
        try requireShowcase()
        let raw = try XCTUnwrap(ProcessInfo.processInfo.environment["WW_SCREENS"])
        let ids = Set(raw.split(separator: ",").map(String.init))
        guard !ids.isEmpty else { return XCTFail("Missing screen IDs") }
        selectedScreens = ids
        try gallery(chinese: true, dark: false)
    }

    private func needs(_ ids: String...) -> Bool {
        guard let selectedScreens else { return true }
        return !selectedScreens.isDisjoint(with: ids)
    }

    func testEnglishLight() throws { try gallery(chinese: false, dark: false) }
    func testEnglishDark() throws { try gallery(chinese: false, dark: true) }
    func testChineseLight() throws { try gallery(chinese: true, dark: false) }
    func testChineseDark() throws { try gallery(chinese: true, dark: true) }

    private func launch(chinese: Bool, dark: Bool, seeded: Bool) -> XCUIApplication {
        self.chinese = chinese
        let application = app
        application.launchArguments = [
            "-WorldWalletUITests", "-AppleLanguages", chinese ? "(zh-Hans)" : "(en)",
            "-AppleLocale", chinese ? "zh_CN" : "en_US"
        ]
        if seeded { application.launchArguments.append("-WorldWalletShowcase") }
        application.launchEnvironment = [
            "WW_SHOWCASE_LANGUAGE": chinese ? "zh-CN" : "en-US",
            "WW_SHOWCASE_APPEARANCE": dark ? "dark" : "light"
        ]
        application.launch()
        return application
    }

    private func gallery(chinese: Bool, dark: Bool) throws {
        try requireShowcase()
        let prefix = "ww-\(chinese ? "zh-CN" : "en-US")-\(dark ? "dark" : "light")-"
        if needs("01") {
            let empty = launch(chinese: chinese, dark: dark, seeded: false)
            wait(empty.buttons["wallet.add.first"])
            capture(prefix, "01-first-launch")
            empty.terminate()
            if selectedScreens == Set(["01"]) { return }
        }

        let application = launch(chinese: chinese, dark: dark, seeded: true)
        let everyday = application.buttons["wallet.card.\(label("Everyday", "日常钱包"))"]
        wait(everyday)
        capture(prefix, "02-wallet-home")
        if needs("03") {
            tap(application.buttons["wallet.add.toolbar"])
            title(application, "Add wallet", "添加钱包")
            tap(application.textFields[label("Opening balance", "初始余额")])
            wait(application.keyboards.firstMatch)
            capture(prefix, "03-add-wallet")
            cancel(application)
        }
        if needs("04", "05") {
            tap(everyday)
            openWalletDetails(application)
            capture(prefix, "04-wallet-details")
            if needs("05") {
                tap(application.buttons["wallet.edit"])
                title(application, "Edit wallet", "编辑钱包")
                capture(prefix, "05-edit-wallet")
                cancel(application)
            }
            back(application, showing: application.buttons["wallet.add.toolbar"])
            tap(everyday)
        }
        if needs("06") {
            application.swipeUp(velocity: .slow)
            reveal(application.staticTexts["wallet.allocation"], in: application)
            capture(prefix, "06-asset-mix")
        }

        if needs("07", "08") {
            tab(application, "Exchange", "汇率")
            capture(prefix, "07-exchange")
            if needs("08") {
                tap(application.buttons["exchange.from"])
                title(application, "Choose currency", "选择货币")
                capture(prefix, "08-currency-picker")
                tap(application.navigationBars.buttons[label("Close", "关闭")])
            }
        }

        if needs("09", "10", "11", "12", "14", "18", "19") {
            tab(application, "Transactions", "账单")
            wait(application.buttons["statement.entry.\(label("Coffee & treats", "咖啡与点心"))"].firstMatch)
            capture(prefix, "09-cash-flow")
            if needs("14") {
                tap(application.buttons["ledger.calculator"])
                for key in ["2","5","×","4","="] { tap(application.buttons["calc." + key]) }
                wait(application.staticTexts["calc.result"])
                XCTAssertEqual(application.staticTexts["calc.result"].label, "100")
                capture(prefix, "14-calculator")
                tap(application.navigationBars.buttons[label("Close","关闭")])
            }
            if needs("10") {
                let entry = application.descendants(matching: .any)["statement.entry.\(label("Coffee & treats", "咖啡与点心"))"].firstMatch
                reveal(entry, in: application)
                tap(entry)
                title(application, "Entry details", "账单详情")
                capture(prefix, "10-entry-details")
                back(application, showing: application.buttons["ledger.add"])
            }
            if needs("11", "12") {
                tap(application.buttons["ledger.add"])
                title(application, "Add entry", "记一笔")
                capture(prefix, "11-expense")
                if needs("12") {
                    tap(application.segmentedControls.buttons[label("Income", "收入")])
                    capture(prefix, "12-income")
                }
                cancel(application)
            }
            if needs("18") {
                tap(application.buttons["dashboard.Overview"])
                wait(application.buttons["dashboard.bucket"])
                capture(prefix, "18-dashboard")
            }
            if needs("19") {
                tap(application.buttons["dashboard.Table"])
                wait(application.descendants(matching: .any)["statement.table"].firstMatch)
                capture(prefix, "19-statement")
            }
        }

        if needs("13", "15", "17") {
            tab(application, "Settings", "设置")
            capture(prefix, "13-settings")
            if needs("17") {
                tap(application.buttons["settings.shortcuts"])
                title(application, "Quick entry", "快捷记账")
                for name in [label("Add quick entry shortcut", "添加快捷记账指令"),
                             label("Add quick expense shortcut", "添加直接记支出指令"),
                             label("Copy shortcut link", "复制快捷指令链接")] {
                    let control = application.descendants(matching: .any).matching(identifier: name).firstMatch
                    XCTAssertTrue(control.waitForExistence(timeout: 3), "Missing shortcut control: \(name)")
                }
                capture(prefix, "17-quick-entry")
                back(application, showing: application.buttons["settings.shortcuts"])
            }
            if needs("15") {
                tap(application.buttons["settings.fees"])
                tap(application.buttons["tariff." + label("Sample platform","示例平台")].firstMatch)
                title(application, "Fee rule", "手续费规则")
                capture(prefix, "15-fee-rule")
                cancel(application)
            }
        }
        if needs("16") {
            try showPlan(application)
            capture(prefix, "16-recurring-plan")
        }
    }

    private func showPlan(_ application: XCUIApplication) throws {
        tab(application, "Wallet", "钱包")
        let card = application.buttons["wallet.card." + label("Index Fund","指数基金")]
        reveal(card, in: application); tap(card)
        reveal(application.buttons["wallet.details"], in: application)
        openWalletDetails(application)
        tap(application.buttons["wallet.edit"])
        let link = application.buttons["wallet.plan"]
        reveal(link, in: application); tap(link)
        title(application, "Recurring investment", "定投设置")
    }

    func testQuickPreview() throws { try movie(full: false) }
    func testFullPreview() throws { try movie(full: true) }

    private func movie(full: Bool) throws {
        try requireShowcase()
        let application = launch(chinese: false, dark: false, seeded: true)
        let everyday = application.buttons["wallet.card.Everyday"]
        wait(everyday)
        try signal("ready", awaiting: "recording")
        beat()
        tap(application.buttons["wallet.privacy"]); beat()
        tap(application.buttons["wallet.privacy"]); beat()
        tap(everyday); beat()
        openWalletDetails(application); beat()
        back(application, showing: application.buttons["wallet.add.toolbar"]); beat()
        tab(application, "Exchange", "汇率"); beat()
        tap(application.buttons["Swap currencies"]); beat()
        tap(application.buttons["exchange.from"]); beat()
        tap(application.buttons["currency.EUR"]); beat()
        tab(application, "Transactions", "账单")
        wait(application.buttons["statement.entry.Coffee & treats"].firstMatch); beat()
        tap(application.buttons["ledger.calculator"])
        for key in ["5","×","7","="] { tap(application.buttons["calc." + key]) }
        beat(); tap(application.navigationBars.buttons["Close"])
        if full {
            tap(application.buttons["dashboard.filters"])
            title(application, "Filters", "筛选"); beat()
            cancel(application)
            tap(application.buttons["ledger.add"]); beat()
            tap(application.segmentedControls.buttons["Income"])
            let category = application.textFields["Category name"]
            tap(category)
            category.typeText("Freelance")
            let amount = application.textFields["Amount"]
            tap(amount)
            amount.typeText("135")
            tap(application.navigationBars.buttons["Save"]); beat()
            XCTAssertFalse(application.navigationBars["Add entry"].exists, "The entry should have been saved")
            tab(application, "Wallet", "钱包"); beat()
            tap(application.buttons["wallet.add.toolbar"]); beat()
            let name = application.textFields["Wallet name"]
            tap(name)
            name.typeText("Weekend")
            tap(application.navigationBars.buttons["Save"]); beat()
            let created = application.buttons["wallet.card.Weekend"]
            reveal(created, in: application)
            tap(created); beat()
            reveal(application.buttons["wallet.details"], in: application)
            openWalletDetails(application); beat()
            reveal(application.buttons["wallet.delete"], in: application)
            tap(application.buttons["wallet.delete"]); beat()
            tap(application.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Delete wallet", "wallet.delete")).firstMatch)
            title(application, "Wallet", "钱包")
            beat()
        }
        tab(application, "Settings", "设置"); beat()
        if full {
            tab(application, "Transactions", "账单")
            tap(application.buttons["dashboard.Overview"])
            wait(application.buttons["dashboard.bucket"]); beat()
            tap(application.buttons["dashboard.List"]); beat()
            tap(application.buttons["dashboard.Table"]); beat()
            tab(application, "Settings", "设置")
            tap(application.buttons["settings.shortcuts"])
            title(application, "Quick entry", "快捷记账"); beat()
            back(application, showing: application.buttons["settings.shortcuts"])
            tap(application.buttons["settings.fees"])
            tap(application.buttons["tariff.Sample platform"])
            title(application, "Fee rule", "手续费规则"); beat()
            cancel(application)
            back(application, showing: application.descendants(matching: .any)["settings.appearance"].firstMatch)
        }
        tap(application.descendants(matching: .any)["settings.appearance"].firstMatch)
        tap(application.buttons["Dark"]); beat(1.2)
        if full { try showPlan(application); beat(); application.swipeUp(velocity: .slow); beat() }
        try signal("done", awaiting: "stopped")
    }

    private func requireShowcase() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["WORLD_WALLET_SHOWCASE"] == "1",
                          "Run the simulator showcase workflow to enable capture.")
    }

    private func signal(_ name: String, awaiting response: String) throws {
        let temp = FileManager.default.temporaryDirectory
        try Data().write(to: temp.appendingPathComponent("ww-\(name)"), options: .atomic)
        let deadline = Date().addingTimeInterval(45)
        while Date() < deadline {
            if FileManager.default.fileExists(atPath: temp.appendingPathComponent("ww-\(response)").path) { return }
            beat(0.2)
        }
        XCTFail("simctl recording handshake timed out at \(name)")
    }

    private func label(_ english: String, _ simplified: String) -> String { chinese ? simplified : english }

    private func wait(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        guard element.waitForExistence(timeout: 10) else {
            print(app.debugDescription)
            XCTFail("Missing element \(element)", file: file, line: line)
            return
        }
    }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        wait(element, file: file, line: line)
        element.tap()
    }

    private func reveal(_ element: XCUIElement, in application: XCUIApplication) {
        for _ in 0..<5 {
            if element.exists && element.isHittable { return }
            let start = application.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: 0.79))
            let end = application.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: 0.34))
            start.press(forDuration: 0.06, thenDragTo: end)
        }
        XCTAssertTrue(element.exists && element.isHittable, "Could not reveal \(element)")
    }

    private func title(_ application: XCUIApplication, _ english: String, _ simplified: String) {
        wait(application.navigationBars[label(english, simplified)])
    }

    private func tab(_ application: XCUIApplication, _ english: String, _ simplified: String) {
        tap(application.tabBars.buttons[label(english, simplified)])
        title(application, english, simplified)
    }

    private func cancel(_ application: XCUIApplication) {
        tap(application.navigationBars.buttons[label("Cancel", "取消")])
    }

    private func openWalletDetails(_ application: XCUIApplication) {
        let link = application.buttons["wallet.details"]
        wait(link)
        // The link's label and arrow are tappable, with flexible space between them.
        link.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.5)).tap()
        wait(application.buttons["wallet.edit"])
    }

    private func back(_ application: XCUIApplication, showing destination: XCUIElement) {
        let start = application.coordinate(withNormalizedOffset: CGVector(dx: 0.008, dy: 0.44))
        let end = application.coordinate(withNormalizedOffset: CGVector(dx: 0.78, dy: 0.44))
        start.press(forDuration: 0.04, thenDragTo: end)
        if !destination.waitForExistence(timeout: 2) {
            let back = application.navigationBars.firstMatch.buttons.matching(
                NSPredicate(format: "identifier != %@ AND label != %@", "wallet.edit", label("Edit", "编辑"))
            ).firstMatch
            tap(back)
        }
        wait(destination)
    }

    private func capture(_ prefix: String, _ screen: String) {
        guard needs(String(screen.prefix(2))) else { return }
        let file = prefix + screen
        beat(0.55)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = file
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func beat(_ seconds: TimeInterval = 0.65) {
        Thread.sleep(forTimeInterval: seconds)
    }
}
