import AVFoundation
import Foundation
import Observation

/// Ein geladener oder noch ladender Titel. Alle Dateien liegen in einem eigenen Ordner.
@Observable
final class Download: Identifiable {
  let media: Media
  let quality: Int
  let manual: Bool
  var size = 0
  /// warten, laden, pause, fertig, fehler
  var state = "warten"
  var file = ""
  var progress = 0.0
  /// Untertitel als SRT-Dateien, Tonspuren wie in der Datei.
  var subs: [Track] = []
  var audios: [Track] = []
  var source: String?

  init(_ media: Media, _ quality: Int, size: Int = 0, manual: Bool = true) {
    self.media = media
    self.quality = quality
    self.size = size
    self.manual = manual
  }

  var id: String { media.id }
  var done: Bool { state == "fertig" }
  var got: Int { done ? size : Int(Double(size) * progress) }

  /// Gleiches Format wie die frühere Flutter-App.
  var json: [String: Any] {
    func n(_ s: String?) -> Any { s ?? NSNull() }
    return [
      "media": media.json, "q": quality, "size": size, "state": state, "file": file, "progress": progress, "manual": manual, "source": n(source),
      "subs": subs.map { [$0.index, $0.label, n($0.language), $0.forced] }, "audios": audios.map { [$0.index, $0.label, n($0.language)] },
    ]
  }

  convenience init?(json j: J) {
    guard j["media"]["id"].str != nil else { return nil }
    self.init(Media(json: j["media"]), j["q"].int ?? 0, size: j["size"].int ?? 0, manual: !(j["manual"].da && !j["manual"].bool))
    state = j["state"].str ?? "fehler"
    file = j["file"].str ?? ""
    progress = j["progress"].num ?? 0
    source = j["source"].str
    subs = j["subs"].list.map { Track(index: $0[0].int ?? 0, label: $0[1].str ?? "", codec: "srt", language: $0[2].str, forced: $0[3].bool) }
    audios = j["audios"].list.map { Track(index: $0[0].int ?? 0, label: $0[1].str ?? "", language: $0[2].str) }
  }
}

let downloads = Downloads()

/// Lädt Filme und Folgen aufs Gerät, auch im Hintergrund.
@Observable
final class Downloads {
  var list: [Download] = []
  var total = 0
  var free = 0
  @ObservationIgnored private var lader: Lader?
  @ObservationIgnored private var sucht = false
  @ObservationIgnored private var startet = Set<String>()
  @ObservationIgnored var onDone: ((Download) -> Void)?

  static let bitrate: [Int?] = [nil, 8_000_000, 3_000_000]
  private static let puffer = 300_000_000
  private let root = URL.applicationSupportDirectory.appending(path: "downloads")

  func of(_ id: String) -> Download? { list.first { $0.id == id } }
  func has(_ id: String) -> Bool { of(id)?.done == true }
  var used: Int { list.reduce(0) { $0 + $1.got } }
  func folder(_ d: Download) -> URL { root.appending(path: d.id) }
  func path(_ d: Download) -> URL { folder(d).appending(path: d.file) }
  func poster(_ d: Download) -> String? {
    let f = folder(d).appending(path: "bild.jpg")
    return FileManager.default.fileExists(atPath: f.path) ? f.absoluteString : nil
  }

  func start() {
    list = Store.json("downloads").list.compactMap(Download.init(json:))
    let l = Lader(self)
    lader = l
    let alte = list
    Task {
      // Was beim System nicht mehr läuft, wartet auf einen neuen Start
      let da = await l.laufende()
      for d in alte where !da.contains(d.id) && !startet.contains(d.id) {
        if d.state == "laden" || d.state == "warten" && !d.file.isEmpty { d.state = l.angehalten(d.id) ? "pause" : "fehler" }
      }
      speichern()
    }
    space()
  }

