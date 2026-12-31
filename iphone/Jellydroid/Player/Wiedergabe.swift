import Foundation
import Observation

/// Was die App dem Server über die abspielbaren Formate sagt.
func profil(cast: Bool, untertitel: Bool = false) -> [String: Any] {
  func hls(_ video: String, _ audio: String, _ container: String, _ ch: Int) -> [String: Any] {
    ["Type": "Video", "Context": "Streaming", "Protocol": "hls", "Container": container, "VideoCodec": video, "AudioCodec": audio, "MaxAudioChannels": "\(ch)", "MinSegments": 1, "BreakOnNonKeyFrames": container == "ts"]
  }
  func hoechstens(_ p: String, _ v: String) -> [String: Any] { ["Condition": "LessThanEqual", "Property": p, "Value": v, "IsRequired": false] }
  func codec(_ c: String, _ b: [[String: Any]]) -> [String: Any] { ["Type": "Video", "Codec": c, "Conditions": b] }
  var subs = ["srt", "subrip", "ass", "ssa", "vtt", "webvtt", "mov_text", "ttml"].map { ["Format": $0, "Method": "External"] }
  if untertitel { subs.append(["Format": "vtt", "Method": "Hls"]) }
  subs += ["pgssub", "pgs", "dvdsub", "dvbsub"].map { ["Format": $0, "Method": "Encode"] }
  let direkt: [String: Any] = ["Type": "Video", "Container": "mp4,m4v,mov", "VideoCodec": "h264,hevc", "AudioCodec": "aac,ac3,eac3,mp3,alac,flac"]
  return [
    "Name": "Jellydroid", "MaxStreamingBitrate": 200_000_000, "MaxStaticBitrate": 200_000_000, "ContainerProfiles": [Any](), "SubtitleProfiles": subs, "DirectPlayProfiles": cast ? [] : [direkt],
    "TranscodingProfiles": [cast ? hls("h264", "aac", "ts", 2) : hls("hevc,h264", "aac,ac3,eac3", "mp4", 6)],
    "CodecProfiles": cast
      ? [codec("h264", [hoechstens("VideoLevel", "41"), hoechstens("Width", "1920"), hoechstens("VideoBitDepth", "8")])]
      : [codec("hevc", [["Condition": "EqualsAny", "Property": "VideoCodecTag", "Value": "hvc1|dvh1", "IsRequired": false]]), codec("h264", [hoechstens("VideoBitDepth", "8")])],
  ]
}

let play = Play()

/// Laufende Wiedergabe auf diesem iPhone, über AirPlay oder auf einem Chromecast.
/// Der Jellydroid-Fernseher spielt selbst, siehe Tv.
@Observable
final class Play {
  private(set) var item: Media?
  private(set) var source: Source?
  private(set) var episodes: [Media] = []
  private(set) var pos = 0.0
  private(set) var dur = 0.0
  private(set) var buf = 0.0
  private(set) var playing = false
  private(set) var loading = false
  private(set) var ended = false
  private(set) var pip = false
  private(set) var error: String?

  private(set) var airplay = false
  private(set) var airplayName = "AirPlay"
  private(set) var chromecast: Found?
  var far: Bool { airplay || chromecast != nil }
  var active: Bool { item != nil }

  private(set) var quality = 0
  private(set) var audio = -1
  private(set) var sub = -1
  private(set) var tempo = 2
  private(set) var zoom = 3
  static let speeds = [0.5, 0.75, 1, 1.25, 1.5, 2], zooms = [70, 80, 90, 100, 110, 125, 133, 150]
  private(set) var audios: [Track] = []
  private(set) var subs: [Track] = []
  private var lines: [Zeitzeile] = []
  private(set) var intro: Segment?
  private(set) var outro: Segment?
  private(set) var trick: Trickplay?
  private(set) var local: Download?
  private(set) var introDone = false

  private(set) var sleep = 0
  static let sleeps = ["Aus", "15 Min", "30 Min", "60 Min", "Ende des Titels"]
  @ObservationIgnored private var schlaf: Task<Void, Never>?

