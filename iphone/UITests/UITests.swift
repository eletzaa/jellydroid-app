import XCTest

/// Drives the app in the simulator with real touches and takes screenshots. tool/demo.py serves titles and artwork.
@MainActor
class Demo: XCTestCase {
  let app = XCUIApplication()

  func launchDemo(_ additional: [String: String] = [:]) {
    continueAfterFailure = false
    XCUIDevice.shared.orientation = .portrait
    app.launchEnvironment = ["JD_DEMO": "http://127.0.0.1:9124"].merging(additional) { $1 }
    app.launch()
  }

  /// When a test fails, a screenshot and the list of buttons in the log show where it stood.
  override func tearDown() async throws {
    guard let t = testRun, t.failureCount > 0 else { return }
    picture("failed-\(name.filter(\.isLetter))", afterDelay: 0)
    for z in app.debugDescription.split(separator: "\n") where z.contains("Button") { print("TRACE", z) }
  }

  func pauseFor(_ s: Double) { RunLoop.current.run(until: Date(timeIntervalSinceNow: s)) }

  func picture(_ name: String, afterDelay s: Double = 1.2) {
    pauseFor(s)
    guard let folderPath = ProcessInfo.processInfo.environment["SCREENSHOTS"] else { return }
    try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folderPath).appendingPathComponent("\(name).png"))
  }

  func buttonNamed(_ n: String) -> XCUIElement { app.buttons[n].firstMatch }

  func tapButton(_ n: String, file: StaticString = #filePath, line: UInt = #line) {
    let k = buttonNamed(n)
    XCTAssertTrue(k.waitForExistence(timeout: 12), "„\(n)“ is missing", file: file, line: line)
    k.tap()
  }

  func tabIndex(_ n: String) { app.tabBars.buttons[n].firstMatch.tap() }

  func expectText(_ text: String, file: StaticString = #filePath, line: UInt = #line) { XCTAssertTrue(app.staticTexts[text].firstMatch.waitForExistence(timeout: 12), "„\(text)“ is missing", file: file, line: line) }
}

final class PageUITests: Demo {
  func testTabs() {
    launchDemo()
    XCTAssertTrue(buttonNamed("Weiterschauen").waitForExistence(timeout: 20))
    picture("home", afterDelay: 3)
    app.swipeUp()
    picture("home-bottom")
    tabIndex("Entdecken")
    picture("discover", afterDelay: 2)
    app.swipeUp()
    picture("discover-bottom")
    tabIndex("Mediathek")
    picture("library", afterDelay: 2)
    buttonNamed("Merkliste").swipeLeft()
    tapButton("Downloads")
    picture("downloads")
    tabIndex("Fernseher")
    picture("tv")
    tapButton("Tasten")
    picture("tv-keys")
  }

  func testDetail() {
    launchDemo(["JD_TV": "1"])
    tapButton("Details")
    expectText("Nordlicht")
    picture("detail-episode", afterDelay: 2)
    tapButton("Serie")
    XCTAssertTrue(buttonNamed("Staffel 2").waitForExistence(timeout: 12))
    picture("detail-series", afterDelay: 2)
    tapButton("Laden")
    picture("sheet-download")
    app.swipeDown(velocity: .fast)
    app.swipeUp()
    tapButton("Staffel 2")
    picture("season-list")
    tapButton("Staffel 1")
    expectText("1. Funkstille")
    picture("detail-season1")
    // Back from the left edge
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
    XCTAssertTrue(buttonNamed("Serie").waitForExistence(timeout: 5))
    tapButton("Zurück")
    XCTAssertTrue(buttonNamed("Profil und Einstellungen").waitForExistence(timeout: 5))
    app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Wiedergabe auf'")).firstMatch.tap()
    picture("now-playing", afterDelay: 2)
  }

  func testSearch() {
    launchDemo()
    XCTAssertTrue(buttonNamed("Weiterschauen").waitForExistence(timeout: 20))
    tabIndex("Entdecken")
    tapButton("Suchen")
    picture("search-empty", afterDelay: 2)
    app.textFields.firstMatch.typeText("st")
    XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Neonstadt'")).firstMatch.waitForExistence(timeout: 12))
    picture("search")
  }

  func testSettings() {
    launchDemo()
    tapButton("Profil und Einstellungen")
    picture("settings", afterDelay: 2)
    app.swipeUp()
    picture("settings-bottom")
    tapButton("Zurück")
    tapButton("Abspielen auf")
    picture("sheet-devices", afterDelay: 2)
  }

  func testLightMode() {
    launchDemo(["JD_DESIGN": "LIGHT", "JD_TV": "1"])
    XCTAssertTrue(buttonNamed("Weiterschauen").waitForExistence(timeout: 20))
    picture("light-home", afterDelay: 3)
    tapButton("Details")
    picture("light-detail", afterDelay: 2)
    tabIndex("Fernseher")
    picture("light-tv")
    tabIndex("Mediathek")
    picture("light-library", afterDelay: 2)
  }

