import Foundation
import Testing
@testable import Jellydroid

/// Plays real files made by tool/test_films.sh from tool/server.py on port 9123.
@Suite(.serialized)
@MainActor
final class PlayerTests {
  private static let server = "http://127.0.0.1:9123"
  private var pos = 0.0, dur = 0.0, playing = false, loading = true, hasEnded = false, failureText: String?

  init() {
    _ = play  // would otherwise register itself later
    videoPlayer.notifyListener = { [weak self] e in
      guard let self else { return }
      switch e {
      case .progressUpdate(let p, let d, _, let isPlaying, let isFetching): (pos, dur, playing, loading) = (p, d, isPlaying, isFetching)
      case .playbackEnded: hasEnded = true
      case .failureText(let t): failureText = t
      default: break
      }
    }
  }

  private func waitUntil(_ what: String, _ s: Double = 25, _ ok: () -> Bool) async throws {
    let upTo = Date(timeIntervalSinceNow: s)
    while !ok() {
      if Date() > upTo { throw UserError("\(what) nicht erreicht: Stelle \(pos) von \(dur), läuft \(playing), lädt \(loading), Fehler \(failureText ?? "keiner")") }
      try await Task.sleep(for: .milliseconds(100))
    }
  }

  private func openLink(_ u: URL, startAt: Double = 0, audioTrack: Int = -1) { videoPlayer.open(u, start: startAt, playing: true, title: "Test", line: "", image: nil, audio: audioTrack) }
  private func testURL(_ s: String) -> URL { URL(string: "\(Self.server)/\(s)")! }

  @Test(arguments: ["film.mp4", "ts.m3u8", "fmp4.m3u8"])
  func playsPausesAndSeeks(_ mediaFile: String) async throws {
    openLink(testURL(mediaFile), startAt: 3)
    try await waitUntil("Wiedergabe ab 3 s") { pos > 3.8 && playing && !loading }
    #expect(abs(dur - 20) < 0.4)
    videoPlayer.pause()
    try await waitUntil("Pause") { !playing }
    try await Task.sleep(for: .seconds(1))
    let p = pos
    try await Task.sleep(for: .milliseconds(900))
    #expect(abs(pos - p) < 0.25)
    videoPlayer.seek(12)
    try await waitUntil("Sprung auf 12 s") { pos > 11.5 && pos < 12.6 }
    videoPlayer.tempo(2)
    videoPlayer.play()
    try await waitUntil("Weiter nach dem Sprung") { pos > 14 && playing }
    videoPlayer.tempo(1)
    videoPlayer.seek(18.5)
    try await waitUntil("Ende") { hasEnded }
    videoPlayer.close()
    #expect(failureText == nil)
  }

  @Test func switchAudioTrack() async throws {
    openLink(testURL("film.mp4"), audioTrack: 1)
    try await waitUntil("Wiedergabe") { pos > 0.8 }
    videoPlayer.selectAudioTrack(0)
    let p = pos
    try await waitUntil("Weiter nach dem Wechsel") { pos > p + 1 && playing }
    videoPlayer.close()
    #expect(failureText == nil)
  }

  @Test func missingFileReportsError() async throws {
    openLink(testURL("gibtesnicht.mp4"))
    try await waitUntil("Fehlermeldung") { failureText != nil }
    videoPlayer.close()
  }

  @Test func downloadAndPlayWithoutServer() async throws {
    app.jf.url = "\(Self.server)/jf"
    Store.setSecret("jf.token", "test")
    Store.set("jf.user", "lena")
    downloads.removeAll()
    let m = Media(id: "film", type: "Movie", name: "Test")
    m.runtime = 20
    try await downloads.add(m, 1)
    let d = try #require(downloads.of("film"))
    try await waitUntil("Download", 60) { d.done || d.state == "fehler" }
    #expect(d.state == "fertig")
    #expect(d.subs.count == 1 && d.audios.count == 1)
    #expect(d.size > 100_000)
    #expect(downloads.total > downloads.free && downloads.free > 0)
    openLink(downloads.path(d), startAt: 10)
    try await waitUntil("Wiedergabe ab 10 s") { pos > 10.8 && playing }
    videoPlayer.close()
    #expect(failureText == nil)
    downloads.remove(d)
    #expect(!FileManager.default.fileExists(atPath: downloads.path(d).path))
  }
}
