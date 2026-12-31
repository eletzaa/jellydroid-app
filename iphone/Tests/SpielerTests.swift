import Foundation
import Testing
@testable import Jellydroid

/// Spielt echte Dateien aus tool/testfilme.sh vom Server tool/server.py auf Port 9123.
@Suite(.serialized)
@MainActor
final class SpielerTests {
  private static let server = "http://127.0.0.1:9123"
  private var pos = 0.0, dur = 0.0, playing = false, loading = true, zuEnde = false, fehler: String?

  init() {
    _ = play  // meldet sich sonst später selbst an
    spieler.melde = { [weak self] e in
      guard let self else { return }
      switch e {
      case .stand(let p, let d, _, let spielt, let laedt): (pos, dur, playing, loading) = (p, d, spielt, laedt)
      case .ende: zuEnde = true
      case .fehler(let t): fehler = t
      default: break
      }
    }
  }

  private func warte(_ was: String, _ s: Double = 25, _ ok: () -> Bool) async throws {
    let bis = Date(timeIntervalSinceNow: s)
    while !ok() {
      if Date() > bis { throw Fehler("\(was) nicht erreicht: Stelle \(pos) von \(dur), läuft \(playing), lädt \(loading), Fehler \(fehler ?? "keiner")") }
      try await Task.sleep(for: .milliseconds(100))
    }
  }

  private func oeffne(_ u: URL, ab: Double = 0, ton: Int = -1) { spieler.open(u, start: ab, playing: true, title: "Test", line: "", image: nil, audio: ton) }
  private func adresse(_ s: String) -> URL { URL(string: "\(Self.server)/\(s)")! }

  @Test(arguments: ["film.mp4", "ts.m3u8", "fmp4.m3u8"])
  func spieltPausiertUndSpringt(_ datei: String) async throws {
    oeffne(adresse(datei), ab: 3)
    try await warte("Wiedergabe ab 3 s") { pos > 3.8 && playing && !loading }
    #expect(abs(dur - 20) < 0.4)
    spieler.pause()
    try await warte("Pause") { !playing }
    try await Task.sleep(for: .seconds(1))
    let p = pos
    try await Task.sleep(for: .milliseconds(900))
    #expect(abs(pos - p) < 0.25)
    spieler.seek(12)
    try await warte("Sprung auf 12 s") { pos > 11.5 && pos < 12.6 }
    spieler.tempo(2)
    spieler.play()
    try await warte("Weiter nach dem Sprung") { pos > 14 && playing }
    spieler.tempo(1)
    spieler.seek(18.5)
    try await warte("Ende") { zuEnde }
    spieler.close()
    #expect(fehler == nil)
  }

  @Test func tonspurWechseln() async throws {
    oeffne(adresse("film.mp4"), ton: 1)
    try await warte("Wiedergabe") { pos > 0.8 }
    spieler.tonspur(0)
    let p = pos
    try await warte("Weiter nach dem Wechsel") { pos > p + 1 && playing }
    spieler.close()
    #expect(fehler == nil)
  }

  @Test func fehlendeDateiMeldetFehler() async throws {
    oeffne(adresse("gibtesnicht.mp4"))
    try await warte("Fehlermeldung") { fehler != nil }
    spieler.close()
  }

  @Test func ladenUndOhneServerAbspielen() async throws {
    app.jf.url = "\(Self.server)/jf"
    Store.setSecret("jf.token", "test")
    Store.set("jf.user", "lena")
    downloads.start()
    downloads.removeAll()
    let m = Media(id: "film", type: "Movie", name: "Test")
    m.runtime = 20
    try await downloads.add(m, 1)
    let d = try #require(downloads.of("film"))
    try await warte("Download", 60) { d.done || d.state == "fehler" }
    #expect(d.state == "fertig")
    #expect(d.subs.count == 1 && d.audios.count == 1)
    #expect(d.size > 100_000)
    #expect(downloads.total > downloads.free && downloads.free > 0)
    oeffne(downloads.path(d), ab: 10)
    try await warte("Wiedergabe ab 10 s") { pos > 10.8 && playing }
    spieler.close()
    #expect(fehler == nil)
    downloads.remove(d)
    #expect(!FileManager.default.fileExists(atPath: downloads.path(d).path))
  }
}
