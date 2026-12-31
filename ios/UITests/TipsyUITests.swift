import XCTest

final class TipsyUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(_ args: String...) {
        app.launchArguments = args
        app.launch()
    }
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
    private func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let b = app.buttons[label].firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 8), "No button “\(label)”", file: file, line: line)
        b.tap()
    }
    private func see(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        let match = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue(match.waitForExistence(timeout: 8), "Didn’t find “\(text)”", file: file, line: line)
    }
    private func type(_ digits: String) { for d in digits { tap(d == "." ? "Decimal point" : String(d)) } }

    /// First launch to a finished shift, then a relaunch to prove it was saved.
    func testFirstShiftEndToEnd() {
        launch("-reset")
        see("Know what")
        shot("01-welcome")
        tap("Get started")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Blue Door")
        shot("02-workplace")
        tap("Continue")

        shot("03-tonight-empty")
        tap("Start shift")
        see("Blue Door")
        tap("Log a tip")
        tap("Card")
        type("42.50")
        shot("04-log-tip")
        app.buttons["add-tip"].tap()
        see("$42.50")
        tap("+$20")
        see("$62.50")
        shot("05-running-shift")

        tap("Finish shift")
        XCTAssertTrue(app.buttons["save-shift"].waitForExistence(timeout: 5))
        tap("Tip-out, $0")
        type("12.50")
        tap("Done")
        shot("06-finish")
        app.buttons["save-shift"].tap()
        see("You take home")
        sleep(1)
        see("$50")
        shot("07-summary")
        tap("Done")

        app.terminate()
        launch()
        see("Made $62.50, tipped out $12.50")
        app.tabBars.buttons["Shifts"].tap()
        see("Blue Door")
        shot("08-shifts-one")
    }

    func testPaycheckFindsMissingMoney() {
        launch("-demo")
        app.tabBars.buttons["More"].tap()
        shot("20-more")
        tap("Paycheck check, Compare your pay stub with your tips")
        see("$86.40 may be missing")
        shot("21-paychecks")
        tap("Check a paycheck")
        see("Your stub should show")
        shot("22-paycheck-new")
        tap("Enter tips on your pay stub")
        type("100")
        tap("Done")
        see("Your paycheck looks short")
        shot("23-paycheck-result")
        tap("Save")
        XCTAssertTrue(app.staticTexts["Possibly missing in total"].waitForExistence(timeout: 5) || app.otherElements["Possibly missing in total"].exists)
    }

    func testTipPoolSplits() {
        launch("-demo")
        tap("Split tips")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Total to split'")).firstMatch.tap()
        type("100")
        tap("Done")
        tap("Add a person")
        see("$33.34")
        shot("30-pool-equal")
        tap("By hours")
        see("Hours")
        shot("31-pool-hours")
    }

    func testScreens() {
        launch("-demo")
        see("Take-home tonight")
        shot("10-tonight")
        app.swipeUp()
        shot("11-tonight-lower")
        app.tabBars.buttons["Shifts"].tap()
        shot("12-shifts-week")
        tap("Month")
        shot("13-shifts-month")
        tap("Earlier")
        app.swipeUp()
        shot("14-shifts-list")
        app.tabBars.buttons["Taxes"].tap()
        shot("15-taxes")
        tap("Tax settings")
        see("Income tax rate")
        shot("16-tax-settings")
        tap("Close")
        app.tabBars.buttons["More"].tap()
        for (row, name) in [("Workplaces", "17-workplaces"), ("Preferences", "18-preferences"), ("Backup and sync", "19-backup")] {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", row)).firstMatch.tap()
            sleep(1)
            shot(name)
            app.navigationBars.buttons.firstMatch.tap()
        }
    }

    func testDaylight() {
        launch("-demo", "-daylight")
        tap("Start shift")
        tap("+$20")
        sleep(1)
        shot("40-daylight-running")
        app.tabBars.buttons["Shifts"].tap()
        shot("41-daylight-shifts")
        app.tabBars.buttons["Taxes"].tap()
        shot("42-daylight-taxes")
        // The Live Activity as it looks from the Home Screen.
        XCUIDevice.shared.press(.home)
        sleep(2)
        shot("43-live-activity-home")
    }
}
