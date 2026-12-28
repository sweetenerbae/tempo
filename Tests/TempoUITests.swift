import XCTest

@MainActor
final class TempoUITests: XCTestCase {
  private func launch(reset: Bool = true) -> XCUIApplication {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-uitest", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    if reset { app.launchArguments.append("-reset") }
    app.launch()
    return app
  }

  /// The board, feedback and navigation affordances use stable identifiers.
  /// Their accessibility roles can differ across OS versions.
  private func element(
    _ identifier: String, in app: XCUIApplication,
    file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIElement {
    let item = app.descendants(matching: .any)[identifier].firstMatch
    XCTAssertTrue(
      item.waitForExistence(timeout: 10), "Missing \(identifier)", file: file, line: line)
    return item
  }

  private func capture(_ name: String) {
    let item = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    item.name = name
    item.lifetime = .keepAlways
    add(item)
  }

  func testFirstLaunchDailyMateAndExplanation() {
    let app = launch()
    let daily = element("daily", in: app)
    capture("PhoneToday")
    daily.tap()
    element("square-e1", in: app).tap()
    XCTAssertTrue(element("square-e8", in: app).label.contains("Legal move"))
    capture("PhoneSelected")
    element("square-e8", in: app).tap()
    element("whyMate", in: app).tap()
    XCTAssertTrue(element("explanation", in: app).exists)
    capture("PhoneWhy")
  }

  func testWrongMoveLeavesPuzzleAvailable() {
    let app = launch()
    element("daily", in: app).tap()
    element("square-e1", in: app).tap()
    element("square-e2", in: app).tap()
    XCTAssertTrue(app.staticTexts["Try another move"].waitForExistence(timeout: 10))
    XCTAssertFalse(app.buttons["whyMate"].exists)
  }

  func testDailyWidgetLinkOpensBoardOnColdLaunch() throws {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-uitest", "-reset"]
    app.open(try XCTUnwrap(URL(string: "tempo://today")))
    XCTAssertTrue(element("square-e1", in: app).exists)
    XCTAssertTrue(element("square-e8", in: app).exists)
  }

  func testInterruptedTrainingSurvivesRelaunch() {
    let app = launch()
    element("daily", in: app).tap()
    element("square-e1", in: app).tap()
    XCUIDevice.shared.press(.home)
    XCTAssertTrue(
      app.wait(for: .runningBackground, timeout: 5)
        || app.state == .runningBackgroundSuspended)
    app.terminate()
    let reopened = launch(reset: false)
    element("resume", in: reopened).tap()
    // A new board would ignore a destination tap. The selected rook must survive.
    element("square-e8", in: reopened).tap()
    XCTAssertTrue(element("whyMate", in: reopened).exists)
  }

  private func changeSwitch(_ element: XCUIElement) throws {
    // SwiftUI can expose both a labelled row and an inner UISwitch.
    let control = element.switches.firstMatch
    let target = control.exists ? control : element
    let before = try XCTUnwrap(target.value as? String)
    target.tap()
    let changed = expectation(
      for: NSPredicate(format: "value != %@", before), evaluatedWith: target)
    wait(for: [changed], timeout: 6)
    XCTAssertNotEqual(before, try XCTUnwrap(target.value as? String))
  }

  func testDemoProgress() throws {
    let app = launch()
    let settings = app.tabBars.buttons["Settings"]
    XCTAssertTrue(settings.waitForExistence(timeout: 10))
    settings.tap()
    element("demo", in: app).tap()
    XCTAssertTrue(element("demoBanner", in: app).exists)
    app.tabBars.buttons["Progress"].tap()
    XCTAssertTrue(element("demoBanner", in: app).exists)
    XCTAssertTrue(element("activityChart", in: app).exists)
    capture("PhoneProgressDemo")
  }

  func testChangeCoordinates() throws {
    let app = launch()
    let settings = app.tabBars.buttons["Settings"]
    XCTAssertTrue(settings.waitForExistence(timeout: 10))
    settings.tap()
    let toggle = element("coordinates", in: app)
    try changeSwitch(toggle)
  }
}
