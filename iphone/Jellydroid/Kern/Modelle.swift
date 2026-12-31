import Foundation
import Observation

/// Film, Serie, Folge oder Sammlung aus Jellyfin, dazu Titel aus Seerr, die in der Mediathek noch fehlen.
/// Zeiten sind Sekunden.
@Observable
final class Media: Identifiable {
  let id: String
  let type: String
  let name: String
  var seriesName: String?
  var seriesId: String?
  var seasonId: String?
  var season: Int?
  var episode: Int?
  var year: Int?
  var overview: String?
  var runtime = 0.0
  var position = 0.0
  var played = false
  var favorite = false
  var rating: Double?
  var fsk: String?
  var genres: [String] = []
  var people: [Person] = []
  var trailer: String?
  var image: String?
  var backdrop: String?
  var tmdb: String?

  /// Nur bei Seerr-Titeln: 1 unbekannt, 2 angefragt, 3 in Arbeit, 4 teilweise, 5 verfügbar.
  var seerr: Int?

  /// Eigene Anfrage: 1 wartet auf Freigabe, 2 freigegeben, 3 abgelehnt.
  var requestStatus: Int?
  var jellyfinId: String?
  var childCount: Int?

  /// Streamingdienst, bei dem der Titel im Abo läuft.
  var service: String?
  var seasons: [SeerrSeason] = []

  init(id: String, type: String, name: String) {
    self.id = id
    self.type = type
    self.name = name
  }

  var isSeerr: Bool { seerr != nil }

  /// Aus Seerr, aber schon in der Mediathek.
  var inLibrary: Bool { !isSeerr || (jellyfinId != nil && (seerr ?? 0) >= 4) }
  var isEpisode: Bool { type == "Episode" }
  var isSeries: Bool { type == "Series" || type == "Episode" }
  var title: String { seriesName ?? name }
  var label: String? {
    guard isEpisode, let s = season, let e = episode else { return nil }
    return "S\(s) · F\(e)"
  }
  var progress: Double { runtime < 1 ? 0 : min(1, max(0, position / runtime)) }
  var restMin: Int { Int(((runtime - position) / 60).rounded(.up)) }
  var minuten: Int { Int(runtime / 60) }

  var statusLabel: String? {
    guard let s = seerr else { return nil }
    if s >= 5 { return "Verfügbar" }
    if s == 4 { return "Teilweise verfügbar" }
    if requestStatus == 3 { return "Abgelehnt" }
    if s == 3 { return "Wird geladen" }
    return s == 2 || requestStatus == 1 ? "Angefragt" : nil
  }

  var subtitle: String {
    if isEpisode { return [label, name].compactMap { $0 }.joined(separator: " · ") }
    return [
      isSeerr && !inLibrary ? statusLabel : nil,
      year.map(String.init),
      minuten > 0 && type == "Movie" ? "\(minuten) Min" : nil,
      genres.first,
    ].compactMap { $0 }.joined(separator: " · ")
  }

  var kind: String { [isSeries ? "Serie" : "Film", year.map(String.init)].compactMap { $0 }.joined(separator: " · ") }

  /// Gleiches Format wie die frühere Flutter-App, damit gespeicherte Downloads und Merkliste weiter gelten.
  var json: [String: Any] {
    var j: [String: Any] = ["id": id, "type": type, "name": name, "runtime": Int(runtime * 1000), "position": Int(position * 1000), "played": played, "genres": genres]
    j["seriesName"] = seriesName
    j["seriesId"] = seriesId
    j["seasonId"] = seasonId
    j["season"] = season
    j["episode"] = episode
    j["year"] = year
    j["overview"] = overview
    j["rating"] = rating
    j["fsk"] = fsk
    j["image"] = image
    j["backdrop"] = backdrop
    j["tmdb"] = tmdb
    return j
  }

  convenience init(json j: J) {
    self.init(id: j["id"].str ?? "", type: j["type"].str ?? "", name: j["name"].str ?? "")
    seriesName = j["seriesName"].str
    seriesId = j["seriesId"].str
    seasonId = j["seasonId"].str
    season = j["season"].int
    episode = j["episode"].int
    year = j["year"].int
    overview = j["overview"].str
    runtime = (j["runtime"].num ?? 0) / 1000
    position = (j["position"].num ?? 0) / 1000
    played = j["played"].bool
    rating = j["rating"].num
    fsk = j["fsk"].str
    genres = j["genres"].list.compactMap(\.str)
    image = j["image"].str
    backdrop = j["backdrop"].str
    tmdb = j["tmdb"].str
  }
}

extension Media: Hashable {
  nonisolated static func == (a: Media, b: Media) -> Bool { a === b }
  nonisolated func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
}

struct Person: Hashable {
  let name: String
  var role: String?
  var image: String?
}

/// [status] wie bei Media.seerr.
struct SeerrSeason: Hashable {
  let number: Int
  let episodes: Int
  let status: Int
}

struct Track: Hashable {
  let index: Int
  let label: String
  var codec = ""
  var language: String?
  var channels = 0
  var isDefault = false
  var forced = false
  var external = false

  private static let bilder: Set = ["pgssub", "pgs", "dvdsub", "dvbsub", "vobsub", "hdmv_pgs_subtitle", "dvd_subtitle"]
  var isImage: Bool { Self.bilder.contains(codec) }
}

struct Trickplay {
  let width: Int, height: Int, cols: Int, rows: Int, count: Int
  let interval: Double
}

struct Segment {
  let start: Double, end: Double
  func contains(_ p: Double) -> Bool { p >= start && p < end - 1 }
}

/// Antwort von PlaybackInfo: wie gestreamt wird und welche Spuren es gibt.
struct Source {
  let id: String
  let url: String
  let direct: Bool
  var session: String?
  var container = ""
  var size = 0
  var bitrate = 0
  var width = 0
  var height = 0
  var video = ""
  var range: String?
  var audio: [Track] = []
  var subs: [Track] = []
  var defaultAudio = -1
  var defaultSub = -1

  var resolution: String {
    if width >= 3200 || height >= 1800 { return "4K" }
    if width >= 1800 || height >= 1000 { return "1080p" }
    if width >= 1200 || height >= 700 { return "720p" }
    return width > 0 ? "SD" : ""
  }
}

func clock(_ sekunden: Double) -> String {
  let s = max(0, Int(sekunden)), h = s / 3600, m = s / 60 % 60
  func zz(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
  return h > 0 ? "\(h):\(zz(m)):\(zz(s % 60))" : "\(m):\(zz(s % 60))"
}

func gigabytes(_ bytes: Int) -> String {
  bytes >= 100_000_000
    ? String(format: "%.1f", Double(bytes) / 1e9).replacingOccurrences(of: ".", with: ",") + " GB"
    : "\(Int((Double(bytes) / 1e6).rounded())) MB"
}
