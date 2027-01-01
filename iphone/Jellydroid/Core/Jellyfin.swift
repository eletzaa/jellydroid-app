import Foundation
import Observation

let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"

/// Jellyfin access: sign-in, library, playback info. Address and token stay on the device.
@Observable
final class Jellyfin {
  /// Counts sign-ins and sign-outs, because the keychain does not report them.
  private var changeCount = 0
  var url = Store.string("jf.url") ?? ""
  var token: String? { Store.secret("jf.token") }
  var userId: String? { Store.string("jf.user") }
  private var u: String { userId ?? "" }
  var userName: String {
    _ = changeCount
    return Store.string("jf.name") ?? ""
  }
  var loggedIn: Bool {
    _ = changeCount
    return !url.isEmpty && token != nil && userId != nil
  }

  /// Called when the server no longer accepts the token.
  @ObservationIgnored var onLoggedOut: (() -> Void)?

  var headers: [String: String] {
    ["Authorization": "MediaBrowser Client=\"Jellydroid\", Device=\"iPhone\", DeviceId=\"\(Store.deviceId)\", Version=\"\(appVersion)\"" + (token.map { ", Token=\"\($0)\"" } ?? "")]
  }

  @discardableResult
  private func req(_ path: String, _ method: String = "GET", body: Any? = nil, base: String? = nil) async throws -> J {
    do {
      return try await send(method, (base ?? url) + path, headers: headers, body: body).json
    } catch let e as HttpError {
      if e.code == 401, base == nil, loggedIn {
        logout()
        onLoggedOut?()
      }
      throw e
    }
  }

  // MARK: Sign-in

  /// Checks the address and returns the name of the server.
  @discardableResult
  func probe(_ address: String) async throws -> String {
    let u = cleanUrl(address)
    do { return try await attempt(u) } catch {
      // Without a scheme try https first, then http
      if address.contains("://") { throw error }
      return try await attempt(otherScheme(u))
    }
  }

  private func attempt(_ u: String) async throws -> String {
    let j = try await req("/System/Info/Public", base: u)
    guard j["Id"].exists else { throw UnexpectedServer() }
    if u != url {
      logout()
      url = u
      Store.set("jf.url", u)
    }
    return j["ServerName"].str ?? "Jellyfin"
  }

  func quickStart() async throws -> (code: String, secret: String) {
    let j = try await req("/QuickConnect/Initiate", "POST")
    return (j["Code"].str ?? "", j["Secret"].str ?? "")
  }

  func quickCheck(_ secret: String) async throws -> Bool { try await req("/QuickConnect/Connect?secret=\(enc(secret))")["Authenticated"].bool }
  func quickFinish(_ secret: String) async throws { try signIn(await req("/Users/AuthenticateWithQuickConnect", "POST", body: ["Secret": secret])) }
  func login(_ user: String, _ password: String) async throws { try signIn(await req("/Users/AuthenticateByName", "POST", body: ["Username": user, "Pw": password])) }

  /// Approves a Quick Connect code for the signed-in user (for Seerr and the TV).
  func quickApprove(_ code: String) async throws { try await req("/QuickConnect/Authorize?code=\(enc(code))&userId=\(u)", "POST") }

  private func signIn(_ j: J) throws {
    guard let t = j["AccessToken"].str, let id = j["User"]["Id"].str else { throw UnexpectedServer() }
    Store.setSecret("jf.token", t)
    Store.set("jf.user", id)
    Store.set("jf.name", j["User"]["Name"].str ?? "")
    changeCount += 1
  }

  func logout() {
    Store.setSecret("jf.token", nil)
    Store.set("jf.user", nil)
    changeCount += 1
  }

  /// Signs the app out on the server too.
  func logoutServer() async {
    if loggedIn { _ = try? await send("POST", url + "/Sessions/Logout", headers: headers, timeout: 4) }
    logout()
  }

  /// Other profiles of the server, as far as they are public.
  func publicUsers() async throws -> [(id: String, name: String)] { try await req("/Users/Public").list.map { ($0["Id"].str ?? "", $0["Name"].str ?? "") } }

  func profileImage(_ id: String?) -> String? { id.map { "\(url)/Users/\($0)/Images/Primary?maxWidth=200" } }

  // MARK: Library

  private static let fields = "Overview,Genres,ProviderIds,RemoteTrailers,People,ChildCount,RecursiveItemCount"
  private static let img = "&EnableImageTypes=Thumb,Backdrop,Primary&ImageTypeLimit=1"
  private var extra: String { "&Fields=\(Self.fields)\(Self.img)" }

