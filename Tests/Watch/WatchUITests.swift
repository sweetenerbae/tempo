import XCTest

@MainActor
final class WatchUITests: XCTestCase {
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
    let initial = crown.value as? String
    XCUIDevice.shared.rotateDigitalCrown(delta: 0.3)
    XCTAssertNotEqual(initial, crown.value as? String)
    find("square-e1").tap()
    XCTAssertTrue(find("square-e8").label.contains("Legal move"))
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
    XCTAssertTrue(rook.label.contains("Чёрная ладья"))
    XCTAssertGreaterThan(rook.frame.midY, destination.frame.midY)
    let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    shot.name = "WatchBlack"
    shot.lifetime = .keepAlways
    add(shot)
    rook.tap()
    XCTAssertTrue(destination.label.contains("Допустимый ход"))
    destination.tap()
    XCTAssertTrue(app.buttons["whyMate"].waitForExistence(timeout: 10))
  }
}
