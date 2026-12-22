import XCTest

/// Drives the real app against made-up places (see StubYelp).
final class RecommendationUITests: XCTestCase {
    
    private var app: XCUIApplication!
    
    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-stubYelp", "-resetStore"]
        app.launch()
        finishOnboarding()
    }
    
    // MARK: Steps
    
    private func finishOnboarding() {
        let first = app.textFields["First"]
        XCTAssertTrue(first.waitForExistence(timeout: 20))
        first.tap()
        first.typeText("Test\n")
        app.textFields["Last"].tap()
        app.textFields["Last"].typeText("User\n")
        app.buttons["Next"].tap()
        
        XCTAssertTrue(app.staticTexts["Got any dietary preferences?"].waitForExistence(timeout: 5))
        app.buttons["None"].tap()
        app.buttons["Next"].tap()
        
        XCTAssertTrue(app.staticTexts["What's your budget vibe?"].waitForExistence(timeout: 5))
        app.buttons["$$"].tap()
        app.buttons["Next"].tap()
        
        answerNo(to: "Do you drink?", confirm: "Next")
        answerNo(to: "Are you cool with smoking?", confirm: "Confirm")
        XCTAssertTrue(app.tabBars.buttons["Discover"].waitForExistence(timeout: 10))
    }
    
    /// The yes and no buttons are pictures without labels, so find them by position.
    private func answerNo(to question: String, confirm: String) {
        let text = app.staticTexts[question], next = app.buttons[confirm]
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        let options = app.buttons.allElementsBoundByIndex.filter {
            $0.frame.minY > text.frame.maxY - 5 && $0.frame.maxY < next.frame.minY + 5
        }
        XCTAssertEqual(options.count, 2)
        options.max { $0.frame.minX < $1.frame.minX }!.tap()
        next.tap()
    }
    
    private func screenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    
    private func waitForSuggestions() {
        XCTAssertTrue(app.buttons["Not for me"].firstMatch.waitForExistence(timeout: 10))
    }
    
    // MARK: Tests
    
    func testEveryMoodShowsSuggestions() {
        waitForSuggestions()
        screenshot("Food")
        XCTAssertEqual(app.buttons.matching(identifier: "Not for me").count, 3)
        for mood in ["Active", "Leisure", "Relax", "Night", "Local"] {
            let button = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", mood)).firstMatch
            button.tap()
            waitForSuggestions()
            XCTAssertEqual(app.buttons.matching(identifier: "Not for me").count, 3, mood)
        }
    }
    
    func testSuggestionButtonsAndRelaunch() {
        waitForSuggestions()
        let hearts = app.buttons.matching(identifier: "Add to favorites")
        XCTAssertEqual(hearts.count, 3)
        hearts.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Remove from favorites"].waitForExistence(timeout: 3))
        
        app.buttons.matching(identifier: "Mark as visited").element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Remove from visited"].waitForExistence(timeout: 3))
        screenshot("Hearted and visited")
        
        app.buttons.matching(identifier: "Not for me").element(boundBy: 2).tap()
        XCTAssertEqual(app.buttons.matching(identifier: "Not for me").count, 3, "a rejected card is replaced")
        screenshot("After rejecting")
        
        // Still there after closing the app.
        app.terminate()
        app.launchArguments = ["-stubYelp"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Profile"].waitForExistence(timeout: 20))
        app.tabBars.buttons["Profile"].tap()
        XCTAssertFalse(app.staticTexts["Show me my suggestions!"].waitForExistence(timeout: 2))
        app.buttons["Favorites"].tap()
        XCTAssertFalse(app.staticTexts["Let's find some cool spots to add."].waitForExistence(timeout: 2))
        screenshot("Favorites after relaunch")
    }
    
    func testSwipingOnDiscover() {
        app.tabBars.buttons["Discover"].tap()
        let heart = app.buttons["Add to favorites"].firstMatch
        XCTAssertTrue(heart.waitForExistence(timeout: 10))
        screenshot("Discover")
        // Every card in the stack has a heart; the last one belongs to the top card.
        let hearts = app.buttons.matching(identifier: "Add to favorites")
        hearts.element(boundBy: hearts.count - 1).tap()
        XCTAssertTrue(app.buttons["Remove from favorites"].waitForExistence(timeout: 3))
        // Long swipes used to be ignored; go past the end of the first batch of cards.
        for index in 0..<14 {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: index.isMultiple(of: 2) ? 0.1 : 0.9, dy: 0.5))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: index.isMultiple(of: 2) ? 0.98 : 0.02, dy: 0.5))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTAssertTrue(heart.waitForExistence(timeout: 5), "cards must keep coming")
        screenshot("Discover after swiping")
        app.tabBars.buttons["Suggestions"].tap()
        waitForSuggestions()
    }
}
