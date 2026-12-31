import Foundation
import Observation

struct StreamService {
  let key: String, name: String, provider: Int
}

/// Dieselben Anbieter-Nummern wie im Launcher (TMDB, Deutschland).
let services = [StreamService(key: "netflix", name: "Netflix", provider: 8), StreamService(key: "prime", name: "Prime Video", provider: 9), StreamService(key: "disney", name: "Disney+", provider: 337)]

/// Anfragen und Trends über Seerr. Gespeichert wird nur das Sitzungs-Cookie, nie das Passwort.
@Observable
final class Seerr {
  private var stand = 0
  private(set) var url = Store.string("sr.url") ?? ""
  private var cookie: String? { Store.secret("sr.cookie") }
  var userId: Int { Store.int("sr.user") ?? -1 }
  var loggedIn: Bool {
    _ = stand
    return !url.isEmpty && cookie != nil && userId >= 0
  }

  @discardableResult
  private func req(_ path: String, _ method: String = "GET", body: Any? = nil, login: Bool = false) async throws -> J {
    do {
      var h: [String: String] = [:]
      if let cookie, !login { h["Cookie"] = cookie }
      let r = try await send(method, url + "/api/v1" + path, headers: h, body: body, timeout: 25)
      // Die Sitzung erneuert sich bei jeder Antwort
      if let c = r.cookies.first(where: { $0.hasPrefix("connect.sid=") }), c != cookie { Store.setSecret("sr.cookie", c) }
      return r.json
    } catch let e as HttpError {
      // 403 kommt auch bei Kontingent oder fehlenden Rechten; nur ein gescheitertes Lesen heißt "Sitzung weg"
      if !login, method == "GET", e.code == 401 || e.code == 403 { logout() }
      throw e
    }
  }

  func probe(_ address: String) async throws {
    let wunsch = cleanUrl(address)
    for u in address.contains("://") ? [wunsch] : [wunsch, andereArt(wunsch)] {
      guard let r = try? await send("GET", u + "/api/v1/status"), r.json["version"].da else { continue }
      if u != url { logout() }
      url = u
      Store.set("sr.url", u)
      return
    }
    throw FalscherServer()
  }

  func login(_ user: String, _ password: String) async throws {
    Store.setSecret("sr.cookie", nil)
    // Mit E-Mail ist es ein Konto von Seerr selbst
    try finish(
      user.contains("@")
        ? await req("/auth/local", "POST", body: ["email": user, "password": password], login: true)
        : await req("/auth/jellyfin", "POST", body: ["username": user, "password": password], login: true))
  }

  /// Anmeldung ohne Passwort: Seerr startet Quick Connect, die App bestätigt den Code mit ihrem Jellyfin-Konto.
  func loginWith(_ jf: Jellyfin) async throws {
    Store.setSecret("sr.cookie", nil)
    let j = try await req("/auth/jellyfin/quickconnect/initiate", "POST", login: true), s = j["secret"].str ?? ""
    try await jf.quickApprove(j["code"].str ?? "")
    for _ in 0..<8 {
      if try await req("/auth/jellyfin/quickconnect/check?secret=\(enc(s))", login: true)["authenticated"].bool {
        return try finish(await req("/auth/jellyfin/quickconnect/authenticate", "POST", body: ["secret": s], login: true))
      }
      await pause(0.5)
    }
    throw Zeitablauf()
  }

  /// Sitzung vom Fernseher übernehmen.
  func adopt(_ address: String, _ cookie: String, _ user: Int) {
    url = cleanUrl(address)
    Store.set("sr.url", url)
    Store.setSecret("sr.cookie", cookie)
    Store.set("sr.user", user)
    stand += 1
  }

  private func finish(_ user: J) throws {
    guard cookie != nil, let id = user["id"].int else { throw FalscherServer() }
    Store.set("sr.user", id)
    stand += 1
  }

  func logout() {
    Store.setSecret("sr.cookie", nil)
    Store.set("sr.user", nil)
    stand += 1
  }

  func check() async -> Bool { (try? await req("/auth/me")) != nil }

  private func liste(_ j: J, _ type: String? = nil, _ service: String? = nil) -> [Media] { j["results"].list.compactMap { parse($0, type, service) } }

