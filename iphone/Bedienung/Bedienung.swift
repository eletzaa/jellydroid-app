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

  /// Scheitert ein Test, zeigen Bild und Knöpfe im Log, wo er stand.
  override func tearDown() async throws {
    guard let t = testRun, t.failureCount > 0 else { return }
    bild("fehler-\(name.filter(\.isLetter))", nach: 0)
    for z in app.debugDescription.split(separator: "\n") where z.contains("Button") { print("LADER", z) }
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
  func testReiter() {
    starte()
    XCTAssertTrue(knopf("Weiterschauen").waitForExistence(timeout: 20))
    bild("start", nach: 3)
    app.swipeUp()
    bild("start-unten")
    reiter("Entdecken")
    bild("entdecken", nach: 2)
    app.swipeUp()
    bild("entdecken-unten")
    reiter("Mediathek")
    bild("mediathek", nach: 2)
    knopf("Merkliste").swipeLeft()
    tippe("Downloads")
    bild("downloads")
    reiter("Fernseher")
    bild("fernseher")
    tippe("Tasten")
    bild("fernseher-tasten")
  }

  func testDetail() {
    starte(["JD_TV": "1"])
    tippe("Details")
    da("Nordlicht")
    bild("detail-folge", nach: 2)
    tippe("Serie")
    XCTAssertTrue(knopf("Staffel 2").waitForExistence(timeout: 12))
    bild("detail-serie", nach: 2)
    tippe("Laden")
    bild("blatt-laden")
    app.swipeDown(velocity: .fast)
    app.swipeUp()
    tippe("Staffel 2")
    bild("staffelliste")
    tippe("Staffel 1")
    da("1. Funkstille")
    bild("detail-staffel1")
    // Vom linken Rand zurück
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
    XCTAssertTrue(knopf("Serie").waitForExistence(timeout: 5))
    tippe("Zurück")
    XCTAssertTrue(knopf("Profil und Einstellungen").waitForExistence(timeout: 5))
    app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Wiedergabe auf'")).firstMatch.tap()
    bild("laeuft", nach: 2)
  }

  func testSuche() {
    starte()
    XCTAssertTrue(knopf("Weiterschauen").waitForExistence(timeout: 20))
    reiter("Entdecken")
    tippe("Suchen")
    bild("suche-leer", nach: 2)
    app.textFields.firstMatch.typeText("st")
    XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Neonstadt'")).firstMatch.waitForExistence(timeout: 12))
    bild("suche")
  }

  func testEinstellungen() {
    starte()
    tippe("Profil und Einstellungen")
    bild("einstellungen", nach: 2)
    app.swipeUp()
    bild("einstellungen-unten")
    tippe("Zurück")
    tippe("Abspielen auf")
    bild("blatt-geraete", nach: 2)
  }

  func testHell() {
    starte(["JD_DESIGN": "LIGHT", "JD_TV": "1"])
    XCTAssertTrue(knopf("Weiterschauen").waitForExistence(timeout: 20))
    bild("hell-start", nach: 3)
    tippe("Details")
    bild("hell-detail", nach: 2)
    reiter("Fernseher")
    bild("hell-fernseher")
    reiter("Mediathek")
    bild("hell-mediathek", nach: 2)
  }

  func testEinrichten() {
    starte(["JD_LEER": "1"])
    XCTAssertTrue(knopf("Einrichten").waitForExistence(timeout: 20))
    bild("einrichten")
    tippe("Einrichten")
    bild("einrichten-server")
  }
}

/// Seitenwechsel, während der Simulator gefilmt wird. Die Zeiten stehen in marken.txt, daraus entstehen Bildstreifen.
final class Uebergang: Demo {
  private func marke(_ n: String) {
    guard let ordner = ProcessInfo.processInfo.environment["BILDER"] else { return }
    let u = URL(fileURLWithPath: ordner).appendingPathComponent("marken.txt"), alt = (try? String(contentsOf: u, encoding: .utf8)) ?? ""
    try? (alt + "\(n) \(Date().timeIntervalSince1970)\n").write(to: u, atomically: true, encoding: .utf8)
  }

  func testWechsel() {
    starte(["JD_TV": "1"])
    XCTAssertTrue(knopf("Details").waitForExistence(timeout: 20))
    warte(4)
    for r in 1...2 {
      marke("hin\(r)")
      tippe("Details")
      XCTAssertTrue(knopf("Zurück").waitForExistence(timeout: 8))
      warte(1.5)
      marke("her\(r)")
      tippe("Zurück")
      warte(1.5)
    }
    marke("blatt")
    tippe("Abspielen auf")
    warte(1.5)
    marke("zu")
    tippe("Schließen")
    warte(1.5)
    marke("reiter")
    reiter("Mediathek")
    warte(1.5)
    marke("suche")
    tippe("Suchen")
    warte(1.5)
  }
}

final class Abspielen: Demo {
  func testPlayer() {
    starte(["JD_BLEIBT": "1"])
    tippe("Weiterschauen")
    XCTAssertTrue(knopf("Pause").waitForExistence(timeout: 20))
    bild("player", nach: 2)
    tippe("Einstellungen")
    bild("player-einstellungen")
    tippe("Schließen")
    tippe("Folgen")
    bild("player-folgen")
    tippe("Schließen")
    tippe("Pause")
    XCTAssertTrue(knopf("Abspielen").waitForExistence(timeout: 5))
    knopf("Bedienung ausblenden").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).tap()
    // Ausgeblendete Knöpfe bleiben im Baum der Bedienungshilfen, deshalb zählt die Fläche dahinter
    XCTAssertTrue(knopf("Bedienung einblenden").waitForExistence(timeout: 5))
    bild("player-pause")
    knopf("Bedienung einblenden").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).tap()
    XCTAssertTrue(knopf("Bedienung ausblenden").waitForExistence(timeout: 5))
    tippe("Zurück")
    XCTAssertTrue(knopf("Profil und Einstellungen").waitForExistence(timeout: 8))
    bild("nach-player")
  }
}