  /// Die Player-Seite soll sich öffnen, zum Beispiel nach "Bild in Bild".
  @ObservationIgnored var onRestore: (() -> Void)?
  @ObservationIgnored var onRoute: ((String) -> Void)?
  /// Bild in Bild wurde geschlossen.
  @ObservationIgnored var onPipEnd: (() -> Void)?

  @ObservationIgnored private var run = 0
  @ObservationIgnored private var gemeldet = Date.distantPast
  @ObservationIgnored private var castTakt: Task<Void, Never>?
  @ObservationIgnored private var ersatz = false
  /// Der Player hat den aktuellen Titel geöffnet. Davor meldet er noch den alten.
  @ObservationIgnored private var offen = false

  func start() {
    spieler.melde = { [weak self] in self?.ereignis($0) }
    cast.onEnd = { [weak self] fertig in
      guard let self, chromecast != nil else { return }
      pos = cast.position > 0 ? cast.position : pos
      Task { if fertig { await self.fertig() } else { await self.stop() } }
    }
  }

  var line: String? { lines.isEmpty || airplay ? nil : Srt.at(lines, pos) }
  var rest: Double { max(0, dur - pos) }

  func neighbour(_ d: Int) -> Media? {
    guard let m = item, m.isEpisode, let i = episodes.firstIndex(where: { $0.id == m.id }) else { return nil }
    return episodes.indices.contains(i + d) ? episodes[i + d] : nil
  }

  var inIntro: Bool { intro?.contains(pos) ?? false }
  var inOutro: Bool {
    guard dur > 0, pos > 60 else { return false }
    if let o = outro, o.end > dur - 300 { return pos >= o.start }
    return rest < 30
  }

  var qualities: [String] {
    var o = ["Original"]
    if let s = source {
      if !s.resolution.isEmpty { o.append(s.resolution) }
      if s.bitrate >= 1_000_000 { o.append("\(Int((Double(s.bitrate) / 1e6).rounded())) Mbit/s") }
    }
    return [o.joined(separator: " · ")] + Wahlen.wege.dropFirst()
  }

  var subtitle: String {
    guard let m = item else { return "" }
    return m.isEpisode ? m.subtitle : [m.year.map(String.init), m.genres.first].compactMap { $0 }.joined(separator: " · ")
  }

  /// Startet einen Titel. Serien laufen mit der nächsten Folge weiter.
  func start(_ m: Media, from: Double? = nil, on: Found? = nil, audio a: Int? = nil, sub s: Int? = nil) async throws {
    run += 1
    let r = run
    offen = false
    spieler.pause()
    beendet()
    if chromecast != nil, on == nil { await cast.stop() }
    if on != nil { spieler.close() }
    guard r == run else { return }
    chromecast = on
    if on != nil { airplay = false }
    item = m
    source = nil
    local = nil
    error = nil
    ended = false
    introDone = false
    ersatz = false
    loading = true
    playing = true
    intro = nil
    outro = nil
    trick = nil
    audios = []
    subs = []
    lines = []
    audio = a ?? -1
    sub = s ?? -2
    pos = from ?? m.position
    dur = m.runtime
    buf = 0
    quality = app.wahl.i(on != nil ? "castq" : app.wifi ? "wifi" : "cell")
    do {
      if m.type != "Series", on == nil, let d = downloads.of(m.id), d.done { return await lokal(d, r) }
      let x = try await app.jf.playable(m)
      guard r == run else { return }
      item = x
      if from == nil { pos = x.position }
      dur = x.runtime
      if x.runtime > 0, x.runtime - pos < 20 { pos = 0 }
      Task { await drumherum(x, r) }
      try await lade(r)
    } catch {
      guard r == run else { return }
      self.error = AppModell.fehler(error)
      loading = false
      playing = false
      if let c = chromecast {
        clear()
        throw Fehler("\(Cast.nameOf(c)) spielt den Titel nicht ab")
      }
    }
  }

