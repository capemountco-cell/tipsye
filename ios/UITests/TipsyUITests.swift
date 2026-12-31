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
        Thread.sleep(forTimeInterval: 0.7) // let animations settle
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
    /// Saves what is on the Home Screen as text, for working out failures outside the app.
    private func dump(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(string: app.debugDescription)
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
        app.swipeUp()
        see("Blue Door")
        shot("08-shifts-one")
    }

    func testPaycheckFindsMissingMoney() {
        launch("-demo")
        app.tabBars.buttons["More"].tap()
        shot("20-more")
        tap("Paycheck check, Is your pay stub right?")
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
    }

    // The two tests named testWidget… run last, in this order. A new simulator prepares Apple’s own widgets before
    // it gets to Tipsy’s, which took four minutes in one run, and until then the widget and Live Activity are blank.

    /// Logs a tip and finishes the shift from the Dynamic Island, without opening the app.
    func testWidgetLiveActivityButtons() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        launch("-reset")
        tap("Get started")
        tap("Skip for now")
        tap("Start shift")
        tap("+$20")
        see("$20")
        XCUIDevice.shared.press(.home)
        sleep(4)
        shot("43-island-compact")
        let island = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035))
        island.press(forDuration: 1.5)
        sleep(1)
        shot("44-island-expanded")
        dump(springboard, "44-tree")
        // Scoped to the island: a Tipsy widget on the Home Screen has a +$10 button too.
        let card = springboard.otherElements["regular.view"].firstMatch
        let ten = card.buttons["+$10"].firstMatch
        XCTAssertTrue(ten.waitForExistence(timeout: 5), "No +$10 button in the Dynamic Island")
        ten.tap()
        XCTAssertTrue(card.staticTexts["$30"].firstMatch.waitForExistence(timeout: 20), "The tip didn’t show up")
        shot("45-island-after-tip")
        card.buttons["Finish shift"].firstMatch.tap()
        XCTAssertTrue(card.buttons["Keep going"].firstMatch.waitForExistence(timeout: 20), "Finishing should ask first")
        shot("46-island-confirm")
        card.buttons["Finish shift"].firstMatch.tap()
        sleep(3)
        shot("47-island-finished")
        XCTAssertFalse(springboard.staticTexts.matching(NSPredicate(format: "label ENDSWITH 'an hour'")).firstMatch.exists,
                       "A one-minute shift has no meaningful hourly rate")
        // Notification Center shows the same card as the Lock Screen.
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.0))
            .press(forDuration: 0.1, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.9)))
        shot("48-lock-screen-card")
        app.activate()
        see("Made $30, tipped out $0")
    }

    func testWidgetHomeScreen() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        launch("-demo")
        see("Take-home tonight")
        XCUIDevice.shared.press(.home)
        sleep(1)
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).press(forDuration: 2)
        let tipsy = springboard.collectionViews.cells.containing(NSPredicate(format: "label CONTAINS 'Tipsy'")).firstMatch
        let deadline = Date().addingTimeInterval(300)
        while true {
            springboard.buttons["Edit"].firstMatch.tap()
            springboard.buttons["Add Widget"].firstMatch.tap()
            let search = springboard.searchFields.firstMatch
            XCTAssertTrue(search.waitForExistence(timeout: 10))
            search.tap()
            search.typeText("Tipsy")
            if tipsy.waitForExistence(timeout: 8) || Date() > deadline { break }
            springboard.buttons["Close"].firstMatch.tap()
            sleep(5)
        }
        shot("50-widget-search")
        dump(springboard, "50-tree")
        XCTAssertTrue(tipsy.exists, "iOS never listed the Tipsy widget")
        tipsy.tap()
        sleep(2)
        springboard.swipeLeft()
        shot("51-widget-gallery")
        springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch.tap()
        sleep(3)
        XCUIDevice.shared.press(.home)
        shot("52-widget-home")
    }
}