  private static func vor(_ tagen: Int) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd"
    return f.string(from: Date().addingTimeInterval(Double(-tagen) * 86400))
  }

  func trending() async throws -> [Media] { liste(try await req("/discover/trending?page=1&language=de")) }

  /// Beliebte Filme, die es fürs Heimkino gibt, wie auf Entdecken am Fernseher.
  func popularMovies() async throws -> [Media] {
    let anbieter = "2|3|10|35|130|8|9|337|30".replacingOccurrences(of: "|", with: "%7C")
    return liste(try await req("/discover/movies?page=1&sortBy=popularity.desc&voteAverageGte=6&voteCountGte=100&primaryReleaseDateLte=\(Self.vor(60))&watchRegion=DE&watchProviders=\(anbieter)"), "movie")
  }

  func popularSeries() async throws -> [Media] { liste(try await req("/discover/tv?page=1&sortBy=popularity.desc&voteAverageGte=6.5&voteCountGte=100"), "tv") }

  func newOn(_ s: StreamService) async throws -> [Media] {
    let q = "page=1&watchRegion=DE&watchProviders=\(s.provider)&sortBy=popularity.desc&voteAverageGte=6.5&voteCountGte=20", ab = Self.vor(730)
    async let a = req("/discover/movies?\(q)&primaryReleaseDateGte=\(ab)")
    async let b = req("/discover/tv?\(q)&firstAirDateGte=\(ab)")
    let m = liste(try await a, "movie", s.key), t = liste(try await b, "tv", s.key)
    return Array((0..<max(m.count, t.count)).flatMap { i in [i < m.count ? m[i] : nil, i < t.count ? t[i] : nil].compactMap { $0 } }.prefix(20))
  }

  func search(_ q: String) async throws -> [Media] { liste(try await req("/search?query=\(enc(q))&page=1&language=de")) }

  private func art(_ m: Media) -> String { m.type == "Series" ? "tv" : "movie" }

  func detail(_ m: Media) async throws -> Media? {
    let r = parse(try await req("/\(art(m))/\(m.tmdb ?? "")?language=de"), art(m), m.service)
    r?.requestStatus = m.requestStatus
    return r
  }

  func similar(_ m: Media) async throws -> [Media] { liste(try await req("/\(art(m))/\(m.tmdb ?? "")/recommendations?page=1&language=de"), art(m)) }

  /// Eigene Anfragen, neueste zuerst.
  func myRequests(limit: Int = 20) async throws -> [Media] {
    let a = try await req("/request?take=\(limit)&skip=0&filter=all&sort=added&requestedBy=\(userId)")["results"].list
    let l = await alle(a) { r -> Media? in
      let media = r["media"], type = media["mediaType"].str ?? r["type"].str ?? ""
      guard var d = try? await self.req("/\(type)/\(media["tmdbId"].int ?? 0)?language=de").map else { return nil }
      if J(d["mediaInfo"]).da == false { d["mediaInfo"] = media.v }
      let m = self.parse(J(d), type, nil)
      m?.requestStatus = r["status"].int
      return m
    }
    var seen = Set<String>()
    return l.compactMap { $0 }.filter { seen.insert($0.id).inserted }
  }

  func request(_ m: Media, seasons: [Int]? = nil, uhd: Bool = false) async throws {
    var b: [String: Any] = ["mediaId": Int(m.tmdb ?? "") ?? 0, "mediaType": art(m)]
    if m.type == "Series" { b["seasons"] = seasons ?? "all" as Any }
    if uhd { b["is4k"] = true }
    try await req("/request", "POST", body: b)
  }

  func setWatchlist(_ m: Media, _ on: Bool) async throws {
    if on {
      try await req("/watchlist", "POST", body: ["tmdbId": Int(m.tmdb ?? "") ?? 0, "mediaType": art(m), "title": m.name])
    } else {
      try await req("/watchlist/\(m.tmdb ?? "")?mediaType=\(art(m))", "DELETE")
    }
  }

  func parse(_ o: J, _ type: String? = nil, _ service: String? = nil) -> Media? {
    guard let t = o["mediaType"].str ?? type, t == "movie" || t == "tv" else { return nil }
    let tv = t == "tv"
    guard let name = o[tv ? "name" : "title"].str, !name.isEmpty else { return nil }
    func img(_ p: String?, _ size: String) -> String? { p.flatMap { $0.isEmpty ? nil : "https://image.tmdb.org/t/p/\(size)\($0)" } }
    let info = o["mediaInfo"], back = o["backdropPath"].str, poster = o["posterPath"].str
    var have = Dictionary(info["seasons"].list.map { ($0["seasonNumber"].int ?? 0, $0["status"].int ?? 1) }) { a, _ in a }
    for r in info["requests"].list where r["status"].int != 3 {
      for s in r["seasons"].list {
        let n = s["seasonNumber"].int ?? 0
        if (have[n] ?? 1) < 2 { have[n] = 2 }
      }
    }
    let m = Media(id: "seerr-\(t)-\(o["id"].int ?? 0)", type: tv ? "Series" : "Movie", name: name)
    m.year = Int((o[tv ? "firstAirDate" : "releaseDate"].str ?? "").prefix(4))
    m.overview = o["overview"].str.flatMap { $0.isEmpty ? nil : $0 }
    m.runtime = tv ? 0 : (o["runtime"].num ?? 0) * 60
    m.rating = o["voteAverage"].num
    m.genres = o["genres"].list.compactMap { $0["name"].str }
    m.people = o["credits"]["cast"].list.prefix(12).map { Person(name: $0["name"].str ?? "", role: $0["character"].str, image: img($0["profilePath"].str, "w185")) }
    m.trailer = o["relatedVideos"].list.first { $0["type"].str == "Trailer" }?["url"].str
    m.image = img(back, "w780") ?? img(poster, "w500")
    m.backdrop = img(back, "w1280") ?? img(poster, "w780")
    m.tmdb = "\(o["id"].int ?? 0)"
    m.seerr = info["status"].int ?? 1
    m.jellyfinId = info["jellyfinMediaId"].str.flatMap { $0.isEmpty ? nil : $0 }
    m.service = service
    m.seasons = o["seasons"].list.compactMap { s in
      guard let n = s["seasonNumber"].int, n > 0 else { return nil }
      return SeerrSeason(number: n, episodes: s["episodeCount"].int ?? 0, status: have[n] ?? 1)
    }
    return m
  }
}

/// Führt [f] für alle gleichzeitig aus, das Ergebnis behält die Reihenfolge.
func alle<A, B>(_ l: [A], _ f: @escaping (A) async -> B) async -> [B] {
  let t = l.map { a in Task { await f(a) } }
  var r: [B] = []
  for x in t { r.append(await x.value) }
  return r
}
