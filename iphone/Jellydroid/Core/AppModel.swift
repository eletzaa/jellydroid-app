import Foundation
import Network
import Observation

/// App preferences. List order = stored value.
@Observable
final class Preferences {
  static let qualityOptions = ["Original", "1080p · 10 Mbit/s", "720p · 4 Mbit/s", "480p · 2 Mbit/s"]
  static let bitraten: [Int?] = [nil, 10_000_000, 4_000_000, 2_000_000]
  static let downloadOptions = ["Original", "1080p", "720p"]
  static let audioOptions = ["Deutsch", "Englisch", "Original"]
  static let subtitleOptions = ["Aus", "Erzwungene", "Deutsch", "Englisch"]
  static let sortOptions = ["Titel A bis Z", "Neueste zuerst", "Beste Bewertung"]

  private static let numberSettings = ["wifi": (0, 3), "cell": (2, 3), "castq": (0, 3), "lang": (0, 2), "sub": (0, 3), "dlq": (1, 2), "sort": (0, 2), "subsize": (1, 2), "pad": (0, 1)]
  private static let switchSettings = ["next": true, "intro": false, "pip": true, "dlw": true, "auto": true, "del": true, "pReq": false, "pEp": false, "pDl": true, "unseen": false]
  private var changeCount = 0

  func i(_ k: String) -> Int {
    _ = changeCount
    let (daysAgo, upTo) = Self.numberSettings[k] ?? (0, 0)
    return min(upTo, max(0, Store.int("w.\(k)") ?? daysAgo))
  }
  func b(_ k: String) -> Bool {
    _ = changeCount
    return Store.bool("w.\(k)") ?? Self.switchSettings[k] ?? false
  }
  /// SYS, DARK or LIGHT.
  var design: String {
    _ = changeCount
    return Store.string("w.design") ?? "SYS"
  }

  func set(_ k: String, _ v: Any) {
    Store.set("w.\(k)", v)
    changeCount += 1
  }
}

let app = AppModel()

/// App state: accounts, lists for the pages, network and playback target.
@Observable
final class AppModel {
  let jf = Jellyfin()
  let seerr = Seerr()
  let prefs = Preferences()

  private(set) var ready = Store.bool("fertig") ?? false
  func finish() {
    Store.set("fertig", true)
    ready = true
    Task { await refresh() }
  }

  /// Device that "Abspielen" starts on: phone, tv or the name of a Chromecast.
  var target = "phone"

  private(set) var offline = false
  private(set) var wifi = true
  @ObservationIgnored private let reachability = NWPathMonitor()

  /// nil = not asked yet.
  var jfOk: Bool?
  var srOk: Bool?

  var resume: [Media] = []
  var next: [Media] = []
  var latest: [Media] = []
  var trending: [Media] = []
  var requests: [Media] = []
  var movies: [Media] = []
  var series: [Media] = []
  var onService: [String: [Media]] = [:]
  var genreRows: [(name: String, heading: [Media])] = []
  private(set) var loadingHome = false
  private(set) var loadingDisc = false
  @ObservationIgnored private var homeAt = Date.distantPast
  @ObservationIgnored private var discAt = Date.distantPast

  private(set) var hidden = Set(Store.strings("versteckt"))
  private(set) var searches = Store.strings("suchen")

  /// Watchlist for titles that are still missing. Available titles are favorites in Jellyfin.
  private var marked = Store.json("merken").map ?? [:]

  func start() {
    jf.onLoggedOut = { [weak self] in
      self?.jfOk = false
      showToast("Bitte neu bei Jellyfin anmelden")
    }
    var firstly = true
    reachability.pathUpdateHandler = { [weak self] p in
      MainActor.assumeIsolated {
        guard let self else { return }
        let isOffline = p.status != .satisfied, w = !p.usesInterfaceType(.cellular), previous = self.offline
        let differs = isOffline != previous || w != self.wifi
        self.offline = isOffline
        self.wifi = w
        if !firstly, differs {
          tv.networkChanged()
          if previous, !isOffline { Task { await self.refresh(force: true) } }
        }
        firstly = false
      }
    }
    reachability.start(queue: .main)
  }

  private static func isDue(_ d: Date) -> Bool { Date().timeIntervalSince(d) > 300 }

  func refresh(force: Bool = false) async {
    async let a: Void = home(force: force)
    async let b: Void = discover(force: force)
    _ = await (a, b)
  }

  func home(force: Bool = false) async {
    guard jf.loggedIn else {
      jfOk = false
      return
    }
    if offline || loadingHome || (!force && !Self.isDue(homeAt)) { return }
    loadingHome = true
    defer { loadingHome = false }
    do {
      async let a = jf.continueWatching()
      async let b = jf.nextUp()
      async let c = jf.latest()
      let (w, n, l) = try await (a, b, c)
      resume = w.filter { $0.position > 0 }
      let resumeIds = Set(resume.map(\.id))
      next = n.filter { !resumeIds.contains($0.id) }
      latest = l
      jfOk = true
      homeAt = Date()
    } catch { jfOk = false }
  }