  private func lokal(_ d: Download, _ r: Int) async {
    local = d
    audios = d.audios
    subs = d.subs
    if audio < 0 { audio = Downloads.prefAudio(audios, audios.first?.index ?? -1) }
    if sub == -2 { sub = Downloads.prefSub(subs) }
    if dur > 0, dur - pos < 20 { pos = 0 }
    await ladeUntertitel(r)
    guard r == run, let m = item else { return }
    spieler.open(downloads.path(d), start: pos, playing: true, title: m.title, line: subtitle, image: downloads.poster(d), audio: audios.count > 1 ? audios.firstIndex { $0.index == audio } ?? -1 : -1)
    richteEin()
    if let serie = m.seriesId {
      episodes = downloads.list.filter { $0.done && $0.media.seriesId == serie }.map(\.media).sorted { (($0.season ?? 0), ($0.episode ?? 0)) < (($1.season ?? 0), ($1.episode ?? 0)) }
    }
    if !app.offline { Task { await drumherum(m, r) } }
  }

  private func drumherum(_ m: Media, _ r: Int) async {
    async let folgen = m.seriesId.flatMap2 { try? await app.jf.episodes($0) }
    async let roh = try? app.jf.raw(m.id)
    async let teile = app.jf.segments(m.id)
    let (j, t) = await (roh, teile)
    guard r == run else { return }
    if let j { trick = app.jf.trickplay(j) }
    intro = t.intro
    outro = t.outro
    if let l = await folgen, r == run { episodes = l.filter { ($0.season ?? 0) > 0 || m.season == 0 } }
  }

  /// Fragt den Server nach dem Stream und übergibt ihn dem Player oder dem Chromecast.
  private func lade(_ r: Int, resume: Bool = true) async throws {
    guard let m = item else { return }
    offen = false
    let jf = app.jf, ziel = chromecast, rate = Wahlen.bitraten[quality]
    loading = true
    if let alt = source { Task { await jf.stopTranscode(alt) } }
    let prof = profil(cast: ziel != nil, untertitel: airplay)
    var s = try await jf.playback(m.id, prof, bitrate: rate, audio: audio >= 0 ? audio : nil)
    guard r == run else { return }
    audios = s.audio
    subs = s.subs
    let want = audio >= 0 ? audio : Downloads.prefAudio(audios, s.defaultAudio)
    if sub == -2 { sub = Downloads.prefSub(subs) }
    let t = subs.first { $0.index == sub }
    // Bild-Untertitel brennt der Server ein. Bei umgerechnetem Ton muss er die Tonspur kennen.
    let burn = t?.isImage == true ? t?.index : nil
    if burn != nil || (!s.direct && want != audio) {
      let alt = s
      Task { await jf.stopTranscode(alt) }
      s = try await jf.playback(m.id, prof, bitrate: rate, audio: want >= 0 ? want : nil, burnSub: burn)
      guard r == run else { return }
    }
    audio = want
    source = s
    let text = t?.isImage == false ? t : nil
    if let ziel {
      try await cast.load(ziel, url: s.url, title: m.title, line: subtitle, image: m.backdrop ?? m.image, start: pos, total: dur, subtitle: text.map { jf.subtitleUrl(m.id, s.id, $0.index, "vtt") }, play: resume)
      guard r == run else { return }
      castTakt?.cancel()
      castTakt = Task {
        while !Task.isCancelled {
          castStand()
          await Jellydroid.pause(1)
        }
      }
    } else {
      await ladeUntertitel(r)
      guard r == run else { return }
      var url = s.url
      // Bei AirPlay zeigt das Zielgerät die Untertitel, dafür kommen sie als Spur im Stream
      if airplay, let text, !s.direct {
        url = url.replacingOccurrences(of: "&Subtitle(StreamIndex|Method)=[^&]*", with: "", options: .regularExpression) + "&SubtitleStreamIndex=\(text.index)&SubtitleMethod=Hls"
      }
      guard let u = URL(string: url) else { throw Fehler("Titel nicht abspielbar") }
      spieler.open(u, start: pos, playing: resume, title: m.title, line: subtitle, image: m.backdrop ?? m.image, audio: s.direct && audios.count > 1 ? audios.firstIndex { $0.index == audio } ?? -1 : -1, subs: airplay && text != nil)
      richteEin()
    }
    playing = resume
    melde("", sofort: true)
  }