  func space() {
    let v = try? URL.homeDirectory.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey])
    total = v?.volumeTotalCapacity ?? 0
    free = Int(v?.volumeAvailableCapacityForImportantUsage ?? 0)
  }

  func speichern() { Store.setJson("downloads", list.map(\.json)) }

  /// Geschätzte Größe je Qualität.
  static func estimate(_ s: Source, _ runtime: Double, _ q: Int) -> Int {
    let original = s.size > 0 ? s.size : Int(Double(s.bitrate) * runtime / 8)
    guard let b = bitrate[q] else { return original }
    let e = Int(Double(b + 192_000) * runtime / 8)
    return original > 0 ? min(original, e) : e
  }

  func info(_ m: Media) async throws -> Source {
    guard let s = try await app.jf.raw(m.id)["MediaSources"].list.first else { throw Fehler("Titel nicht verfügbar") }
    return try app.jf.parseSource(m.id, s)
  }

  /// Mehrere Folgen auf einmal. Sie stehen sofort in der Liste und starten der Reihe nach.
  func addAll(_ l: [Media], _ q: Int, _ sources: [String: Source]) {
    for m in l where of(m.id) == nil { list.append(Download(m, q, size: sources[m.id].map { Self.estimate($0, m.runtime, q) } ?? 0)) }
    speichern()
    Task { await reihe() }
  }

  /// Platz auf dem Gerät für [bytes], laufende Downloads mitgerechnet.
  func passt(_ bytes: Int) -> Bool { free == 0 || bytes + list.reduce(0) { $0 + ($1.done ? 0 : $1.size - $1.got) } <= free - Self.puffer }

  /// Startet, was noch nicht beim System angemeldet ist.
  private func reihe() async {
    guard !sucht else { return }
    sucht = true
    defer { sucht = false }
    while let d = list.first(where: { $0.state == "warten" && $0.file.isEmpty && !startet.contains($0.id) }) {
      do { try await starte(d) } catch {
        d.file = ""
        d.state = app.offline ? "pause" : "fehler"
        speichern()
      }
    }
  }

  func add(_ m: Media, _ q: Int, manual: Bool = true) async throws {
    guard of(m.id) == nil else { return }
    let d = Download(m, q, manual: manual)
    list.append(d)
    do { try await starte(d) } catch {
      list.removeAll { $0 === d }
      speichern()
      throw error
    }
  }

  private func starte(_ d: Download) async throws {
    guard startet.insert(d.id).inserted else { return }
    defer { startet.remove(d.id) }
    let m = d.media, s = try await info(m), jf = app.jf
    d.source = s.id
    d.size = Self.estimate(s, m.runtime, d.quality)
    space()
    if free > 0, d.size > free - Self.puffer { throw Fehler("Zu wenig Speicher auf dem Gerät") }
    // Das iPhone spielt nur MP4 und MOV ab
    let passt = ["MP4", "MOV", "M4V"].contains { s.container.contains($0) } && ["H264", "HEVC"].contains(s.video) && s.audio.allSatisfy { ["aac", "ac3", "eac3", "mp3", "alac", "flac"].contains($0.codec) }
    let wunsch = Self.prefAudio(s.audio, s.defaultAudio), url: String
    if passt, d.quality == 0 {
      d.file = "film." + (s.container.lowercased().split(separator: ",").first ?? "mp4")
      d.audios = s.audio
      url = "\(jf.url)/Videos/\(m.id)/stream?static=true&mediaSourceId=\(s.id)&ApiKey=\(jf.token ?? "")"
    } else {
      d.file = "film.mp4"
      d.audios = s.audio.filter { $0.index == wunsch }
      let b = Self.bitrate[d.quality], h = [nil, 1080, 720][d.quality]
      var u = "\(jf.url)/Videos/\(m.id)/stream.mp4?mediaSourceId=\(s.id)&deviceId=\(Store.deviceId)&playSessionId=laden\(m.id)&videoCodec=\(b == nil ? "h264,hevc" : "h264")&audioCodec=aac&audioBitRate=192000&maxAudioChannels=2"
      u += "&allowVideoStreamCopy=\(b.map { s.bitrate > 0 && s.bitrate <= $0 } ?? true)\(wunsch >= 0 ? "&audioStreamIndex=\(wunsch)" : "")&subtitleMethod=Drop"
      if let b { u += "&videoBitRate=\(b)" }
      if let h { u += "&maxHeight=\(h)" }
      url = u + "&ApiKey=\(jf.token ?? "")"
    }
    try FileManager.default.createDirectory(at: folder(d), withIntermediateDirectories: true)
    // Filme gehören nicht in die iCloud-Sicherung
    var ordner = root, werte = URLResourceValues()
    werte.isExcludedFromBackup = true
    try? ordner.setResourceValues(werte)
    d.subs = []
    for t in s.subs where !t.isImage {
      guard let text = try? await jf.subtitle(m.id, s.id, t.index), (try? Data(text.utf8).write(to: folder(d).appending(path: "\(t.index).srt"))) != nil else { continue }
      d.subs.append(t)
    }
    if let b = (m.backdrop ?? m.image).flatMap(URL.init(string:)), let (daten, a) = try? await URLSession.shared.data(from: b), (a as? HTTPURLResponse)?.statusCode == 200 {
      try? daten.write(to: folder(d).appending(path: "bild.jpg"))
    }
    guard list.contains(where: { $0 === d }) else { return }  // inzwischen gelöscht
    guard let u = URL(string: url) else { throw Fehler("Download startet nicht") }
    lader?.lade(d.id, u, jf.headers, wlan: app.wahl.b("dlw"))
    d.state = "warten"
    speichern()
  }

  // Meldungen vom Lader

  func laeuft(_ id: String, _ got: Int64, _ von: Int64) {
    guard let d = of(id) else { return }
    // Umgerechnete Filme haben keine bekannte Länge, dann gilt die Schätzung
    let ganz = von > 0 ? Double(von) : Double(d.size)
    let p = ganz > 0 ? min(von > 0 ? 1 : 0.99, Double(got) / ganz) : 0
    if abs(p - d.progress) > 0.002 { d.progress = p }
    if d.state != "laden", d.state != "pause" {
      d.state = "laden"
      speichern()
    }
  }

  func gescheitert(_ id: String, angehalten: Bool) {
    guard let d = of(id), !d.done else { return }
    d.state = angehalten ? "pause" : "fehler"
    speichern()
  }

  func angekommen(_ id: String) async {
    guard let d = of(id) else { return }
    let f = path(d)
    if d.file.hasSuffix(".mp4") {
      // Fragmentiertes MP4 vom Server: neu verpacken, damit das iPhone sofort spulen kann
      Self.hvc1(f)
      let neu = folder(d).appending(path: "neu.mp4")
      if await Self.remux(f, neu) { _ = try? FileManager.default.replaceItemAt(f, withItemAt: neu) }
    }
    d.size = (try? f.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? d.size
    d.progress = 1
    d.state = "fertig"
    speichern()
    space()
    if app.wahl.b("pDl") { onDone?(d) }
  }

  /// iOS spielt HEVC nur mit der Kennung hvc1, der Server schreibt hev1.
  static func hvc1(_ f: URL) {
    guard let h = try? FileHandle(forUpdating: f), let kopf = try? h.read(upToCount: 4 << 20) else { return }
    defer { try? h.close() }
    let ende = kopf.range(of: Data("mdat".utf8))?.lowerBound ?? kopf.endIndex  // ab hier nur noch Bilddaten
    guard let r = kopf.range(of: Data("hev1".utf8), in: kopf.startIndex..<ende) else { return }
    try? h.seek(toOffset: UInt64(r.lowerBound))
    try? h.write(contentsOf: Data("hvc1".utf8))
  }

  /// Verpackt eine Datei ohne Umrechnen neu, damit der Index vorn steht.
  static func remux(_ von: URL, _ nach: URL) async -> Bool {
    try? FileManager.default.removeItem(at: nach)
    guard let e = AVAssetExportSession(asset: AVURLAsset(url: von), presetName: AVAssetExportPresetPassthrough) else { return false }
    e.shouldOptimizeForNetworkUse = true
    return (try? await e.export(to: nach, as: .mp4)) != nil
  }

  // Bedienen

  func toggle(_ d: Download) async throws {
    if d.state == "pause", let l = lader, l.weiter(d.id, wlan: app.wahl.b("dlw")) {
      d.state = "laden"
      return speichern()
    }
    if d.state == "laden" || d.state == "warten", let l = lader, await l.halte(d.id) {
      // Umgerechnete Titel lassen sich nicht anhalten, dann beginnt der Download später von vorn
      if !l.angehalten(d.id) { d.progress = 0 }
      d.state = "pause"
      return speichern()
    }
    d.progress = 0
    d.state = "warten"
    do { try await starte(d) } catch {
      d.state = "fehler"
      speichern()
      throw error
    }
  }

  func remove(_ d: Download) {
    list.removeAll { $0 === d }
    speichern()
    if !d.done { lader?.weg(d.id) }
    try? FileManager.default.removeItem(at: folder(d))
    space()
  }

  func removeAll() { list.forEach(remove) }

  /// Nach einer Folge: gesehene löschen und die nächsten drei nachladen, wenn die Serie geladen wird.
  func after(_ seen: Media) async {
    guard let d = of(seen.id) else { return }
    d.media.played = true
    guard let serie = seen.seriesId else { return speichern() }
    if app.wahl.b("auto"), !app.offline, let l = try? await app.jf.episodes(serie), let i = l.firstIndex(where: { $0.id == seen.id }) {
      for e in l.dropFirst(i + 1).prefix(3) where !e.played { try? await add(e, d.quality, manual: false) }
    }
    if app.wahl.b("del") { remove(d) } else { speichern() }
  }

  /// Stellen, die ohne Internet entstanden sind, an Jellyfin melden.
  func sync() async {
    guard !app.offline, app.jf.loggedIn else { return }
    Task { await reihe() }
    guard let offen = Store.json("stellen").map, !offen.isEmpty else { return }
    for (id, w) in offen where (try? await app.jf.savePosition(id, (J(w)[0].num ?? 0) / 1000, (J(w)[1].num ?? 0) / 1000)) != nil {
      var rest = Store.json("stellen").map ?? [:]
      rest[id] = nil
      Store.setJson("stellen", rest)
    }
  }

  func position(_ id: String, _ pos: Double, _ total: Double) {
    if let d = of(id) {
      d.media.position = total > 0 && pos > total * 0.95 ? 0 : pos
      speichern()
    }
    var m = Store.json("stellen").map ?? [:]
    m[id] = [Int(pos * 1000), Int(total * 1000)]
    Store.setJson("stellen", m)
  }

  /// Tonspur nach der eingestellten Sprache.
  static func prefAudio(_ l: [Track], _ def: Int) -> Int {
    let want = [de, en, []][app.wahl.i("lang")]
    return (l.first { want.contains($0.language ?? "") } ?? l.first { $0.index == def } ?? l.first)?.index ?? -1
  }

  private static let de: Set = ["ger", "deu", "de"], en: Set = ["eng", "en"]

  /// Untertitel nach der Einstellung. Bild-Untertitel nur, wenn es keine Text-Untertitel gibt.
  static func prefSub(_ l: [Track]) -> Int {
    let s = l.filter { !$0.isImage } + l.filter(\.isImage)
    func erste(_ sp: Set<String>, _ f: (Track) -> Bool = { _ in true }) -> Track? { s.first { sp.contains($0.language ?? "") && f($0) } }
    let t: Track? = switch app.wahl.i("sub") {
    case 1: erste(app.wahl.i("lang") == 1 ? en : de) { $0.forced }
    case 2: erste(de) { !$0.forced } ?? erste(de)
    case 3: erste(en) { !$0.forced } ?? erste(en)
    default: nil
    }
    return t?.index ?? -1
  }
}