  /// After watching, refetch only the rows that change.
  func watched() {
    homeAt = .distantPast
    Task {
      await pause(1)
      await home(force: true)
    }
  }

  func discover(force: Bool = false) async {
    if offline || loadingDisc || (!force && !Self.isDue(discAt)) { return }
    loadingDisc = true
    defer { loadingDisc = false }
    if seerr.loggedIn {
      let ok = await seerr.check()
      srOk = ok
      if ok {
        async let a = try? seerr.trending()
        async let b = try? seerr.myRequests()
        async let c = try? seerr.popularMovies()
        async let d = try? seerr.popularSeries()
        let streamingServices = await allOf(services) { s in (s.name, (try? await self.seerr.newOn(s)) ?? []) }
        trending = await a ?? []
        requests = await b ?? []
        movies = await c ?? []
        series = await d ?? []
        onService = Dictionary(streamingServices) { a, _ in a }
      }
    } else {
      srOk = false
      trending = []
      requests = []
      movies = []
      series = []
      onService = [:]
    }
    if jf.loggedIn, let g = try? await jf.genres().prefix(8) {
      genreRows = await allOf(Array(g)) { n in (name: n, heading: (try? await self.jf.byGenre(n)) ?? []) }.filter { $0.heading.count > 2 }
    }
    discAt = Date()
  }

  func loadRequests() async {
    if seerr.loggedIn, let l = try? await seerr.myRequests() { requests = l }
  }

  static func keyOf(_ m: Media) -> String { "\(m.isSeries ? "s" : "f"):\(m.title.lowercased())" }
  func visible(_ l: [Media]) -> [Media] { hidden.isEmpty ? l : l.filter { !hidden.contains(Self.keyOf($0)) } }

  func unhideAll() {
    hidden = []
    Store.set("versteckt", nil)
  }

  func searched(_ q: String) {
    let t = q.trimmingCharacters(in: .whitespaces)
    guard t.count >= 2 else { return }
    searches = Array(([t] + searches.filter { $0.lowercased() != t.lowercased() }).prefix(6))
    Store.set("suchen", searches)
  }

  private func isMissing(_ m: Media) -> Bool { m.isSeerr && !m.inLibrary }
  func isMarked(_ m: Media) -> Bool { isMissing(m) ? marked[m.id] != nil : m.favorite }

  func mark(_ m: Media, _ on: Bool) async throws {
    if isMissing(m) {
      marked[m.id] = on ? m.json.merging(["seerr": m.seerr ?? 1]) { $1 } : nil
      Store.setJson("merken", marked)
      _ = try? await seerr.setWatchlist(m, on)  // The watchlist works without Seerr too
      return
    }
    m.favorite = on
    do { try await jf.setFavorite(m.jellyfinId ?? m.id, on) } catch {
      m.favorite = !on
      throw error
    }
  }

  var markedMissing: [Media] {
    marked.sorted { $0.key < $1.key }.map { _, v in
      let m = Media(json: J(v))
      m.seerr = J(v)["seerr"].int ?? 1
      m.position = 0
      m.played = false
      return m
    }
  }

  func logout() async {
    if cast.active { await cast.stop() }
    await jf.logoutServer()
    seerr.logout()
    Store.set("fertig", false)
    resume = []
    next = []
    latest = []
    trending = []
    requests = []
    movies = []
    series = []
    genreRows = []
    onService = [:]
    jfOk = nil
    srOk = nil
    homeAt = .distantPast
    discAt = .distantPast
    ready = false
  }

  /// Readable text for an error.
  static func failureText(_ e: Error) -> String {
    switch e {
    case let e as TvError:
      return [
        "keys_blocked": "Diese App lässt sich nur mit der Fernbedienung am Fernseher steuern", "not_found": "Der Fernseher findet den Titel nicht", "no_account": "Am Fernseher ist kein Konto angemeldet",
        "closed": "Der Fernseher antwortet nicht", "failed": "Der Fernseher antwortet nicht",
      ][e.code] ?? "Fernseher: \(e.code)"
    case let e as HttpError:
      return [401: "Benutzer oder Passwort falsch", 403: "Keine Berechtigung auf dem Server", 409: "Schon angefragt"][e.code] ?? "Der Server meldet Fehler \(e.code)"
    case is TimeoutFailure, is URLError: return "Der Server antwortet nicht"
    case let e as UserError: return e.text
    default: return "Das hat nicht geklappt"
    }
  }
}
