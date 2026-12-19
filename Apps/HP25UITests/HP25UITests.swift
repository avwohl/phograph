#if targetEnvironment(macCatalyst)
import XCTest

@MainActor
final class HP25UITests: XCTestCase {
    func testStandaloneCalculator() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let display = app.descendants(matching: .any)["keypad.display"].firstMatch
        XCTAssertTrue(display.waitForExistence(timeout: 5))
        XCTAssertEqual(display.label, "0.00")
        let window = app.windows.firstMatch
        window.typeKey("1", modifierFlags: [])
        window.typeKey(.return, modifierFlags: [])
        window.typeKey("3", modifierFlags: [])
        window.typeKey("/", modifierFlags: [])
        XCTAssertEqual(display.label, "0.33")
        app.buttons["keypad.23"].click()
        app.buttons["keypad.00"].click()
        app.buttons["keypad.34"].click()
        app.buttons["keypad.24"].click()
        app.buttons["keypad.00"].click()
        XCTAssertEqual(display.label, "0.33")
        XCTAssertTrue(app.staticTexts["keypad.value.5"].label.hasPrefix("0.333333333333"))
        let shot = XCTAttachment(screenshot: window.screenshot())
        shot.name = "HP-25 precision"
        shot.lifetime = .keepAlways
        add(shot)
        app.buttons["keypad.switch0"].click()
        app.buttons["keypad.switch0"].click()
        XCTAssertEqual(display.label, "0.00")
        XCTAssertEqual(app.staticTexts["keypad.value.5"].label, "0")
    }
}
#endif