/// Downloads beim System. Sie laufen weiter, wenn die App geschlossen ist. Höchstens zwei gleichzeitig,
/// sonst rechnet der Server eine ganze Staffel auf einmal um.
final class Lader: NSObject, URLSessionDownloadDelegate {
  private weak var ziel: Downloads?
  private var s: URLSession!
  private var versuche: [String: Int] = [:]
  private var hand = Set<String>()
  static var fertigMelden: (() -> Void)?

  init(_ ziel: Downloads) {
    self.ziel = ziel
    super.init()
    let c = URLSessionConfiguration.background(withIdentifier: "de.jellydroid.app.laden")
    c.httpMaximumConnectionsPerHost = 2
    c.sessionSendsLaunchEvents = true
    c.timeoutIntervalForRequest = 300
    s = URLSession(configuration: c, delegate: self, delegateQueue: .main)
  }

  private func rest(_ id: String) -> URL { URL.cachesDirectory.appending(path: "rest-\(id)") }
  func angehalten(_ id: String) -> Bool { FileManager.default.fileExists(atPath: rest(id).path) }

  func laufende() async -> Set<String> { Set(await s.allTasks.compactMap(\.taskDescription)) }

  func lade(_ id: String, _ url: URL, _ kopf: [String: String], wlan: Bool) {
    var r = URLRequest(url: url)
    kopf.forEach { r.setValue($1, forHTTPHeaderField: $0) }
    r.allowsCellularAccess = !wlan
    los(s.downloadTask(with: r), id)
  }

