//
//  One_Day_DietUITests.swift
//  One Day DietUITests
//
//  Created by Michael Collins on 1/6/24.
//

import XCTest

/// Runs on any device: iPhone, iPad, iPhone Duo (open or closed) and Mac. Pick the device with
/// `-destination`, or run several at once by passing more than one.
final class One_Day_DietUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        #if !targetEnvironment(macCatalyst)
        XCUIDevice.shared.orientation = .portrait
        #endif
    }

    // MARK: - Helpers

    private func launch(arguments: [String] = []) {
        app.launchArguments += arguments
        app.launch()
        dismissWhatsNewIfShown()
    }

    /// What's New opens on the first launch of each version; close it so it doesn't cover the screen
    private func dismissWhatsNewIfShown() {
        let whatsNew = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "What's New")).firstMatch
        if whatsNew.waitForExistence(timeout: 3) {
            app.buttons["Done"].firstMatch.tap()
            XCTAssertTrue(whatsNew.waitForNonExistence(timeout: 3))
        }
    }

    /// The simulator sometimes raises its keyboard when the menu opens, followed by the system's
    /// "slide to type" tip, which covers the app. Neither is part of the app; clear them if they show.
    private func dismissSystemInterruptions() {
        let tipContinue = app.buttons["Continue"]
        if tipContinue.waitForExistence(timeout: 1) { tipContinue.tap() }
        // Only when the key can be tapped; a failed tap would fail the test over something outside the app
        let returnKey = app.keyboards.buttons["Return"].firstMatch
        if app.keyboards.firstMatch.exists, returnKey.isHittable { returnKey.tap() }
    }

    /// Opens the More menu and picks the item whose label contains the given text
    private func chooseMenuItem(_ text: String) {
        app.buttons["More"].tap()
        dismissSystemInterruptions()
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch.tap()
        dismissSystemInterruptions()
    }

    private var dateButton: XCUIElement { app.buttons["currentDate"] }
    private var scoreElement: XCUIElement { app.descendants(matching: .any)["totalScore"] }
    private var servingsList: XCUIElement { app.descendants(matching: .any)["servingsList"].firstMatch }

    /// The number at the end of the score's label, such as 4 from "Total Score: 4"
    private var score: Int? {
        let label = scoreElement.label
        guard let range = label.range(of: "-?\\d+$", options: .regularExpression) else { return nil }
        return Int(label[range])
    }

    private func waitForDateLabel(_ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        let predicate = NSPredicate(format: "label == %@", expected)
        let found = XCTNSPredicateExpectation(predicate: predicate, object: dateButton)
        XCTAssertEqual(XCTWaiter().wait(for: [found], timeout: 3), .completed,
                       "Expected date \"\(expected)\", found \"\(dateButton.label)\"", file: file, line: line)
    }

    /// True when the element is fully inside the window, so nothing is cut off
    private func isFullyOnScreen(_ element: XCUIElement) -> Bool {
        app.windows.firstMatch.frame.contains(element.frame)
    }

    private func setLandscape() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("No device orientation on Mac")
        #else
        XCUIDevice.shared.orientation = .landscapeLeft
        #endif
    }

    // MARK: - Toolbar

    func testToolbarControlsArePresent() {
        launch()
        XCTAssertTrue(app.buttons["More"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Previous Day"].isHittable)
        XCTAssertTrue(app.buttons["Next Day"].exists)
        XCTAssertTrue(dateButton.isHittable)
        XCTAssertTrue(scoreElement.exists)
    }

    func testToolbarControlsArePresentInLandscape() throws {
        try setLandscape()
        testToolbarControlsArePresent()
    }

    // MARK: - Changing days

    func testDayButtonsChangeTheDate() {
        launch()
        waitForDateLabel("Today")
        XCTAssertFalse(app.buttons["Next Day"].isEnabled, "Can't go past today")

        app.buttons["Previous Day"].tap()
        waitForDateLabel("Yesterday")
        XCTAssertTrue(app.buttons["Next Day"].isEnabled)

        app.buttons["Next Day"].tap()
        waitForDateLabel("Today")
    }

    func testSwipeRightGoesBackADay() {
        launch()
        waitForDateLabel("Today")
        servingsList.swipeRight()
        waitForDateLabel("Yesterday")
    }

    func testSwipeLeftGoesForwardADay() {
        launch()
        app.buttons["Previous Day"].tap()
        waitForDateLabel("Yesterday")
        servingsList.swipeLeft()
        waitForDateLabel("Today")
    }

    func testSwipeLeftOnTodayStaysOnToday() {
        launch()
        waitForDateLabel("Today")
        servingsList.swipeLeft()
        waitForDateLabel("Today")
    }

    /// Regression test: servings used to be copied from one day onto the next when changing days
    func testServingsStayWithTheirDay() {
        launch()
        waitForDateLabel("Today")
        // Start yesterday from empty, so the test doesn't depend on earlier runs
        app.buttons["Previous Day"].tap()
        waitForDateLabel("Yesterday")
        chooseMenuItem("Clear Visible Data")
        XCTAssertEqual(score, 0)

        app.buttons["Next Day"].tap()
        waitForDateLabel("Today")
        let before = score ?? 0
        app.buttons["Increment"].firstMatch.tap()
        let todays = score
        XCTAssertNotEqual(todays, before, "Adding a serving should change today's score")

        app.buttons["Previous Day"].tap()
        waitForDateLabel("Yesterday")
        XCTAssertEqual(score, 0, "Today's servings must not carry over to yesterday")

        app.buttons["Next Day"].tap()
        waitForDateLabel("Today")
        XCTAssertEqual(score, todays, "Today's servings should still be there")

        // Leave today as it was
        app.buttons["Decrement"].firstMatch.tap()
    }

    // MARK: - Sheets and cards

    private func openWhatsNewFromMenu() -> XCUIElement {
        chooseMenuItem("What's New")
        let done = app.buttons["Done"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 3))
        return done
    }

    private func checkWhatsNewFitsAndCloses() {
        let done = openWhatsNewFromMenu()
        let lastItem = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "change days")).element(boundBy: 1)
        XCTAssertTrue(isFullyOnScreen(done), "What's New's Done button is cut off")
        // At large text sizes the card scrolls; the last line must be reachable
        for _ in 0..<3 where !isFullyOnScreen(lastItem) { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(lastItem.exists && isFullyOnScreen(lastItem), "What's New's last line is cut off")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 3))
    }

    private func checkCalendarFitsAndCloses() {
        dateButton.tap()
        let done = app.buttons["Done"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 3))
        XCTAssertTrue(app.datePickers.firstMatch.exists)
        XCTAssertTrue(isFullyOnScreen(done), "The calendar's Done button is cut off")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 3))
    }

    func testWhatsNewFitsOnScreen() {
        launch()
        checkWhatsNewFitsAndCloses()
    }

    func testWhatsNewFitsOnScreenInLandscape() throws {
        try setLandscape()
        launch()
        checkWhatsNewFitsAndCloses()
    }

    func testWhatsNewFitsInLandscapeWithLargestText() throws {
        try setLandscape()
        launch(arguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        checkWhatsNewFitsAndCloses()
    }

    func testWhatsNewFitsWithLargestText() {
        launch(arguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        checkWhatsNewFitsAndCloses()
    }

    func testCalendarFitsOnScreen() {
        launch()
        checkCalendarFitsAndCloses()
    }

    func testCalendarFitsOnScreenInLandscape() throws {
        try setLandscape()
        launch()
        checkCalendarFitsAndCloses()
    }

    func testCalendarFitsInLandscapeWithLargestText() throws {
        try setLandscape()
        launch(arguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        checkCalendarFitsAndCloses()
    }

    func testFaqAndStatsOpenAndClose() {
        launch()
        for item in ["FAQ", "Stats"] {
            chooseMenuItem(item)
            let done = app.buttons["Done"].firstMatch
            XCTAssertTrue(done.waitForExistence(timeout: 3), "\(item) didn't open")
            XCTAssertTrue(isFullyOnScreen(done), "\(item)'s Done button is cut off")
            done.tap()
            XCTAssertTrue(done.waitForNonExistence(timeout: 3), "\(item) didn't close")
        }
    }

    // MARK: - Performance

    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
