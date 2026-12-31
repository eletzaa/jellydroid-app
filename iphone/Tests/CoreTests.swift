import Foundation
import Testing
@testable import Jellydroid

private func rawData(_ s: String) -> Data {
  let z = Array(s)
  return Data(stride(from: 0, to: z.count, by: 2).map { UInt8(String(z[$0...$0 + 1]), radix: 16)! })
}
private func hex(_ d: Data) -> String { d.map { String(format: "%02x", $0) }.joined() }

@MainActor
struct CoreTests {
  /// Same test vectors as in the TV interface and the Android app.
  @Test func protocolTestVectors() throws {
    let p = try PairKey(Data(repeating: 1, count: 32)), t = try PairKey(Data(repeating: 2, count: 32))
    #expect(hex(p.pub) == "046ff03b949241ce1dadd43519e6960e0a85b41a69a05c328103aa2bce1594ca163c4f753a55bf01dc53f6c0b0c7eee78b40c6ff7d25a96e2282b989cef71c144a")
    #expect(hex(try p.shared(t.pub)) == "eb459a6b30d70eb4c0ddcd34ea96ed59e8f8d1843c22dd895ab603aa13d9a81d")
    let (mac, k) = try pairKeys(p, t.pub)
    #expect(hex(mac) == "d62a7556b09a7538b87f1685475e0f375bc574ae4f07536b6d34c32a15bd8590")
    #expect(hex(k) == "fa8660ad8637bfa834777c4011b2ccab6195ca3fbb97a86ad75ca97d03433786")
    #expect(hex(hmac(mac, proofText("phone", "A1B2C3", "handy-0001", "tv-0001"))) == "73e01fb4990778b15254ff4f419d2d4c876375ffdb22f4fb257fcc129633974a")
    #expect(hex(hmac(mac, proofText("tv", "A1B2C3", "handy-0001", "tv-0001"))) == "2977cd56169d2e10ce777d35c2a118bd979965f822bc67fa279059154ba5b523")
    let (up, down) = sessionKeys(k, Data(repeating: 3, count: 16), Data(repeating: 4, count: 16))
    #expect(hex(up) == "228138478980aa89dbcf9de4366768e935d523ca3ce78a215c5a0f9060c51de9")
    #expect(hex(down) == "d2c46386f174047142aa41f21552ddd75711eab41301b835893425e2ed541392")
    let s = Sealer(up), firstWhere = "c2a2f3cd3472fda61c18e0946ad56db5fec9d669dd616f3248f6ce448c6dbe2fa9e0899e"
    #expect(hex(try s.seal(#"{"id":1,"m":"state"}"#)) == firstWhere)
    #expect(hex(try s.seal(#"{"id":1,"m":"state"}"#)) == "c95956ce422902ce7708d47e877680939ae34b17ea5ef396a4cd724509a728fa24186306")
    #expect(try Sealer(up).open(rawData(firstWhere)) == #"{"id":1,"m":"state"}"#)
  }

  @Test func foreignKeysAreRejected() {
    var wrong = PairKey().pub
    wrong[wrong.startIndex + 64] ^= 1
    #expect(throws: (any Error).self) { try PairKey().shared(wrong) }
  }

  @Test func qrLink() throws {
    let l = try #require(PairLink.parse("jellydroid://pair?v=1&h=192.0.2.4&p=8975&i=tv-1&n=Wohn%20zimmer&s=abc_-"))
    #expect(l == PairLink(host: "192.0.2.4", port: 8975, id: "tv-1", name: "Wohn zimmer", secret: "abc_-"))
    #expect(PairLink.parse("https://example.org") == nil)
  }

  @Test func castFraming() throws {
    let f = CastFrame(source: "sender-0", dest: "receiver-0", ns: "urn:x", payload: String(repeating: "ä", count: 400)), b = f.encode()
    #expect(b.prefix(4).reduce(0) { $0 << 8 | Int($1) } == b.count - 4)
    #expect(try CastFrame.decode(Data(b.dropFirst(4))) == f)
  }

  @Test func versionComparison() {
    #expect(Update.compareVersions("1.9", "1.10") < 0)
    #expect(Update.compareVersions("1.31", "1.31") == 0)
    #expect(Update.compareVersions("2.0", "1.99") > 0)
    #expect(Update.highest(["Jellydroid-V1.9.apk", "Jellydroid-V1.32.apk", "Jellydroid-V1.40.apk.txt", "archiv"]) == "1.32")
    #expect(Update.highest(["archiv"]) == nil)
    let z = Update.rowList("# key\tab\tname\tseite\na\t1.30\tAlt\t-\r\nb\t1.32\tNeu\tairplay\nc\t1.33\tSpäter\t-\n")
    #expect(Update.releaseChanges(z, "1.31", "1.32") == ["Neu"])
  }

  @Test func subtitleTracks() {
    let l = Srt.parse("\u{FEFF}1\r\n00:00:01,500 --> 00:00:03,000\r\n<i>Hallo</i>\r\nWelt\r\n\r\n2\r\n00:01:00,000 --> 00:01:02,000\r\n{\\an8}Oben\r\n")
    #expect(Srt.at(l, 1) == nil)
    #expect(Srt.at(l, 1.6) == "Hallo\nWelt")
    #expect(Srt.at(l, 3) == nil)
    #expect(Srt.at(l, 61) == "Oben")
  }

  @Test func hevcTagOnlyInHeader() throws {
    let f = FileManager.default.temporaryDirectory.appending(path: "kopf.mp4"), n = Data([0, 0, 0, 0])
    try (n + Data("stsdxxxxhev1yyyy".utf8) + n + Data("mdathev1".utf8)).write(to: f)
    Downloads.hvc1(f)
    #expect(try Data(contentsOf: f) == n + Data("stsdxxxxhvc1yyyy".utf8) + n + Data("mdathev1".utf8))
  }

  @Test func airplayNameBelongsToTv() {
    #expect(isSameTv("Wohnzimmer", "wohnzimmer "))
    #expect(isSameTv("Wohnzimmer", "Wohnzimmer (2)"))
    #expect(!isSameTv("Wohnzimmer", "Schlafzimmer"))
    #expect(!isSameTv("", ""))
  }

  @Test func nextEpisodesSkipDownloadedWatchedAndExtras() {
    func episodeItem(_ s: Int, _ f: Int, _ toggleWatched: Bool = false) -> Media {
      let m = Media(id: "s\(s)f\(f)", type: "Episode", name: "Folge \(f)")
      m.season = s
      m.episode = f
      m.played = toggleWatched
      return m
    }
    let l = (1...6).map { episodeItem(1, $0, true) } + (1...6).map { episodeItem(2, $0, $0 < 5) } + [episodeItem(0, 1)]
    func ids(_ since: Media?, _ exists: Set<String> = []) -> [String] { nextEpisodes(l, since) { exists.contains($0.id) }.map(\.id) }
    #expect(ids(l[10]) == ["s2f5", "s2f6"])
    #expect(ids(l[3]) == ["s1f4", "s2f5", "s2f6"])
    #expect(ids(l[10], ["s2f5"]) == ["s2f6"])
    #expect(ids(nil) == ["s2f5", "s2f6"])
    #expect(seasonsOf(l) == [1, 2, 0])
  }
}
