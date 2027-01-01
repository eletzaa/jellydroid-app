import Foundation
import Observation

/// What the app tells the server about playable formats.
func makeProfile(cast: Bool, subtitleTracks: Bool = false) -> [String: Any] {
  func hls(_ video: String, _ audio: String, _ container: String, _ ch: Int) -> [String: Any] {
    ["Type": "Video", "Context": "Streaming", "Protocol": "hls", "Container": container, "VideoCodec": video, "AudioCodec": audio, "MaxAudioChannels": "\(ch)", "MinSegments": 1, "BreakOnNonKeyFrames": container == "ts"]
  }
  func atMost(_ p: String, _ v: String) -> [String: Any] { ["Condition": "LessThanEqual", "Property": p, "Value": v, "IsRequired": false] }
  func codec(_ c: String, _ b: [[String: Any]]) -> [String: Any] { ["Type": "Video", "Codec": c, "Conditions": b] }
  var subs = ["srt", "subrip", "ass", "ssa", "vtt", "webvtt", "mov_text", "ttml"].map { ["Format": $0, "Method": "External"] }
  if subtitleTracks { subs.append(["Format": "vtt", "Method": "Hls"]) }
  subs += ["pgssub", "pgs", "dvdsub", "dvbsub"].map { ["Format": $0, "Method": "Encode"] }
  let isDirect: [String: Any] = ["Type": "Video", "Container": "mp4,m4v,mov", "VideoCodec": "h264,hevc", "AudioCodec": "aac,ac3,eac3,mp3,alac,flac"]
  return [
    "Name": "Jellydroid", "MaxStreamingBitrate": 200_000_000, "MaxStaticBitrate": 200_000_000, "ContainerProfiles": [Any](), "SubtitleProfiles": subs, "DirectPlayProfiles": cast ? [] : [isDirect],
    "TranscodingProfiles": [cast ? hls("h264", "aac", "ts", 2) : hls("hevc,h264", "aac,ac3,eac3", "mp4", 6)],
    "CodecProfiles": cast
      ? [codec("h264", [atMost("VideoLevel", "41"), atMost("Width", "1920"), atMost("VideoBitDepth", "8")])]
      : [codec("hevc", [["Condition": "EqualsAny", "Property": "VideoCodecTag", "Value": "hvc1|dvh1", "IsRequired": false]]), codec("h264", [atMost("VideoBitDepth", "8")])],
  ]
}

let play = Play()

