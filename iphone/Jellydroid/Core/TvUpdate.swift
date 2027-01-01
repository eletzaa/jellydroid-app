import Foundation
import Observation

let update = Update()

/// New Jellydroid versions for the TV. The app checks while it is open,
/// the TV downloads and installs on its own (HANDY-SCHNITTSTELLE.md, methods update and setup).
@Observable
final class Update {
  private static let repo = "eletzaa/jellydroidtv"

  /// From this version on the TV can update itself.
  static let minimumVersion = "1.31"

  private var latest: String?
  private var featureRows: [[String]] = []
  private var cachedVersion = Store.json("tvver")
  @ObservationIgnored private var at = Date.distantPast
  @ObservationIgnored private var timerTask: Task<Void, Never>?
  @ObservationIgnored private var isSearching = false
  @ObservationIgnored private var hasStarted = false

  /// Version being installed from here right now. The TV is briefly gone meanwhile.
  private(set) var targetVersion: String?
  private(set) var finishedVersion: String?

  /// Version on the TV, even while it is off.
  var installed: String? { tv.state["tv"]["ver"].str ?? (tv.paired && cachedVersion["id"].str == tv.id ? cachedVersion["ver"].str : nil) }

  var version: String? {
    guard tv.paired, let i = installed, let l = latest else { return nil }
    return Self.compareVersions(l, i) > 0 ? l : nil
  }

  var canUpdate: Bool { installed.map { Self.compareVersions($0, Self.minimumVersion) >= 0 } ?? false }

  /// Names of the features that come with the new version.
  var newFeatures: [String] {
    guard let v = version, let i = installed else { return [] }
    return Self.releaseChanges(featureRows, i, v)
  }

  private var st: J { tv.connected ? tv.state["update"] : J(nil) }
  var phase: String { st["phase"].str ?? "idle" }
  var percent: Int { st["pct"].int ?? 0 }
  var failureText: String? { st["error"].str }

  /// Features on the TV that are not set up yet.
  var openCount: Int { tv.connected ? tv.state["todo"].int ?? 0 : 0 }

  /// The TV reported something.
  func tvChanged() {
    let v = tv.state["tv"]["ver"].str
    if let v, cachedVersion["ver"].str != v || cachedVersion["id"].str != tv.id {
      Store.setJson("tvver", ["id": tv.id, "ver": v])
      cachedVersion = Store.json("tvver")
    }
    guard let z = targetVersion, tv.connected else { return }
    if let v, Self.compareVersions(v, z) >= 0 {
      finishedVersion = v
      targetVersion = nil
    } else if phase != "idle" {
      hasStarted = true
    } else if hasStarted {
      targetVersion = nil  // cancelled or failed
    }
  }

  /// App in the foreground: check right away, then every 15 minutes.
  func resume() {
    timerTask?.cancel()
    timerTask = Task {
      while !Task.isCancelled {
        await searchNow()
        await Jellydroid.pause(900)
      }
    }
  }

  func pause() { timerTask?.cancel() }

  /// GitHub allows 60 requests per hour without signing in.
  @discardableResult
  func searchNow(immediately: Bool = false) async -> Bool {
    if isSearching || !tv.paired || !immediately && Date().timeIntervalSince(at) < 120 { return true }
    isSearching = true
    defer { isSearching = false }
    guard let l = try? await send("GET", "https://api.github.com/repos/\(Self.repo)/contents/launcher/ausgabe").json else { return false }
    // Works without release notes too
    if let t = try? await send("GET", "https://raw.githubusercontent.com/\(Self.repo)/main/installer/daten/funktionen.tsv").body { featureRows = Self.parseRows(t) }
    latest = Self.highest(l.list.compactMap { $0["name"].str })
    at = Date()
    return true
  }

  func startUpdate() async throws {
    targetVersion = version
    finishedVersion = nil
    hasStarted = false
    do {
      let r = try await tv.call("update", ["do": "install"])
      if r["phase"].str == "idle" { targetVersion = nil }
      tv.applyValue("update", r)
    } catch {
      targetVersion = nil
      throw error
    }
  }

  static func compareVersions(_ a: String, _ b: String) -> Int {
    let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
    for i in 0..<max(x.count, y.count) {
      let d = (i < x.count ? x[i] : 0) - (i < y.count ? y[i] : 0)
      if d != 0 { return d.signum() }
    }
    return 0
  }

  static func highest(_ fileNames: [String]) -> String? {
    fileNames.compactMap { $0.firstMatch(of: /^Jellydroid-V(\d+(?:\.\d+)+)\.apk$/).map { String($0.1) } }.max { compareVersions($0, $1) < 0 }
  }

  static func parseRows(_ tsv: String) -> [[String]] {
    tsv.split(whereSeparator: \.isNewline).filter { !$0.hasPrefix("#") }.map { $0.trimmingCharacters(in: .whitespaces).components(separatedBy: "\t") }.filter { $0.count > 3 }
  }

  static func releaseChanges(_ featureRows: [[String]], _ fromVersion: String, _ upTo: String) -> [String] {
    featureRows.filter { compareVersions($0[1], fromVersion) > 0 && compareVersions($0[1], upTo) <= 0 }.map { $0[2] }
  }
}
