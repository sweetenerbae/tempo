import XCTest

@MainActor
final class WatchUITests: XCTestCase {
  // The board exists during scene activation, before it accepts input. Wait
  // for the accessibility tree to publish the next state after each selection.
  private func waitForSquare(_ square: XCUIElement, labelled text: String) {
    let ready = expectation(
      for: NSPredicate(format: "enabled == true AND label CONTAINS %@", text),
      evaluatedWith: square)
    wait(for: [ready], timeout: 15)
    XCTAssertTrue(square.isHittable, square.debugDescription)
  }

  func testPracticeOnWrist() throws {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-uitest", "-reset", "-AppleLanguages", "(en)"]
    app.launch()
    func find(_ name: String) -> XCUIElement {
      let item = app.descendants(matching: .any)[name].firstMatch
      XCTAssertTrue(item.waitForExistence(timeout: 20), name)
      return item
    }
    func capture(_ name: String) {
      let item = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
      item.name = name
      item.lifetime = .keepAlways
      add(item)
    }
    let daily = find("daily")
    capture("WatchHome")
    daily.tap()
    let crown = find("crownConfirm")
    capture("WatchBoard")
    let initial = try XCTUnwrap(crown.value as? String)
    // A continuous cursor can wrap around to the starting square in a single spin.
    // Use different increments and require a real, nonempty square change.
    var cursor = initial
    for delta in [0.12, 0.2, 0.3] where cursor == initial {
      XCUIDevice.shared.rotateDigitalCrown(delta: delta)
      cursor = try XCTUnwrap(crown.value as? String)
    }
    XCTAssertNotEqual(initial, cursor)
    XCTAssertFalse(cursor.isEmpty)
    let rook = find("square-e1")
    waitForSquare(rook, labelled: "White rook")
    rook.tap()
    waitForSquare(find("square-e8"), labelled: "Legal move")
    capture("WatchSelected")
    find("square-e8").tap()
    find("whyMate").tap()
    XCTAssertTrue(find("explanation").exists)
  }

  func testBlackBoardInRussian() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-uitest", "-reset", "-black", "-russian", "-daily"]
    app.launch()
    let rook = app.buttons["square-e8"]
    let destination = app.buttons["square-e1"]
    XCTAssertTrue(rook.waitForExistence(timeout: 20))
    waitForSquare(rook, labelled: "Чёрная ладья")
    XCTAssertGreaterThan(rook.frame.midY, destination.frame.midY)
    let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    shot.name = "WatchBlack"
    shot.lifetime = .keepAlways
    add(shot)
    rook.tap()
    waitForSquare(destination, labelled: "Допустимый ход")
    destination.tap()
    XCTAssertTrue(app.buttons["whyMate"].waitForExistence(timeout: 10))
  }
}
