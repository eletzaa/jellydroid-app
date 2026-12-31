import XCTest

/// Bedient die App im Simulator mit echten Berührungen und fotografiert dabei. Titel und Bilder liefert tool/demo.py.
@MainActor
class Demo: XCTestCase {
  let app = XCUIApplication()

  func starte(_ mehr: [String: String] = [:]) {
    continueAfterFailure = false
    XCUIDevice.shared.orientation = .portrait
    app.launchEnvironment = ["JD_DEMO": "http://127.0.0.1:9124"].merging(mehr) { $1 }
    app.launch()
  }

  func warte(_ s: Double) { RunLoop.current.run(until: Date(timeIntervalSinceNow: s)) }

  func bild(_ name: String, nach s: Double = 1.2) {
    warte(s)
    guard let ordner = ProcessInfo.processInfo.environment["BILDER"] else { return }
    try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: ordner).appendingPathComponent("\(name).png"))
  }

  func knopf(_ n: String) -> XCUIElement { app.buttons[n].firstMatch }

  func tippe(_ n: String, file: StaticString = #filePath, line: UInt = #line) {
    let k = knopf(n)
    XCTAssertTrue(k.waitForExistence(timeout: 12), "„\(n)“ fehlt", file: file, line: line)
    k.tap()
  }

  func reiter(_ n: String) { app.tabBars.buttons[n].firstMatch.tap() }

  func da(_ text: String, file: StaticString = #filePath, line: UInt = #line) { XCTAssertTrue(app.staticTexts[text].firstMatch.waitForExistence(timeout: 12), "„\(text)“ fehlt", file: file, line: line) }
}

final class Seiten: Demo {
  func testSeiten() {
    starte()
    XCTAssertTrue(knopf("Weiterschauen").waitForExistence(timeout: 20))
    bild("start", nach: 3)
    reiter("Entdecken")
    bild("entdecken", nach: 2)
    tippe("Suchen")
    bild("suche-leer", nach: 2)
    app.textFields.firstMatch.typeText("st")
    bild("suche", nach: 3)
    reiter("Mediathek")
    bild("mediathek", nach: 2)
    tippe("Downloads")
    bild("downloads")
    reiter("Fernseher")
    bild("fernseher")
    tippe("Tasten")
    bild("fernseher-tasten")
  }
}