  private func richteEin() {
    offen = true
    spieler.tempo(Self.speeds[tempo])
    spieler.vonSelbst(app.wahl.b("pip"))
  }

  private func ladeUntertitel(_ r: Int) async {
    lines = []
    guard let t = subs.first(where: { $0.index == sub }), !t.isImage, let m = item else { return }
    let s: String?
    if let d = local { s = try? String(contentsOf: downloads.folder(d).appending(path: "\(t.index).srt"), encoding: .utf8) } else { s = try? await app.jf.subtitle(m.id, source?.id ?? "", t.index) }
    if r == run, let s { lines = Srt.parse(s) }
  }

  private func ereignis(_ e: Spieler.Ereignis) {
    if case .ausgang(let n) = e { onRoute?(n) }
    if case .bildInBild(let an) = e {
      let war = pip
      pip = an
      if war, !an { onPipEnd?() }
    }
    guard item != nil, chromecast == nil else { return }
    switch e {
    case .stand(let p, let d, let b, let an, let laedt):
      guard offen else { return }
      let war = playing
      pos = p
      if d > 1 { dur = d }
      buf = b
      playing = an
      loading = laedt
      if war != playing { melde("/Progress", sofort: true) }
      takt()
    case .ende where offen: Task { await fertig() }
    case .fehler where offen: Task { await gescheitert() }
    case .zurueck: onRestore?()
    case .airplay(let an, let name):
      airplayName = name
      if airplay != an {
        airplay = an
        // Untertitel wandern zwischen App und Zielgerät
        if sub >= 0, local == nil, source != nil { neuLaden() }
      }
    default: break
    }
  }

  /// Spielt das iPhone eine Datei doch nicht ab, rechnet der Server sie um.
  private func gescheitert() async {
    if source?.direct == true, !ersatz, quality == 0 {
      ersatz = true
      quality = 1
      run += 1
      let r = run
      do { return try await lade(r) } catch { if r != run { return } }
    }
    error = "Der Titel lässt sich nicht abspielen"
    loading = false
    playing = false
  }

  private func castStand() {
    guard chromecast != nil, cast.active else { return }
    pos = cast.position
    if cast.duration > 0 { dur = cast.duration }
    playing = cast.playing
    loading = cast.loading
    takt()
  }

  private func takt() {
    if playing, !loading { melde("/Progress") }
    if inIntro, !introDone, app.wahl.b("intro") { skipIntro() }
  }

  func skipIntro() {
    introDone = true
    if let i = intro { seek(i.end) }
  }

  private func melde(_ ev: String, sofort: Bool = false) {
    guard let m = item, sofort || Date().timeIntervalSince(gemeldet) > 10 else { return }
    if let s = source {
      gemeldet = Date()
      m.position = pos
      let p = pos, an = playing, a = audio, u = sub
      Task { try? await app.jf.report(ev, m.id, s, p, paused: !an, audio: a >= 0 ? a : nil, sub: u >= 0 ? u : nil) }
    } else if local != nil, Date().timeIntervalSince(gemeldet) > 10 {
      gemeldet = Date()
      downloads.position(m.id, pos, dur)
    }
  }

  /// Letzte Stelle melden, bevor etwas anderes läuft oder Schluss ist.
  private func beendet() {
    castTakt?.cancel()
    guard let m = item else { return }
    let p = pos
    m.position = dur > 0 && p > dur * 0.95 ? 0 : p
    if local != nil {
      downloads.position(m.id, p, dur)
      Task { await downloads.sync() }
    } else if let s = source {
      Task {
        try? await app.jf.report("/Stopped", m.id, s, p)
        await app.jf.stopTranscode(s)
      }
    }
    app.watched()
    source = nil
    local = nil
  }

  private func fertig() async {
    guard let m = item, !ended else { return }
    ended = true
    pos = dur
    playing = false
    let nx = neighbour(1)
    Task { await downloads.after(m) }
    if sleep == 4 {
      sleep = 0
      return
    }
    if let nx, app.wahl.b("next") {
      try? await start(nx, from: 0, on: chromecast)
      return
    }
    if far {
      await stop()
      return
    }
    beendet()
  }

