import XCTest

final class WalletUITests: XCTestCase {
    func testFourTabsAndFirstWallet() {
        let app = XCUIApplication()
        app.launchArguments = ["-WorldWalletUITests", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Create your first wallet"].waitForExistence(timeout: 8))
        app.buttons["Add wallet"].firstMatch.tap()
        let name = app.textFields["Wallet name"]
        XCTAssertTrue(name.waitForExistence(timeout: 3))
        name.tap()
        name.typeText("Test cash")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Test cash"].waitForExistence(timeout: 3))
        for title in ["Exchange", "Transactions", "Settings", "Wallet"] {
            app.tabBars.buttons[title].tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 3))
        }
    }
}
