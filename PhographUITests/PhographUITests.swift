#if targetEnvironment(macCatalyst)
import XCTest

@MainActor
final class PhographUITests: XCTestCase {
    private func openExample(_ name: String, in category: String? = nil) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["welcome.examples"].click()
        if let category {
            let row = app.staticTexts[category]
            if !row.exists || !row.isHittable {
                app.collectionViews.firstMatch.scroll(byDeltaX: 0, deltaY: -600)
            }
            row.click()
        }
        let example = app.staticTexts[name]
        XCTAssertTrue(example.waitForExistence(timeout: 5))
        example.click()
        app.buttons["Open"].click()
        XCTAssertTrue(app.buttons["Run"].waitForExistence(timeout: 5))
        return app
    }

    private func checkResult(_ app: XCUIApplication, _ value: String, file: StaticString = #filePath, line: UInt = #line) {
        let console = app.staticTexts["console.output"]
        XCTAssertTrue(console.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertEqual(console.label.split(separator: "\n").last, "> main: \(value)", file: file, line: line)
    }

    private func goTo(_ url: URL, in panel: XCUIElement) {
        panel.typeKey("g", modifierFlags: [.command, .shift])
        let path = panel.textFields["PathTextField"]
        XCTAssertTrue(path.waitForExistence(timeout: 5))
        path.typeKey("a", modifierFlags: .command)
        path.typeText(url.path)
        path.typeKey(.return, modifierFlags: [])
    }

    private func reopen(_ file: URL, in app: XCUIApplication) {
        app.terminate()
        app.launch()
        app.buttons["welcome.open"].click()
        let open = app.sheets.firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 5))
        goTo(file, in: open)
        open.buttons["OKButton"].click()
        XCTAssertTrue(app.buttons["Run"].waitForExistence(timeout: 5))
    }

    private func changeFactor(_ app: XCUIApplication, to value: String) {
        app.staticTexts["node.5"].click()
        let literal = app.textViews["inspector.literal"]
        XCTAssertTrue(literal.waitForExistence(timeout: 5))
        literal.click()
        literal.typeKey("a", modifierFlags: .command)
        literal.typeText(value)
    }

    func testEditSaveAndReopen() throws {
        let app = openExample("Basic Arithmetic")
        app.buttons["Run"].click()
        checkResult(app, "14")
        changeFactor(app, to: "3")
        app.buttons["Run"].click()
        checkResult(app, "21")

        let files = FileManager.default
        let directory = files.temporaryDirectory.appendingPathComponent("Phograph-\(UUID().uuidString)")
        try files.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: directory) }

        app.windows["SceneWindow"].typeKey("s", modifierFlags: [.command, .shift])
        let save = app.sheets["save-panel"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        goTo(directory, in: save)
        save.buttons["OKButton"].click()
        XCTAssertTrue(app.staticTexts["Saved"].waitForExistence(timeout: 5))
        let file = try XCTUnwrap(files.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .first { $0.pathExtension == "json" })

        reopen(file, in: app)
        app.buttons["Run"].click()
        checkResult(app, "21")

        changeFactor(app, to: "5")
        app.windows["SceneWindow"].typeKey("s", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["Saved"].waitForExistence(timeout: 5))
        reopen(file, in: app)
        app.buttons["Run"].click()
        checkResult(app, "35")
    }

    func testFibonacciCases() {
        let app = openExample("Fibonacci", in: "Math")
        let methods = app.collectionViews.firstMatch.staticTexts
        methods["fib"].click()
        XCTAssertTrue(app.staticTexts["Case 1 of 2"].exists)
        XCTAssertFalse(app.buttons["Previous case"].isEnabled)
        app.buttons["Next case"].click()
        XCTAssertTrue(app.staticTexts["Case 2 of 2"].exists)
        XCTAssertFalse(app.buttons["Next case"].isEnabled)
        XCTAssertEqual(app.staticTexts["node.4"].label, "2")
        app.buttons["Previous case"].click()
        XCTAssertEqual(app.staticTexts["node.4"].label, "Outputs")
        methods["main"].click()
        app.buttons["Run"].click()
        checkResult(app, "55")
    }

    func testMoveNode() {
        let app = openExample("Basic Arithmetic")
        let center = CGVector(dx: 0.5, dy: 0.5)
        let factor = app.staticTexts["node.5"]
        let reference = app.staticTexts["node.2"]
        let original = factor.frame.midX - reference.frame.midX
        app.windows["SceneWindow"].typeKey("-", modifierFlags: .command)
        let distance = factor.frame.midX - reference.frame.midX
        XCTAssertLessThan(distance, original)
        let start = factor.coordinate(withNormalizedOffset: center)
        start.click(forDuration: 0.2, thenDragTo: start.withOffset(CGVector(dx: -50, dy: 0)))
        XCTAssertEqual(factor.frame.midX - reference.frame.midX, distance - 50, accuracy: 3)
        app.buttons["Run"].click()
        checkResult(app, "14")
        XCTAssertEqual(factor.frame.midX - reference.frame.midX, distance - 50, accuracy: 3)
    }

    func testReplaceWire() {
        let app = openExample("Basic Arithmetic")
        let center = CGVector(dx: 0.5, dy: 0.5)
        // Connect the output of 3 to the second input of the multiplication node.
        let elements = app.otherElements
        let source = elements["node.2.output.0"].coordinate(withNormalizedOffset: center)
        let target = elements["node.6.input.1"].coordinate(withNormalizedOffset: center)
        source.click(forDuration: 0.2, thenDragTo: target)
        app.buttons["Run"].click()
        checkResult(app, "21")
        let output = app.staticTexts["node.7"]
        XCTAssertTrue(output.isHittable)
        XCTAssertLessThan(output.frame.maxY, app.staticTexts["Console"].frame.minY)
        attach(app.windows["SceneWindow"], named: "Basic Arithmetic after the wire change")
    }

    private func attach(_ element: XCUIElement, named name: String) {
        let picture = XCTAttachment(screenshot: element.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

    func testHP25() {
        let app = openExample("HP-25", in: "Programs")
        app.buttons["Run"].click()
        let display = app.descendants(matching: .any)["keypad.display"].firstMatch
        XCTAssertTrue(display.waitForExistence(timeout: 8))
        XCTAssertEqual(display.label, "0.00")

        func press(_ keys: String...) {
            for code in keys { app.buttons["keypad." + code].click() }
        }

        press("02", "31", "03", "51")
        XCTAssertEqual(display.label, "5.00")
        press("switch1", "15", "02", "15", "73", "61")
        XCTAssertEqual(display.label, "03   61")
        attach(app.windows["SceneWindow"], named: "HP-25 program")
        press("switch1", "14", "32", "01", "00", "74")
        let area = expectation(for: NSPredicate(format: "label == %@", "314.16"), evaluatedWith: display)
        wait(for: [area], timeout: 5)
        attach(app.windows["SceneWindow"], named: "HP-25 calculator")
        app.buttons["keypad.close"].click()
        XCTAssertTrue(app.buttons["Run"].waitForExistence(timeout: 5))
        app.collectionViews.firstMatch.staticTexts["start if needed"].click()
        app.popUpButtons["graph.cases"].click()
        app.descendants(matching: .any)["2. Default"].firstMatch.click()
        XCTAssertTrue(app.staticTexts["Case 2 of 2"].exists)
    }

    func testDashboard() {
        let app = openExample("Bike Traffic Dashboard", in: "Programs")
        app.buttons["Run"].click()
        let canvas = app.images["canvas.image"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 5))
        attach(canvas, named: "Bike Traffic Dashboard")
        app.buttons["canvas.close"].click()
        checkResult(app, "1680, 240, 340")
    }
}
#endif