  private func items(_ path: String) async throws -> [Media] {
    let j = try await req(path)
    return (j.map != nil ? j["Items"] : j).list.map(parse)
  }

  /// Continue watching: started titles, then next episodes. Only the latest episode per series.
  func continueWatching() async throws -> [Media] {
    async let b = try? nextUp()
    var a: [Media]
    do { a = try await items("/UserItems/Resume?userId=\(u)&Limit=24&MediaTypes=Video\(extra)") } catch { a = try await items("/Users/\(u)/Items/Resume?Limit=24&MediaTypes=Video\(extra)") }
    a = a.filter { $0.runtime - $0.position > 60 }
    let l = a + (await b ?? [])
    func sortNumber(_ m: Media) -> Int { (m.season ?? 0) * 10000 + (m.episode ?? 0) }
    var newest: [String: Media] = [:], seen = Set<String>()
    for m in l { if let s = m.seriesId, newest[s].map({ sortNumber(m) > sortNumber($0) }) ?? true { newest[s] = m } }
    return Array(l.filter { seen.insert($0.seriesId ?? $0.id).inserted }.map { $0.seriesId.flatMap { newest[$0] } ?? $0 }.prefix(20))
  }

  func nextUp() async throws -> [Media] { try await items("/Shows/NextUp?UserId=\(u)&Limit=24\(extra)&EnableResumable=false") }

  func latest(limit: Int = 20) async throws -> [Media] {
    try await items("/Users/\(u)/Items?IncludeItemTypes=Movie,Series&Recursive=true&SortBy=DateCreated&SortOrder=Descending&Limit=\(limit)\(extra)")
  }

  /// Recently added episodes, for notifications.
  func latestEpisodes() async throws -> [Media] { try await items("/Users/\(u)/Items?IncludeItemTypes=Episode&Recursive=true&SortBy=DateCreated&SortOrder=Descending&Limit=40&IsMissing=false") }

  private static let sorts = ["SortName&SortOrder=Ascending", "DateCreated,SortName&SortOrder=Descending", "CommunityRating,SortName&SortOrder=Descending"]

  func library(_ type: String, sort: Int = 0, unseen: Bool = false, favorites: Bool = false, start: Int = 0, limit: Int = 60) async throws -> ([Media], Int) {
    let j = try await req("/Users/\(u)/Items?IncludeItemTypes=\(type)&Recursive=true&SortBy=\(Self.sorts[sort])\(unseen ? "&IsPlayed=false" : "")\(favorites ? "&IsFavorite=true" : "")&StartIndex=\(start)&Limit=\(limit)\(extra)")
    return (j["Items"].list.map(parse), j["TotalRecordCount"].int ?? 0)
  }

  func boxItems(_ id: String) async throws -> [Media] { try await items("/Users/\(u)/Items?ParentId=\(id)&SortBy=PremiereDate,SortName\(extra)") }

  func byGenre(_ g: String) async throws -> [Media] {
    try await items("/Users/\(u)/Items?Genres=\(enc(g))&IncludeItemTypes=Movie,Series&Recursive=true&SortBy=CommunityRating,SortName&SortOrder=Descending&Limit=24\(extra)")
  }

  func genres() async throws -> [String] {
    let j = try await req("/Genres?UserId=\(u)&IncludeItemTypes=Movie,Series&Recursive=true&Fields=ItemCounts")
    return j["Items"].list.map { ($0["Name"].str ?? "", ($0["MovieCount"].int ?? 0) + ($0["SeriesCount"].int ?? 0)) }.sorted { $0.1 > $1.1 }.map(\.0).filter { !$0.isEmpty }
  }

  func search(_ q: String) async throws -> [Media] {
    let commonQuery = "&IncludeItemTypes=Movie,Series&Recursive=true&Limit=30\(extra)"
    async let name = items("/Users/\(u)/Items?searchTerm=\(enc(q))\(commonQuery)")
    async let person = try? items("/Users/\(u)/Items?Person=\(enc(q))\(commonQuery)")
    async let genre = try? items("/Users/\(u)/Items?Genres=\(enc(q))\(commonQuery)")
    var seen = Set<String>()
    let l = try await name + (await person ?? []) + (await genre ?? [])
    return l.filter { seen.insert($0.id).inserted }
  }

