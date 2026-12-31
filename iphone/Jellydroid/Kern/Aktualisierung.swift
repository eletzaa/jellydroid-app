import Foundation
import Observation

let update = Update()

/// Neue Versionen von Jellydroid für den Fernseher. Gesucht wird, solange die App offen ist,
/// laden und installieren macht der Fernseher selbst (HANDY-SCHNITTSTELLE.md, Methoden update und setup).
@Observable
final class Update {
  private static let repo = "eletzaa/jellydroidtv"

  /// Ab dieser Version kann sich der Fernseher selbst aktualisieren.
  static let ab = "1.31"

  private var latest: String?
  private var zeilen: [[String]] = []
  private var gemerkt = Store.json("tvver")
  @ObservationIgnored private var at = Date.distantPast
  @ObservationIgnored private var uhr: Task<Void, Never>?
  @ObservationIgnored private var sucht = false
  @ObservationIgnored private var gestartet = false

  /// Version, die von hier aus gerade installiert wird. Der Fernseher ist dabei kurz weg.
  private(set) var ziel: String?
  private(set) var fertig: String?

  /// Version am Fernseher, auch wenn er gerade aus ist.
  var installed: String? { tv.state["tv"]["ver"].str ?? (tv.paired && gemerkt["id"].str == tv.id ? gemerkt["ver"].str : nil) }

  var version: String? {
    guard tv.paired, let i = installed, let l = latest else { return nil }
    return Self.vergleiche(l, i) > 0 ? l : nil
  }

  var kann: Bool { installed.map { Self.vergleiche($0, Self.ab) >= 0 } ?? false }

  /// Namen der Funktionen, die mit der neuen Version dazukommen.
  var neu: [String] {
    guard let v = version, let i = installed else { return [] }
    return Self.neuerungen(zeilen, i, v)
  }

  private var st: J { tv.connected ? tv.state["update"] : J(nil) }
  var phase: String { st["phase"].str ?? "idle" }
  var prozent: Int { st["pct"].int ?? 0 }
  var fehler: String? { st["error"].str }

  /// Funktionen am Fernseher, die noch nicht eingerichtet sind.
  var offen: Int { tv.connected ? tv.state["todo"].int ?? 0 : 0 }

  /// Der Fernseher hat etwas gemeldet.
  func tvGeaendert() {
    let v = tv.state["tv"]["ver"].str
    if let v, gemerkt["ver"].str != v || gemerkt["id"].str != tv.id {
      Store.setJson("tvver", ["id": tv.id, "ver": v])
      gemerkt = Store.json("tvver")
    }
    guard let z = ziel, tv.connected else { return }
    if let v, Self.vergleiche(v, z) >= 0 {
      fertig = v
      ziel = nil
    } else if phase != "idle" {
      gestartet = true
    } else if gestartet {
      ziel = nil  // abgebrochen oder fehlgeschlagen
    }
  }

  /// App im Vordergrund: sofort suchen, danach alle 15 Minuten.
  func resume() {
    uhr?.cancel()
    uhr = Task {
      while !Task.isCancelled {
        await suche()
        await Jellydroid.pause(900)
      }
    }
  }

  func pause() { uhr?.cancel() }

  /// GitHub erlaubt ohne Anmeldung 60 Abfragen je Stunde.
  @discardableResult
  func suche(sofort: Bool = false) async -> Bool {
    if sucht || !tv.paired || !sofort && Date().timeIntervalSince(at) < 120 { return true }
    sucht = true
    defer { sucht = false }
    guard let l = try? await send("GET", "https://api.github.com/repos/\(Self.repo)/contents/launcher/ausgabe").json else { return false }
    // Ohne Neuerungen geht es auch
    if let t = try? await send("GET", "https://raw.githubusercontent.com/\(Self.repo)/main/installer/daten/funktionen.tsv").body { zeilen = Self.zeilen(t) }
    latest = Self.hoechste(l.list.compactMap { $0["name"].str })
    at = Date()
    return true
  }

  func starte() async throws {
    ziel = version
    fertig = nil
    gestartet = false
    do {
      let r = try await tv.call("update", ["do": "install"])
      if r["phase"].str == "idle" { ziel = nil }
      tv.setze("update", r)
    } catch {
      ziel = nil
      throw error
    }
  }

  static func vergleiche(_ a: String, _ b: String) -> Int {
    let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
    for i in 0..<max(x.count, y.count) {
      let d = (i < x.count ? x[i] : 0) - (i < y.count ? y[i] : 0)
      if d != 0 { return d.signum() }
    }
    return 0
  }

  static func hoechste(_ dateien: [String]) -> String? {
    dateien.compactMap { $0.firstMatch(of: /^Jellydroid-V(\d+(?:\.\d+)+)\.apk$/).map { String($0.1) } }.max { vergleiche($0, $1) < 0 }
  }

  static func zeilen(_ tsv: String) -> [[String]] {
    tsv.split(whereSeparator: \.isNewline).filter { !$0.hasPrefix("#") }.map { $0.trimmingCharacters(in: .whitespaces).components(separatedBy: "\t") }.filter { $0.count > 3 }
  }

  static func neuerungen(_ zeilen: [[String]], _ von: String, _ bis: String) -> [String] {
    zeilen.filter { vergleiche($0[1], von) > 0 && vergleiche($0[1], bis) <= 0 }.map { $0[2] }
  }
}