  func testSetup() {
    launchDemo(["JD_EMPTY": "1"])
    XCTAssertTrue(buttonNamed("Einrichten").waitForExistence(timeout: 20))
    picture("setup")
    tapButton("Einrichten")
    picture("setup-server")
  }
}

/// Page transitions while the simulator is being filmed. The timestamps go to markers.txt and become film strips.
final class TransitionUITests: Demo {
  private func marking(_ n: String) {
    guard let folderPath = ProcessInfo.processInfo.environment["SCREENSHOTS"] else { return }
    let u = URL(fileURLWithPath: folderPath).appendingPathComponent("markers.txt"), previousValue = (try? String(contentsOf: u, encoding: .utf8)) ?? ""
    try? (previousValue + "\(n) \(Date().timeIntervalSince1970)\n").write(to: u, atomically: true, encoding: .utf8)
  }

  func testTransitions() {
    launchDemo(["JD_TV": "1"])
    XCTAssertTrue(buttonNamed("Details").waitForExistence(timeout: 20))
    pauseFor(4)
    for r in 1...2 {
      marking("forward\(r)")
      tapButton("Details")
      XCTAssertTrue(buttonNamed("Zurück").waitForExistence(timeout: 8))
      pauseFor(1.5)
      marking("back\(r)")
      tapButton("Zurück")
      pauseFor(1.5)
    }
    marking("sheet")
    tapButton("Abspielen auf")
    pauseFor(1.5)
    marking("close")
    tapButton("Schließen")
    pauseFor(1.5)
    marking("tab")
    tabIndex("Mediathek")
    pauseFor(1.5)
    marking("search")
    tapButton("Suchen")
    pauseFor(1.5)
  }
}

final class PlaybackUITests: Demo {
  func testPlayer() {
    launchDemo(["JD_KEEP_CONTROLS": "1"])
    tapButton("Weiterschauen")
    XCTAssertTrue(buttonNamed("Pause").waitForExistence(timeout: 20))
    picture("player", afterDelay: 2)
    tapButton("Einstellungen")
    picture("player-settings")
    tapButton("Schließen")
    tapButton("Folgen")
    picture("player-episodes")
    tapButton("Schließen")
    tapButton("Pause")
    XCTAssertTrue(buttonNamed("Abspielen").waitForExistence(timeout: 5))
    buttonNamed("Bedienung ausblenden").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).tap()
    // Hidden buttons stay in the accessibility tree, so the area behind them counts
    XCTAssertTrue(buttonNamed("Bedienung einblenden").waitForExistence(timeout: 5))
    picture("player-paused")
    buttonNamed("Bedienung einblenden").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).tap()
    XCTAssertTrue(buttonNamed("Bedienung ausblenden").waitForExistence(timeout: 5))
    tapButton("Zurück")
    XCTAssertTrue(buttonNamed("Profil und Einstellungen").waitForExistence(timeout: 8))
    picture("after-player")
  }
}

final class SwipeProbe: Demo {
  func testSwipe() {
    let path = (ProcessInfo.processInfo.environment["SCREENSHOTS"] ?? "/tmp") + "/trace.txt"
    launchDemo(["JD_TV": "1", "JD_TRACE": path])
    tapButton("Details")
    expectText("Nordlicht")
    tapButton("Serie")
    var seen = 0
    for i in 0..<15 {
      let variant = i % 3
      XCTAssertTrue(buttonNamed("Staffel 2").waitForExistence(timeout: 12))
      pauseFor(1)
      if variant != 1 {
        tapButton("Laden")
        pauseFor(1.2)
        app.swipeDown(velocity: .fast)
      }
      app.swipeUp()
      if variant != 0 {
        tapButton("Staffel 2")
        pauseFor(1.2)
        tapButton("Staffel 1")
        expectText("1. Funkstille")
      }
      pauseFor(1.2)
      app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
      let ok = buttonNamed("Serie").waitForExistence(timeout: 5)
      print("TRACE swipe \(i) variant \(variant) ok \(ok)")
      let l = ((try? String(contentsOfFile: path, encoding: .utf8)) ?? "").split(separator: "\n")
      l.dropFirst(seen).suffix(ok ? 3 : 40).forEach { print("TRACE   ", $0) }
      seen = l.count
      if !ok {
        picture("stuck-\(i)", afterDelay: 0)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
        let again = buttonNamed("Serie").waitForExistence(timeout: 5)
        print("TRACE second swipe ok \(again)")
        let l = ((try? String(contentsOfFile: path, encoding: .utf8)) ?? "").split(separator: "\n")
        l.dropFirst(seen).forEach { print("TRACE   ", $0) }
        seen = l.count
        if !again { app.swipeDown(); app.swipeDown(); tapButton("Zurück") }
      }
      tapButton("Serie")
    }
  }
}