  func item(_ id: String) async throws -> Media { parse(try await req("/Users/\(u)/Items/\(id)")) }
  func raw(_ id: String) async throws -> J { try await req("/Users/\(u)/Items/\(id)?Fields=Trickplay,MediaSources,Chapters") }
  func similar(_ id: String) async throws -> [Media] { try await items("/Items/\(id)/Similar?UserId=\(u)&Limit=12\(extra)") }
  func episodes(_ seriesId: String) async throws -> [Media] { try await items("/Shows/\(seriesId)/Episodes?UserId=\(u)&Fields=Overview&IsMissing=false\(Self.img)") }

  /// Files of all episodes of a series, for the download size.
  func sources(_ seriesId: String) async throws -> [String: Source] {
    let j = try await req("/Shows/\(seriesId)/Episodes?UserId=\(u)&Fields=MediaSources&IsMissing=false")
    var r: [String: Source] = [:]
    for o in j["Items"].list {
      if let id = o["Id"].str, let s = o["MediaSources"].list.first { r[id] = try? parseSource(id, s) }
    }
    return r
  }

  /// For a series the episode to continue with.
  func playable(_ m: Media) async throws -> Media {
    let id = m.isSeerr ? m.jellyfinId ?? "" : m.id
    if m.type != "Series" { return m.isSeerr ? try await item(id) : m }
    if let n = try await items("/Shows/NextUp?UserId=\(u)&SeriesId=\(id)&Limit=1&EnableResumable=true\(extra)").first { return n }
    guard let e = try await episodes(id).first(where: { ($0.season ?? 0) > 0 }) else { throw UserError("Keine Folgen gefunden") }
    return e
  }

  func setPlayed(_ id: String, _ on: Bool) async throws { try await req("/Users/\(u)/PlayedItems/\(id)", on ? "POST" : "DELETE") }
  func setFavorite(_ id: String, _ on: Bool) async throws { try await req("/Users/\(u)/FavoriteItems/\(id)", on ? "POST" : "DELETE") }

  func image(_ id: String, _ type: String, _ width: Int = 720) -> String { "\(url)/Items/\(id)/Images/\(type)?maxWidth=\(width)&quality=85" }

