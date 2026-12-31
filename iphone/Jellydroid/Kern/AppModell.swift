import Foundation
import Network
import Observation

/// Einstellungen der App. Reihenfolge der Listen = gespeicherter Wert.
@Observable
final class Wahlen {
  static let wege = ["Original", "1080p · 10 Mbit/s", "720p · 4 Mbit/s", "480p · 2 Mbit/s"]
  static let bitraten: [Int?] = [nil, 10_000_000, 4_000_000, 2_000_000]
  static let laden = ["Original", "1080p", "720p"]
  static let ton = ["Deutsch", "Englisch", "Original"]
  static let untertitel = ["Aus", "Erzwungene", "Deutsch", "Englisch"]
  static let sortierung = ["Titel A bis Z", "Neueste zuerst", "Beste Bewertung"]

  private static let zahlen = ["wifi": (0, 3), "cell": (2, 3), "castq": (0, 3), "lang": (0, 2), "sub": (0, 3), "dlq": (1, 2), "sort": (0, 2), "subsize": (1, 2), "pad": (0, 1)]
  private static let schalter = ["next": true, "intro": false, "pip": true, "dlw": true, "auto": true, "del": true, "pReq": false, "pEp": false, "pDl": true, "unseen": false]
  private var stand = 0

  func i(_ k: String) -> Int {
    _ = stand
    let (vor, bis) = Self.zahlen[k] ?? (0, 0)
    return min(bis, max(0, Store.int("w.\(k)") ?? vor))
  }
  func b(_ k: String) -> Bool {
    _ = stand
    return Store.bool("w.\(k)") ?? Self.schalter[k] ?? false
  }
  /// SYS, DARK oder LIGHT.
  var design: String {
    _ = stand
    return Store.string("w.design") ?? "SYS"
  }

  func set(_ k: String, _ v: Any) {
    Store.set("w.\(k)", v)
    stand += 1
  }
}

let app = AppModell()

/// Zustand der App: Konten, Listen für die Seiten, Netz und Ziel der Wiedergabe.
@Observable
final class AppModell {
  let jf = Jellyfin()
  let seerr = Seerr()
  let wahl = Wahlen()

  private(set) var ready = Store.bool("fertig") ?? false
  func finish() {
    Store.set("fertig", true)
    ready = true
    Task { await refresh() }
  }

  /// Auf welchem Gerät "Abspielen" startet: phone, tv oder der Name eines Chromecasts.
  var target = "phone"

  private(set) var offline = false
  private(set) var wifi = true
  @ObservationIgnored private let netz = NWPathMonitor()

  /// nil = noch nicht gefragt.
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
  var genreRows: [(name: String, titel: [Media])] = []
  private(set) var loadingHome = false
  private(set) var loadingDisc = false
  @ObservationIgnored private var homeAt = Date.distantPast
  @ObservationIgnored private var discAt = Date.distantPast

  private(set) var hidden = Set(Store.strings("versteckt"))
  private(set) var searches = Store.strings("suchen")

  /// Merkliste für Titel, die noch fehlen. Vorhandene Titel stehen in Jellyfin als Favorit.
  private var marked = Store.json("merken").map ?? [:]

  func start() {
    jf.onLoggedOut = { [weak self] in
      self?.jfOk = false
      meldung("Bitte neu bei Jellyfin anmelden")
    }
    var erst = true
    netz.pathUpdateHandler = { [weak self] p in
      MainActor.assumeIsolated {
        guard let self else { return }
        let weg = p.status != .satisfied, w = !p.usesInterfaceType(.cellular), war = self.offline
        let anders = weg != war || w != self.wifi
        self.offline = weg
        self.wifi = w
        if !erst, anders {
          tv.networkChanged()
          if war, !weg { Task { await self.refresh(force: true) } }
        }
        erst = false
      }
    }
    netz.start(queue: .main)
  }

  private static func faellig(_ d: Date) -> Bool { Date().timeIntervalSince(d) > 300 }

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
    if offline || loadingHome || (!force && !Self.faellig(homeAt)) { return }
    loadingHome = true
    defer { loadingHome = false }
    do {
      async let a = jf.continueWatching()
      async let b = jf.nextUp()
      async let c = jf.latest()
      let (w, n, l) = try await (a, b, c)
      resume = w.filter { $0.position > 0 }
      let da = Set(resume.map(\.id))
      next = n.filter { !da.contains($0.id) }
      latest = l
      jfOk = true
      homeAt = Date()
    } catch { jfOk = false }
  }

  /// Nach dem Ansehen nur die Reihen neu holen, die sich ändern.
  func watched() {
    homeAt = .distantPast
    Task {
      await pause(1)
      await home(force: true)
    }
  }

  func discover(force: Bool = false) async {
    if offline || loadingDisc || (!force && !Self.faellig(discAt)) { return }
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
        let dienste = await alle(services) { s in (s.name, (try? await self.seerr.newOn(s)) ?? []) }
        trending = await a ?? []
        requests = await b ?? []
        movies = await c ?? []
        series = await d ?? []
        onService = Dictionary(dienste) { a, _ in a }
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
      genreRows = await alle(Array(g)) { n in (name: n, titel: (try? await self.jf.byGenre(n)) ?? []) }.filter { $0.titel.count > 2 }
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

  private func fehlt(_ m: Media) -> Bool { m.isSeerr && !m.inLibrary }
  func isMarked(_ m: Media) -> Bool { fehlt(m) ? marked[m.id] != nil : m.favorite }

  func mark(_ m: Media, _ on: Bool) async throws {
    if fehlt(m) {
      marked[m.id] = on ? m.json.merging(["seerr": m.seerr ?? 1]) { $1 } : nil
      Store.setJson("merken", marked)
      _ = try? await seerr.setWatchlist(m, on)  // Merkliste gilt auch ohne Seerr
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

  /// Verständlicher Text zu einem Fehler.
  static func fehler(_ e: Error) -> String {
    switch e {
    case let e as TvError:
      return [
        "keys_blocked": "Diese App lässt sich nur mit der Fernbedienung am Fernseher steuern", "not_found": "Der Fernseher findet den Titel nicht", "no_account": "Am Fernseher ist kein Konto angemeldet",
        "closed": "Der Fernseher antwortet nicht", "failed": "Der Fernseher antwortet nicht",
      ][e.code] ?? "Fernseher: \(e.code)"
    case let e as HttpError:
      return [401: "Benutzer oder Passwort falsch", 403: "Keine Berechtigung auf dem Server", 409: "Schon angefragt"][e.code] ?? "Der Server meldet Fehler \(e.code)"
    case is Zeitablauf, is URLError: return "Der Server antwortet nicht"
    case let e as Fehler: return e.text
    default: return "Das hat nicht geklappt"
    }
  }
}