  private func los(_ t: URLSessionDownloadTask, _ id: String) {
    try? FileManager.default.removeItem(at: rest(id))
    t.taskDescription = id
    t.resume()
  }

  func weiter(_ id: String, wlan: Bool) -> Bool {
    guard let d = try? Data(contentsOf: rest(id)) else { return false }
    los(s.downloadTask(withResumeData: d), id)
    return true
  }

  /// true, wenn es etwas anzuhalten gab.
  func halte(_ id: String) async -> Bool {
    guard let t = await s.allTasks.first(where: { $0.taskDescription == id }) as? URLSessionDownloadTask else { return false }
    hand.insert(id)
    if let d = await t.cancelByProducingResumeData() { try? d.write(to: rest(id)) }
    return true
  }

  func weg(_ id: String) {
    try? FileManager.default.removeItem(at: rest(id))
    s.getAllTasks { l in l.filter { $0.taskDescription == id }.forEach { $0.cancel() } }
  }

  func urlSession(_ s: URLSession, downloadTask t: URLSessionDownloadTask, didWriteData n: Int64, totalBytesWritten got: Int64, totalBytesExpectedToWrite von: Int64) {
    if let id = t.taskDescription { ziel?.laeuft(id, got, von) }
  }

  func urlSession(_ s: URLSession, downloadTask t: URLSessionDownloadTask, didFinishDownloadingTo ort: URL) {
    guard let id = t.taskDescription, let ziel, let d = ziel.of(id), (200...299).contains((t.response as? HTTPURLResponse)?.statusCode ?? 0) else { return }
    // Die Datei muss weg sein, bevor diese Methode endet
    let nach = ziel.path(d)
    try? FileManager.default.createDirectory(at: ziel.folder(d), withIntermediateDirectories: true)
    try? FileManager.default.removeItem(at: nach)
    guard (try? FileManager.default.moveItem(at: ort, to: nach)) != nil else { return }
    versuche[id] = nil
    Task { await ziel.angekommen(id) }
  }

  func urlSession(_ s: URLSession, task t: URLSessionTask, didCompleteWithError e: Error?) {
    guard let id = t.taskDescription else { return }
    if hand.remove(id) != nil { return }
    let code = (t.response as? HTTPURLResponse)?.statusCode ?? 0
    if e == nil, (200...299).contains(code) { return }
    #if DEBUG
      print("LADER \(id): \(code), \(e.map { "\($0)" } ?? "kein Fehler")")
    #endif
    if (e as? URLError)?.code == .cancelled {
      ziel?.gescheitert(id, angehalten: true)
      return
    }
    // Dreimal neu versuchen, wenn die Verbindung abriss
    let n = versuche[id] ?? 0
    if let e = e as? URLError, n < 3, let u = t.originalRequest {
      versuche[id] = n + 1
      if let d = e.downloadTaskResumeData { los(self.s.downloadTask(withResumeData: d), id) } else { los(self.s.downloadTask(with: u), id) }
      return
    }
    versuche[id] = nil
    ziel?.gescheitert(id, angehalten: false)
  }

  func urlSessionDidFinishEvents(forBackgroundURLSession s: URLSession) {
    Self.fertigMelden?()
    Self.fertigMelden = nil
  }
}