  func parse(_ o: J) -> Media {
    let id = o["Id"].str ?? "", type = o["Type"].str ?? "", tags = o["ImageTags"]
    let backdrop = !o["BackdropImageTags"].list.isEmpty ? image(id, "Backdrop", 1280) : o["ParentBackdropItemId"].str.map { image($0, "Backdrop", 1280) }
    let thumb: String?
    if type == "Episode", tags["Primary"].exists {
      thumb = image(id, "Primary", 560)
    } else if tags["Thumb"].exists {
      thumb = image(id, "Thumb", 560)
    } else {
      thumb = backdrop?.replacingOccurrences(of: "maxWidth=1280", with: "maxWidth=560") ?? o["ParentThumbItemId"].str.map { image($0, "Thumb", 560) } ?? (tags["Primary"].exists ? image(id, "Primary", 560) : nil)
    }
    let ud = o["UserData"], m = Media(id: id, type: type, name: o["Name"].str ?? "")
    m.seriesName = o["SeriesName"].str
    m.seriesId = o["SeriesId"].str
    m.seasonId = o["SeasonId"].str
    m.season = o["ParentIndexNumber"].int
    m.episode = o["IndexNumber"].int
    m.year = o["ProductionYear"].int
    m.overview = o["Overview"].str
    m.runtime = (o["RunTimeTicks"].num ?? 0) / 1e7
    m.position = (ud["PlaybackPositionTicks"].num ?? 0) / 1e7
    m.played = ud["Played"].bool
    m.favorite = ud["IsFavorite"].bool
    m.rating = o["CommunityRating"].num
    m.fsk = o["OfficialRating"].str.flatMap { $0.isEmpty ? nil : $0.replacingOccurrences(of: #"(?i)^(DE-|de/)?(FSK[ -]?)?(\d+)$"#, with: "FSK $3", options: .regularExpression) }
    m.genres = o["Genres"].list.compactMap(\.str)
    m.people = o["People"].list.filter { $0["Type"].str == "Actor" }.prefix(12).map { p in
      Person(name: p["Name"].str ?? "", role: p["Role"].str, image: p["PrimaryImageTag"].exists ? image(p["Id"].str ?? "", "Primary", 200) : nil)
    }
    m.trailer = o["RemoteTrailers"][0]["Url"].str
    m.image = thumb ?? backdrop
    m.backdrop = backdrop ?? thumb
    m.tmdb = o["ProviderIds"]["Tmdb"].str
    m.childCount = o["ChildCount"].int
    return m
  }

  // MARK: Playback

  /// Asks Jellyfin how to stream. [bitrate] nil = original.
  /// Image subtitles cannot be loaded as text, the server burns them in.
  func playback(_ id: String, _ profile: [String: Any], bitrate: Int? = nil, audio: Int? = nil, burnSub: Int? = nil) async throws -> Source {
    let isOriginal = bitrate == nil && burnSub == nil
    var b: [String: Any] = [
      "UserId": u, "DeviceProfile": profile, "MaxStreamingBitrate": bitrate ?? 200_000_000, "EnableDirectPlay": isOriginal, "EnableDirectStream": bitrate == nil, "EnableTranscoding": true,
      "AllowVideoStreamCopy": bitrate == nil, "AllowAudioStreamCopy": true, "AutoOpenLiveStream": true, "SubtitleStreamIndex": burnSub ?? -1,
    ]
    b["AudioStreamIndex"] = audio
    let j = try await req("/Items/\(id)/PlaybackInfo?userId=\(u)", "POST", body: b)
    guard let s = j["MediaSources"].list.first else {
      throw UserError(["NotAllowed": "Wiedergabe auf dem Server nicht erlaubt", "RateLimitExceeded": "Server ausgelastet"][j["ErrorCode"].str ?? ""] ?? "Titel nicht abspielbar")
    }
    return try parseSource(id, s, session: j["PlaySessionId"].str, allowDirect: isOriginal)
  }

  func parseSource(_ id: String, _ ms: J, session: String? = nil, allowDirect: Bool = true) throws -> Source {
    let direct = allowDirect && ms["SupportsDirectPlay"].bool, trans = ms["TranscodingUrl"].str
    if !direct, trans == nil, session != nil { throw UserError("Titel nicht abspielbar") }
    let streams = ms["MediaStreams"].list, v = streams.first { $0["Type"].str == "Video" } ?? J(nil), sid = ms["Id"].str ?? ""
    let directURL = "\(url)/Videos/\(id)/stream?static=true&mediaSourceId=\(sid)&deviceId=\(Store.deviceId)\(session.map { "&playSessionId=\($0)" } ?? "")&ApiKey=\(token ?? "")"
    return Source(
      id: sid, url: direct ? directURL : trans.map { url + $0 } ?? directURL, direct: direct, session: session, container: (ms["Container"].str ?? "").uppercased(), size: ms["Size"].int ?? 0, bitrate: ms["Bitrate"].int ?? 0,
      width: v["Width"].int ?? 0, height: v["Height"].int ?? 0, video: (v["Codec"].str ?? "").uppercased(), range: Self.range(v["VideoRangeType"].str),
      audio: streams.filter { $0["Type"].str == "Audio" }.map(track), subs: streams.filter { $0["Type"].str == "Subtitle" }.map(track),
      defaultAudio: ms["DefaultAudioStreamIndex"].int ?? -1, defaultSub: ms["DefaultSubtitleStreamIndex"].int ?? -1)
  }

  private static func range(_ r: String?) -> String? {
    guard let r else { return nil }
    return r.hasPrefix("DOVI") ? "Dolby Vision" : ["HDR10Plus": "HDR10+", "HDR10": "HDR10", "HLG": "HLG"][r]
  }

  private static let langs = [
    "ger": "Deutsch", "deu": "Deutsch", "de": "Deutsch", "eng": "Englisch", "en": "Englisch", "fre": "Französisch", "fra": "Französisch", "spa": "Spanisch", "ita": "Italienisch", "jpn": "Japanisch", "tur": "Türkisch",
    "pol": "Polnisch", "rus": "Russisch", "dut": "Niederländisch", "nld": "Niederländisch", "swe": "Schwedisch", "dan": "Dänisch", "nor": "Norwegisch", "por": "Portugiesisch", "kor": "Koreanisch", "chi": "Chinesisch", "zho": "Chinesisch",
  ]

  private func track(_ s: J) -> Track {
    let lang = s["Language"].str, codec = (s["Codec"].str ?? "").lowercased(), title = s["Title"].str ?? "", sortNumber = s["Index"].int ?? 0
    let name = lang.flatMap { Self.langs[$0] } ?? (title.isEmpty ? s["DisplayTitle"].str ?? lang ?? "Spur \(sortNumber)" : title), ch = s["Channels"].int ?? 0
    let label: String
    if s["Type"].str == "Audio" {
      let everything = "\(title) \(s["Profile"].str ?? "") \(s["DisplayTitle"].str ?? "")"
      let fmt = everything.contains("Atmos") ? "Dolby Atmos" : ["truehd": "Dolby TrueHD", "eac3": "Dolby Digital+", "ac3": "Dolby Digital", "dts": "DTS"][codec] ?? codec.uppercased()
      let chs = ch == 0 ? "" : " " + ([1: "Mono", 2: "Stereo", 6: "5.1", 8: "7.1"][ch] ?? "\(ch) Kanäle")
      label = "\(name) · \(fmt)\(chs)"
    } else {
      let sdh = s["IsHearingImpaired"].bool || title.uppercased().contains("SDH")
      label = [name, s["IsForced"].bool ? "erzwungen" : nil, sdh ? "für Hörgeschädigte" : nil].compactMap { $0 }.joined(separator: " · ")
    }
    return Track(index: sortNumber, label: label, codec: codec, language: lang, channels: ch, isDefault: s["IsDefault"].bool, forced: s["IsForced"].bool, external: s["IsExternal"].bool)
  }

  func subtitleUrl(_ id: String, _ source: String, _ index: Int, _ ext: String = "srt") -> String { "\(url)/Videos/\(id)/\(source)/Subtitles/\(index)/0/Stream.\(ext)?ApiKey=\(token ?? "")" }
  func subtitle(_ id: String, _ source: String, _ index: Int) async throws -> String { try await send("GET", subtitleUrl(id, source, index), headers: headers, timeout: 60).body }

  func trickplay(_ raw: J) -> Trickplay? {
    guard let by = raw["Trickplay"].map?.values.first as? [String: Any] else { return nil }
    let w = by.keys.compactMap(Int.init).sorted()
    guard let b = w.first(where: { $0 >= 300 }) ?? w.last else { return nil }
    let i = J(by["\(b)"])
    guard let tileWidth = i["Width"].int, let tileHeight = i["Height"].int, let c = i["TileWidth"].int, let r = i["TileHeight"].int, let n = i["ThumbnailCount"].int, let t = i["Interval"].num, tileWidth > 0, c > 0, r > 0, n > 0, t > 0 else { return nil }
    return Trickplay(width: tileWidth, height: tileHeight, cols: c, rows: r, count: n, interval: t / 1000)
  }

  func trickplayTile(_ id: String, _ t: Trickplay, _ n: Int) -> String { "\(url)/Videos/\(id)/Trickplay/\(t.width)/\(n).jpg?ApiKey=\(token ?? "")" }

  func segments(_ id: String) async -> (intro: Segment?, outro: Segment?) {
    guard let a = try? await req("/MediaSegments/\(id)?includeSegmentTypes=Intro&includeSegmentTypes=Outro")["Items"].list else { return (nil, nil) }
    func seg(_ t: String) -> Segment? { a.first { $0["Type"].str == t }.map { Segment(start: ($0["StartTicks"].num ?? 0) / 1e7, end: ($0["EndTicks"].num ?? 0) / 1e7) } }
    return (seg("Intro"), seg("Outro"))
  }

  /// [event]: "" = started, "/Progress", "/Stopped"
  func report(_ event: String, _ id: String, _ s: Source, _ pos: Double, paused: Bool = false, audio: Int? = nil, sub: Int? = nil) async throws {
    var b: [String: Any] = ["ItemId": id, "MediaSourceId": s.id, "PositionTicks": Int(pos * 1e7), "IsPaused": paused, "CanSeek": true, "PlayMethod": s.direct ? "DirectPlay" : "Transcode"]
    b["PlaySessionId"] = s.session
    b["AudioStreamIndex"] = audio
    b["SubtitleStreamIndex"] = sub
    try await req("/Sessions/Playing\(event)", "POST", body: b)
  }

  /// Stops a running transcode on the server.
  func stopTranscode(_ s: Source) async {
    guard !s.direct, let id = s.session else { return }
    _ = try? await req("/Videos/ActiveEncodings?deviceId=\(Store.deviceId)&playSessionId=\(id)", "DELETE")
  }

  /// Saves a position without a running session, for example after watching a download without internet.
  func savePosition(_ id: String, _ pos: Double, _ total: Double) async throws {
    if total > 0, pos > total * 0.9 { return try await setPlayed(id, true) }
    try await req("/UserItems/\(id)/UserData?userId=\(u)", "POST", body: ["PlaybackPositionTicks": Int(pos * 1e7), "LastPlayedDate": ISO8601DateFormatter().string(from: Date())])
  }
}