/// Running playback on this iPhone, over AirPlay or on a Chromecast.
/// The Jellydroid TV plays by itself, see Tv.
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
  private var lines: [TimeRow] = []
  private(set) var intro: Segment?
  private(set) var outro: Segment?
  private(set) var trickplayInfo: Trickplay?
  private(set) var local: Download?
  private(set) var introDone = false

  private(set) var sleep = 0
  static let sleeps = ["Aus", "15 Min", "30 Min", "60 Min", "Ende des Titels"]
  @ObservationIgnored private var sleepTimer: Task<Void, Never>?

  /// The player page should open, for example after "Bild in Bild".
  @ObservationIgnored var onRestore: (() -> Void)?
  @ObservationIgnored var onRoute: ((String) -> Void)?
  /// Picture in picture was closed.
  @ObservationIgnored var onPipEnd: (() -> Void)?

  @ObservationIgnored private var run = 0
  @ObservationIgnored private var lastReported = Date.distantPast
  @ObservationIgnored private var castTicker: Task<Void, Never>?
  @ObservationIgnored private var usesFallback = false
  /// The player has opened the current title. Before that it still reports the old one.
  @ObservationIgnored private var isOpen = false

  func start() {
    videoPlayer.notifyListener = { [weak self] in self?.playerEvent($0) }
    cast.onEnd = { [weak self] playbackFinished in
      guard let self, chromecast != nil else { return }
      pos = cast.position > 0 ? cast.position : pos
      Task { if playbackFinished { await self.playbackFinished() } else { await self.stop() } }
    }
  }

  var line: String? { lines.isEmpty || airplay ? nil : Srt.at(lines, pos) }
  var remaining: Double { max(0, dur - pos) }

  func neighbour(_ d: Int) -> Media? {
    guard let m = item, m.isEpisode, let i = episodes.firstIndex(where: { $0.id == m.id }) else { return nil }
    return episodes.indices.contains(i + d) ? episodes[i + d] : nil
  }

  var inIntro: Bool { intro?.contains(pos) ?? false }
  var inOutro: Bool {
    guard dur > 0, pos > 60 else { return false }
    if let o = outro, o.end > dur - 300 { return pos >= o.start }
    return remaining < 30
  }

  var qualities: [String] {
    var o = ["Original"]
    if let s = source {
      if !s.resolution.isEmpty { o.append(s.resolution) }
      if s.bitrate >= 1_000_000 { o.append("\(Int((Double(s.bitrate) / 1e6).rounded())) Mbit/s") }
    }
    return [o.joined(separator: " · ")] + Preferences.qualityOptions.dropFirst()
  }

  var subtitle: String {
    guard let m = item else { return "" }
    return m.isEpisode ? m.subtitle : [m.year.map(String.init), m.genres.first].compactMap { $0 }.joined(separator: " · ")
  }

  /// Starts a title. Series continue with the next episode.
  func start(_ m: Media, from: Double? = nil, on: Found? = nil, audio a: Int? = nil, sub s: Int? = nil) async throws {
    run += 1
    let r = run
    isOpen = false
    videoPlayer.pause()
    stoppedEarly()
    if chromecast != nil, on == nil { await cast.stop() }
    if on != nil { videoPlayer.close() }
    guard r == run else { return }
    chromecast = on
    if on != nil { airplay = false }
    item = m
    source = nil
    local = nil
    error = nil
    ended = false
    introDone = false
    usesFallback = false
    loading = true
    playing = true
    intro = nil
    outro = nil
    trickplayInfo = nil
    audios = []
    subs = []
    lines = []
    audio = a ?? -1
    sub = s ?? -2
    pos = from ?? m.position
    dur = m.runtime
    buf = 0
    quality = app.prefs.i(on != nil ? "castq" : app.wifi ? "wifi" : "cell")
    do {
      if m.type != "Series", on == nil, let d = downloads.of(m.id), d.done { return await playLocal(d, r) }
      let x = try await app.jf.playable(m)
      guard r == run else { return }
      item = x
      if from == nil { pos = x.position }
      dur = x.runtime
      if x.runtime > 0, x.runtime - pos < 20 { pos = 0 }
      Task { await loadSurroundings(x, r) }
      try await loadContent(r)
    } catch {
      guard r == run else { return }
      self.error = AppModel.failureText(error)
      loading = false
      playing = false
      if let c = chromecast {
        clear()
        throw UserError("\(Cast.nameOf(c)) spielt den Titel nicht ab")
      }
    }
  }

  private func playLocal(_ d: Download, _ r: Int) async {
    local = d
    audios = d.audios
    subs = d.subs
    if audio < 0 { audio = Downloads.prefAudio(audios, audios.first?.index ?? -1) }
    if sub == -2 { sub = Downloads.prefSub(subs) }
    if dur > 0, dur - pos < 20 { pos = 0 }
    await loadSubtitles(r)
    guard r == run, let m = item else { return }
    videoPlayer.open(downloads.path(d), start: pos, playing: true, title: m.title, line: subtitle, image: downloads.poster(d), audio: audios.count > 1 ? audios.firstIndex { $0.index == audio } ?? -1 : -1)
    configure()
    if let seriesItem = m.seriesId {
      episodes = downloads.list.filter { $0.done && $0.media.seriesId == seriesItem }.map(\.media).sorted { (($0.season ?? 0), ($0.episode ?? 0)) < (($1.season ?? 0), ($1.episode ?? 0)) }
    }
    if !app.offline { Task { await loadSurroundings(m, r) } }
  }

  private func loadSurroundings(_ m: Media, _ r: Int) async {
    async let episodeItems = m.seriesId.flatMap2 { try? await app.jf.episodes($0) }
    async let rawData = try? app.jf.raw(m.id)
    async let rawSegments = app.jf.segments(m.id)
    let (j, t) = await (rawData, rawSegments)
    guard r == run else { return }
    if let j { trickplayInfo = app.jf.trickplay(j) }
    intro = t.intro
    outro = t.outro
    if let l = await episodeItems, r == run { episodes = l.filter { ($0.season ?? 0) > 0 || m.season == 0 } }
  }

  /// Asks the server for the stream and hands it to the player or the Chromecast.
  private func loadContent(_ r: Int, resume: Bool = true) async throws {
    guard let m = item else { return }
    isOpen = false
    let jf = app.jf, playbackTarget = chromecast, rate = Preferences.bitraten[quality]
    loading = true
    if let previousValue = source { Task { await jf.stopTranscode(previousValue) } }
    let deviceProfile = makeProfile(cast: playbackTarget != nil, subtitleTracks: airplay)
    var s = try await jf.playback(m.id, deviceProfile, bitrate: rate, audio: audio >= 0 ? audio : nil)
    guard r == run else { return }
    audios = s.audio
    subs = s.subs
    let want = audio >= 0 ? audio : Downloads.prefAudio(audios, s.defaultAudio)
    if sub == -2 { sub = Downloads.prefSub(subs) }
    let t = subs.first { $0.index == sub }
    // The server burns in image subtitles. When it transcodes audio it has to know the track.
    let burn = t?.isImage == true ? t?.index : nil
    if burn != nil || (!s.direct && want != audio) {
      let previousValue = s
      Task { await jf.stopTranscode(previousValue) }
      s = try await jf.playback(m.id, deviceProfile, bitrate: rate, audio: want >= 0 ? want : nil, burnSub: burn)
      guard r == run else { return }
    }
    audio = want
    source = s
    let text = t?.isImage == false ? t : nil
    if let playbackTarget {
      try await cast.load(playbackTarget, url: s.url, title: m.title, line: subtitle, image: m.backdrop ?? m.image, start: pos, total: dur, subtitle: text.map { jf.subtitleUrl(m.id, s.id, $0.index, "vtt") }, play: resume)
      guard r == run else { return }
      castTicker?.cancel()
      castTicker = Task {
        while !Task.isCancelled {
          castStatus()
          await Jellydroid.pause(1)
        }
      }
    } else {
      await loadSubtitles(r)
      guard r == run else { return }
      var url = s.url
      // With AirPlay the target device shows the subtitles, so they come as a track in the stream
      if airplay, let text, !s.direct {
        url = url.replacingOccurrences(of: "&Subtitle(StreamIndex|Method)=[^&]*", with: "", options: .regularExpression) + "&SubtitleStreamIndex=\(text.index)&SubtitleMethod=Hls"
      }
      guard let u = URL(string: url) else { throw UserError("Titel nicht abspielbar") }
      videoPlayer.open(u, start: pos, playing: resume, title: m.title, line: subtitle, image: m.backdrop ?? m.image, audio: s.direct && audios.count > 1 ? audios.firstIndex { $0.index == audio } ?? -1 : -1, subs: airplay && text != nil)
      configure()
    }
    playing = resume
    notifyListener("", immediately: true)
  }

  private func configure() {
    isOpen = true
    videoPlayer.tempo(Self.speeds[tempo])
    videoPlayer.setAutomatic(app.prefs.b("pip"))
  }

  private func loadSubtitles(_ r: Int) async {
    lines = []
    guard let t = subs.first(where: { $0.index == sub }), !t.isImage, let m = item else { return }
    let s: String?
    if let d = local { s = try? String(contentsOf: downloads.folder(d).appending(path: "\(t.index).srt"), encoding: .utf8) } else { s = try? await app.jf.subtitle(m.id, source?.id ?? "", t.index) }
    if r == run, let s { lines = Srt.parse(s) }
  }

  private func playerEvent(_ e: VideoPlayer.PlayerEvent) {
    if case .audioOutput(let n) = e { onRoute?(n) }
    if case .pictureInPicture(let enabled) = e {
      let previous = pip
      pip = enabled
      if previous, !enabled { onPipEnd?() }
    }
    guard item != nil, chromecast == nil else { return }
    switch e {
    case .progressUpdate(let p, let d, let b, let enabled, let isFetching):
      guard isOpen else { return }
      let previous = playing
      pos = p
      if d > 1 { dur = d }
      buf = b
      playing = enabled
      loading = isFetching
      if previous != playing { notifyListener("/Progress", immediately: true) }
      ticker()
    case .playbackEnded where isOpen: Task { await playbackFinished() }
    case .failureText where isOpen: Task { await hasFailed() }
    case .goBack: onRestore?()
    case .airplay(let enabled, let name):
      airplayName = name
      if airplay != enabled {
        airplay = enabled
        // Subtitles move between the app and the target device
        if sub >= 0, local == nil, source != nil { reload() }
      }
    default: break
    }
  }

  /// If the iPhone cannot play a file after all, the server transcodes it.
  private func hasFailed() async {
    if source?.direct == true, !usesFallback, quality == 0 {
      usesFallback = true
      quality = 1
      run += 1
      let r = run
      do { return try await loadContent(r) } catch { if r != run { return } }
    }
    error = "Der Titel lässt sich nicht abspielen"
    loading = false
    playing = false
  }

  private func castStatus() {
    guard chromecast != nil, cast.active else { return }
    pos = cast.position
    if cast.duration > 0 { dur = cast.duration }
    playing = cast.playing
    loading = cast.loading
    ticker()
  }

  private func ticker() {
    if playing, !loading { notifyListener("/Progress") }
    if inIntro, !introDone, app.prefs.b("intro") { skipIntro() }
  }

  func skipIntro() {
    introDone = true
    if let i = intro { seek(i.end) }
  }

  private func notifyListener(_ ev: String, immediately: Bool = false) {
    guard let m = item, immediately || Date().timeIntervalSince(lastReported) > 10 else { return }
    if let s = source {
      lastReported = Date()
      m.position = pos
      let p = pos, enabled = playing, a = audio, u = sub
      Task { try? await app.jf.report(ev, m.id, s, p, paused: !enabled, audio: a >= 0 ? a : nil, sub: u >= 0 ? u : nil) }
    } else if local != nil, Date().timeIntervalSince(lastReported) > 10 {
      lastReported = Date()
      downloads.position(m.id, pos, dur)
    }
  }

  /// Report the last position before something else plays or playback ends.
  private func stoppedEarly() {
    castTicker?.cancel()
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

  private func playbackFinished() async {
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
    if let nx, app.prefs.b("next") {
      try? await start(nx, from: 0, on: chromecast)
      return
    }
    if far {
      await stop()
      return
    }
    stoppedEarly()
  }

  // MARK: User actions

  func toggle() {
    if ended, let m = item {
      Task { try? await start(m, from: 0, on: chromecast) }
      return
    }
    playing.toggle()
    if chromecast != nil {
      Task { try? await cast.toggle() }
    } else if playing {
      videoPlayer.play()
    } else {
      videoPlayer.pause()
    }
  }

  func seek(_ s: Double) {
    var p = max(0, s)
    if dur > 0 { p = min(p, dur - 1) }
    pos = p
    ended = false
    if chromecast != nil { Task { try? await cast.seek(p) } } else { videoPlayer.seek(p) }
    Task {
      await Jellydroid.pause(0.6)
      notifyListener("/Progress", immediately: true)
    }
  }

  func jump(_ s: Double) { seek(pos + s) }

  func go(_ d: Int) {
    if let n = neighbour(d) { Task { try? await start(n, from: 0, on: chromecast) } }
  }

  private func reload() {
    run += 1
    let r = run, enabled = playing
    Task {
      do { try await loadContent(r, resume: enabled) } catch {
        guard r == run else { return }
        self.error = AppModel.failureText(error)
        loading = false
      }
    }
  }

  func setQuality(_ i: Int) {
    quality = i
    if local == nil { reload() }
  }

  func setAudio(_ index: Int) {
    audio = index
    if chromecast == nil, local != nil || source?.direct == true {
      videoPlayer.selectAudioTrack(audios.firstIndex { $0.index == index } ?? -1)
      notifyListener("/Progress", immediately: true)
    } else {
      reload()
    }
  }

  func setSub(_ index: Int) {
    func picture(_ i: Int) -> Bool { subs.first { $0.index == i }?.isImage == true }
    let needsReload = local == nil && (far || picture(sub) || picture(index))
    sub = index
    if needsReload {
      reload()
    } else {
      let r = run
      Task { await loadSubtitles(r) }
    }
  }

  func setTempo(_ d: Int) {
    tempo = min(Self.speeds.count - 1, max(0, tempo + d))
    videoPlayer.tempo(Self.speeds[tempo])
  }

  func setZoom(_ d: Int) { zoom = min(Self.zooms.count - 1, max(0, zoom + d)) }

  func setSleep(_ i: Int) {
    sleep = i
    sleepTimer?.cancel()
    guard (1...3).contains(i) else { return }
    sleepTimer = Task {
      await Jellydroid.pause([0, 900, 1800, 3600][i])
      guard !Task.isCancelled else { return }
      sleep = 0
      if playing { toggle() }
    }
  }

  /// Stops playback and returns the position.
  @discardableResult
  func stop() async -> (heading: Media, pos: Double, audio: Int, sub: Int)? {
    let m = item, p = pos, a = audio, s = sub, c = chromecast != nil
    run += 1
    stoppedEarly()
    videoPlayer.close()
    clear()
    if c { await cast.stop() }
    return m.map { ($0, p, a, s) }
  }

  func clear() {
    sleepTimer?.cancel()
    castTicker?.cancel()
    sleep = 0
    item = nil
    source = nil
    local = nil
    chromecast = nil
    airplay = false
    pip = false
    playing = false
    loading = false
    usesFallback = false
    ended = false
    error = nil
    lines = []
    episodes = []
    tempo = 2
    zoom = 3
  }

  /// Tile with the preview image at position [p].
  func previewTile(_ p: Double) -> (url: String, x: Int, y: Int, t: Trickplay)? {
    guard let t = trickplayInfo, let m = item, local == nil else { return nil }
    let n = min(t.count - 1, Int(p / t.interval)), per = t.cols * t.rows, i = n % per
    return (app.jf.trickplayTile(m.id, t, n / per), i % t.cols, i / t.cols, t)
  }
}

extension Optional {
  /// Like flatMap, but for async work.
  func flatMap2<B>(_ f: (Wrapped) async -> B?) async -> B? {
    guard let self else { return nil }
    return await f(self)
  }
}