  // MARK: Bedienen

  func toggle() {
    if ended, let m = item {
      Task { try? await start(m, from: 0, on: chromecast) }
      return
    }
    playing.toggle()
    if chromecast != nil {
      Task { try? await cast.toggle() }
    } else if playing {
      spieler.play()
    } else {
      spieler.pause()
    }
  }

  func seek(_ s: Double) {
    var p = max(0, s)
    if dur > 0 { p = min(p, dur - 1) }
    pos = p
    ended = false
    if chromecast != nil { Task { try? await cast.seek(p) } } else { spieler.seek(p) }
    Task {
      await Jellydroid.pause(0.6)
      melde("/Progress", sofort: true)
    }
  }

  func jump(_ s: Double) { seek(pos + s) }

  func go(_ d: Int) {
    if let n = neighbour(d) { Task { try? await start(n, from: 0, on: chromecast) } }
  }

  private func neuLaden() {
    run += 1
    let r = run, an = playing
    Task {
      do { try await lade(r, resume: an) } catch {
        guard r == run else { return }
        self.error = AppModell.fehler(error)
        loading = false
      }
    }
  }

  func setQuality(_ i: Int) {
    quality = i
    if local == nil { neuLaden() }
  }

  func setAudio(_ index: Int) {
    audio = index
    if chromecast == nil, local != nil || source?.direct == true {
      spieler.tonspur(audios.firstIndex { $0.index == index } ?? -1)
      melde("/Progress", sofort: true)
    } else {
      neuLaden()
    }
  }

  func setSub(_ index: Int) {
    func bild(_ i: Int) -> Bool { subs.first { $0.index == i }?.isImage == true }
    let neu = local == nil && (far || bild(sub) || bild(index))
    sub = index
    if neu {
      neuLaden()
    } else {
      let r = run
      Task { await ladeUntertitel(r) }
    }
  }

  func setTempo(_ d: Int) {
    tempo = min(Self.speeds.count - 1, max(0, tempo + d))
    spieler.tempo(Self.speeds[tempo])
  }

  func setZoom(_ d: Int) { zoom = min(Self.zooms.count - 1, max(0, zoom + d)) }

  func setSleep(_ i: Int) {
    sleep = i
    schlaf?.cancel()
    guard (1...3).contains(i) else { return }
    schlaf = Task {
      await Jellydroid.pause([0, 900, 1800, 3600][i])
      guard !Task.isCancelled else { return }
      sleep = 0
      if playing { toggle() }
    }
  }

  /// Beendet die Wiedergabe und gibt die Stelle zurück.
  @discardableResult
  func stop() async -> (titel: Media, pos: Double, audio: Int, sub: Int)? {
    let m = item, p = pos, a = audio, s = sub, c = chromecast != nil
    run += 1
    beendet()
    spieler.close()
    clear()
    if c { await cast.stop() }
    return m.map { ($0, p, a, s) }
  }

  func clear() {
    schlaf?.cancel()
    castTakt?.cancel()
    sleep = 0
    item = nil
    source = nil
    local = nil
    chromecast = nil
    airplay = false
    pip = false
    playing = false
    loading = false
    ersatz = false
    ended = false
    error = nil
    lines = []
    episodes = []
    tempo = 2
    zoom = 3
  }

  /// Kachel mit dem Vorschaubild zur Stelle [p].
  func vorschau(_ p: Double) -> (url: String, x: Int, y: Int, t: Trickplay)? {
    guard let t = trick, let m = item, local == nil else { return nil }
    let n = min(t.count - 1, Int(p / t.interval)), per = t.cols * t.rows, i = n % per
    return (app.jf.trickplayTile(m.id, t, n / per), i % t.cols, i / t.cols, t)
  }
}

extension Optional {
  /// Wie flatMap, aber für Wartendes.
  func flatMap2<B>(_ f: (Wrapped) async -> B?) async -> B? {
    guard let self else { return nil }
    return await f(self)
  }
}
