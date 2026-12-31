import AVFoundation
import Foundation
import Observation

/// A downloaded or still downloading title. All files live in a folder of their own.
@Observable
final class Download: Identifiable {
  let media: Media
  let quality: Int
  let manual: Bool
  var size = 0
  /// warten, laden, pause, fertig, fehler (stored values, shared with the former Flutter app)
  var state = "warten"
  var file = ""
  var progress = 0.0
  /// Subtitles as SRT files, audio tracks as in the file.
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

  /// Same format as the former Flutter app.
  var json: [String: Any] {
    func n(_ s: String?) -> Any { s ?? NSNull() }
    return [
      "media": media.json, "q": quality, "size": size, "state": state, "file": file, "progress": progress, "manual": manual, "source": n(source),
      "subs": subs.map { [$0.index, $0.label, n($0.language), $0.forced] }, "audios": audios.map { [$0.index, $0.label, n($0.language)] },
    ]
  }

  convenience init?(json j: J) {
    guard j["media"]["id"].str != nil else { return nil }
    self.init(Media(json: j["media"]), j["q"].int ?? 0, size: j["size"].int ?? 0, manual: !(j["manual"].activeIds && !j["manual"].bool))
    state = j["state"].str ?? "fehler"
    file = j["file"].str ?? ""
    progress = j["progress"].num ?? 0
    source = j["source"].str
    subs = j["subs"].list.map { Track(index: $0[0].int ?? 0, label: $0[1].str ?? "", codec: "srt", language: $0[2].str, forced: $0[3].bool) }
    audios = j["audios"].list.map { Track(index: $0[0].int ?? 0, label: $0[1].str ?? "", language: $0[2].str) }
  }
}

let downloads = Downloads()

/// Downloads films and episodes to the device, also in the background.
@Observable
final class Downloads {
  var list: [Download] = []
  var total = 0
  var free = 0
  @ObservationIgnored private var downloader: Downloader?
  @ObservationIgnored private var isSearching = false
  @ObservationIgnored private var beingStarted = Set<String>()
  @ObservationIgnored var onDone: ((Download) -> Void)?

  static let bitrate: [Int?] = [nil, 8_000_000, 3_000_000]
  private static let buffered = 300_000_000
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
    let l = Downloader(self)
    downloader = l
    let oldItems = list
    Task {
      // Whatever the system no longer runs waits for a new start
      let activeIds = await l.runningTasks()
      for d in oldItems where !activeIds.contains(d.id) && !beingStarted.contains(d.id) {
        if d.state == "laden" || d.state == "warten" && !d.file.isEmpty { d.state = l.hasResumeData(d.id) ? "pause" : "fehler" }
      }
      persist()
    }
    space()
  }

  func space() {
    let v = try? URL.homeDirectory.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey])
    total = v?.volumeTotalCapacity ?? 0
    free = Int(v?.volumeAvailableCapacityForImportantUsage ?? 0)
  }

  func persist() { Store.setJson("downloads", list.map(\.json)) }

  /// Estimated size per quality.
  static func estimate(_ s: Source, _ runtime: Double, _ q: Int) -> Int {
    let original = s.size > 0 ? s.size : Int(Double(s.bitrate) * runtime / 8)
    guard let b = bitrate[q] else { return original }
    let e = Int(Double(b + 192_000) * runtime / 8)
    return original > 0 ? min(original, e) : e
  }

  func info(_ m: Media) async throws -> Source {
    guard let s = try await app.jf.raw(m.id)["MediaSources"].list.first else { throw UserError("Titel nicht verfügbar") }
    return try app.jf.parseSource(m.id, s)
  }

  /// Several episodes at once. They appear in the list immediately and start one after another.
  func addAll(_ l: [Media], _ q: Int, _ sources: [String: Source]) {
    for m in l where of(m.id) == nil { list.append(Download(m, q, size: sources[m.id].map { Self.estimate($0, m.runtime, q) } ?? 0)) }
    persist()
    Task { await processQueue() }
  }

  /// Space on the device for [bytes], including running downloads.
  func fits(_ bytes: Int) -> Bool { free == 0 || bytes + list.reduce(0) { $0 + ($1.done ? 0 : $1.size - $1.got) } <= free - Self.buffered }

  /// Starts what is not registered with the system yet.
  private func processQueue() async {
    guard !isSearching else { return }
    isSearching = true
    defer { isSearching = false }
    while let d = list.first(where: { $0.state == "warten" && $0.file.isEmpty && !beingStarted.contains($0.id) }) {
      do { try await beginTransfer(d) } catch {
        d.file = ""
        d.state = app.offline ? "pause" : "fehler"
        persist()
      }
    }
  }

  func add(_ m: Media, _ q: Int, manual: Bool = true) async throws {
    guard of(m.id) == nil else { return }
    let d = Download(m, q, manual: manual)
    list.append(d)
    do { try await beginTransfer(d) } catch {
      list.removeAll { $0 === d }
      persist()
      throw error
    }
  }

  private func beginTransfer(_ d: Download) async throws {
    guard beingStarted.insert(d.id).inserted else { return }
    defer { beingStarted.remove(d.id) }
    let m = d.media, s = try await info(m), jf = app.jf
    d.source = s.id
    d.size = Self.estimate(s, m.runtime, d.quality)
    space()
    if free > 0, d.size > free - Self.buffered { throw UserError("Zu wenig Speicher auf dem Gerät") }
    // The iPhone only plays MP4 and MOV
    let fits = ["MP4", "MOV", "M4V"].contains { s.container.contains($0) } && ["H264", "HEVC"].contains(s.video) && s.audio.allSatisfy { ["aac", "ac3", "eac3", "mp3", "alac", "flac"].contains($0.codec) }
    let preferred = Self.prefAudio(s.audio, s.defaultAudio), url: String
    if fits, d.quality == 0 {
      d.file = "film." + (s.container.lowercased().split(separator: ",").first ?? "mp4")
      d.audios = s.audio
      url = "\(jf.url)/Videos/\(m.id)/stream?static=true&mediaSourceId=\(s.id)&ApiKey=\(jf.token ?? "")"
    } else {
      d.file = "film.mp4"
      d.audios = s.audio.filter { $0.index == preferred }
      let b = Self.bitrate[d.quality], h = [nil, 1080, 720][d.quality]
      var u = "\(jf.url)/Videos/\(m.id)/stream.mp4?mediaSourceId=\(s.id)&deviceId=\(Store.deviceId)&playSessionId=laden\(m.id)&videoCodec=\(b == nil ? "h264,hevc" : "h264")&audioCodec=aac&audioBitRate=192000&maxAudioChannels=2"
      u += "&allowVideoStreamCopy=\(b.map { s.bitrate > 0 && s.bitrate <= $0 } ?? true)\(preferred >= 0 ? "&audioStreamIndex=\(preferred)" : "")&subtitleMethod=Drop"
      if let b { u += "&videoBitRate=\(b)" }
      if let h { u += "&maxHeight=\(h)" }
      url = u + "&ApiKey=\(jf.token ?? "")"
    }
    try FileManager.default.createDirectory(at: folder(d), withIntermediateDirectories: true)
    // Films do not belong in the iCloud backup
    var folderPath = root, resourceFlags = URLResourceValues()
    resourceFlags.isExcludedFromBackup = true
    try? folderPath.setResourceValues(resourceFlags)
    d.subs = []
    for t in s.subs where !t.isImage {
      guard let text = try? await jf.subtitle(m.id, s.id, t.index), (try? Data(text.utf8).write(to: folder(d).appending(path: "\(t.index).srt"))) != nil else { continue }
      d.subs.append(t)
    }
    if let b = (m.backdrop ?? m.image).flatMap(URL.init(string:)), let (payloadData, a) = try? await URLSession.shared.data(from: b), (a as? HTTPURLResponse)?.statusCode == 200 {
      try? payloadData.write(to: folder(d).appending(path: "bild.jpg"))
    }
    guard list.contains(where: { $0 === d }) else { return }  // deleted in the meantime
    guard let u = URL(string: url) else { throw UserError("Download startet nicht") }
    downloader?.enqueue(d.id, u, jf.headers, wifiOnly: app.prefs.b("dlw"))
    d.state = "warten"
    persist()
  }

  // Reports from the downloader

  func reportProgress(_ id: String, _ got: Int64, _ expectedBytes: Int64) {
    guard let d = of(id) else { return }
    // Transcoded films have no known length, so the estimate applies
    let fullLength = expectedBytes > 0 ? Double(expectedBytes) : Double(d.size)
    let p = fullLength > 0 ? min(expectedBytes > 0 ? 1 : 0.99, Double(got) / fullLength) : 0
    if abs(p - d.progress) > 0.002 { d.progress = p }
    if d.state != "laden", d.state != "pause" {
      d.state = "laden"
      persist()
    }
  }

  func didFail(_ id: String, hasResumeData: Bool) {
    guard let d = of(id), !d.done else { return }
    d.state = hasResumeData ? "pause" : "fehler"
    persist()
  }

  func arrived(_ id: String) async {
    guard let d = of(id) else { return }
    let f = path(d)
    if d.file.hasSuffix(".mp4") {
      // Fragmented MP4 from the server: repackage it so the iPhone can seek right away
      Self.hvc1(f)
      let repackaged = folder(d).appending(path: "neu.mp4")
      if await Self.remux(f, repackaged) { _ = try? FileManager.default.replaceItemAt(f, withItemAt: repackaged) }
    }
    d.size = (try? f.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? d.size
    d.progress = 1
    d.state = "fertig"
    persist()
    space()
    if app.prefs.b("pDl") { onDone?(d) }
  }

  /// iOS only plays HEVC with the hvc1 tag, the server writes hev1.
  static func hvc1(_ f: URL) {
    guard let h = try? FileHandle(forUpdating: f), let head = try? h.read(upToCount: 4 << 20) else { return }
    defer { try? h.close() }
    let headEnd = head.range(of: Data("mdat".utf8))?.lowerBound ?? head.endIndex  // only media data from here on
    guard let r = head.range(of: Data("hev1".utf8), in: head.startIndex..<headEnd) else { return }
    try? h.seek(toOffset: UInt64(r.lowerBound))
    try? h.write(contentsOf: Data("hvc1".utf8))
  }

  /// Repackages a file without transcoding so the index comes first.
  static func remux(_ expectedBytes: URL, _ afterDelay: URL) async -> Bool {
    try? FileManager.default.removeItem(at: afterDelay)
    guard let e = AVAssetExportSession(asset: AVURLAsset(url: expectedBytes), presetName: AVAssetExportPresetPassthrough) else { return false }
    e.shouldOptimizeForNetworkUse = true
    return (try? await e.export(to: afterDelay, as: .mp4)) != nil
  }

  // User actions

  func toggle(_ d: Download) async throws {
    if d.state == "pause", let l = downloader, l.resumeTask(d.id, wifiOnly: app.prefs.b("dlw")) {
      d.state = "laden"
      return persist()
    }
    if d.state == "laden" || d.state == "warten", let l = downloader, await l.suspendTask(d.id) {
      // Transcoded titles cannot be paused, so the download starts over later
      if !l.hasResumeData(d.id) { d.progress = 0 }
      d.state = "pause"
      return persist()
    }
    d.progress = 0
    d.state = "warten"
    do { try await beginTransfer(d) } catch {
      d.state = "fehler"
      persist()
      throw error
    }
  }

  func remove(_ d: Download) {
    list.removeAll { $0 === d }
    persist()
    if !d.done { downloader?.removeTask(d.id) }
    try? FileManager.default.removeItem(at: folder(d))
    space()
  }

  func removeAll() { list.forEach(remove) }

  /// After an episode: delete watched ones and fetch the next three if the series is being downloaded.
  func after(_ seen: Media) async {
    guard let d = of(seen.id) else { return }
    d.media.played = true
    guard let seriesItem = seen.seriesId else { return persist() }
    if app.prefs.b("auto"), !app.offline, let l = try? await app.jf.episodes(seriesItem), let i = l.firstIndex(where: { $0.id == seen.id }) {
      for e in l.dropFirst(i + 1).prefix(3) where !e.played { try? await add(e, d.quality, manual: false) }
    }
    if app.prefs.b("del") { remove(d) } else { persist() }
  }

  /// Reports positions reached without internet to Jellyfin.
  func sync() async {
    guard !app.offline, app.jf.loggedIn else { return }
    Task { await processQueue() }
    guard let offlinePositions = Store.json("stellen").map, !offlinePositions.isEmpty else { return }
    for (id, w) in offlinePositions where (try? await app.jf.savePosition(id, (J(w)[0].num ?? 0) / 1000, (J(w)[1].num ?? 0) / 1000)) != nil {
      var leftover = Store.json("stellen").map ?? [:]
      leftover[id] = nil
      Store.setJson("stellen", leftover)
    }
  }

  func position(_ id: String, _ pos: Double, _ total: Double) {
    if let d = of(id) {
      d.media.position = total > 0 && pos > total * 0.95 ? 0 : pos
      persist()
    }
    var m = Store.json("stellen").map ?? [:]
    m[id] = [Int(pos * 1000), Int(total * 1000)]
    Store.setJson("stellen", m)
  }

  /// Audio track for the preferred language.
  static func prefAudio(_ l: [Track], _ def: Int) -> Int {
    let want = [de, en, []][app.prefs.i("lang")]
    return (l.first { want.contains($0.language ?? "") } ?? l.first { $0.index == def } ?? l.first)?.index ?? -1
  }

  private static let de: Set = ["ger", "deu", "de"], en: Set = ["eng", "en"]

  /// Subtitles according to the preference. Image subtitles only if there are no text subtitles.
  static func prefSub(_ l: [Track]) -> Int {
    let s = l.filter { !$0.isImage } + l.filter(\.isImage)
    func firstWhere(_ sp: Set<String>, _ f: (Track) -> Bool = { _ in true }) -> Track? { s.first { sp.contains($0.language ?? "") && f($0) } }
    let t: Track? = switch app.prefs.i("sub") {
    case 1: firstWhere(app.prefs.i("lang") == 1 ? en : de) { $0.forced }
    case 2: firstWhere(de) { !$0.forced } ?? firstWhere(de)
    case 3: firstWhere(en) { !$0.forced } ?? firstWhere(en)
    default: nil
    }
    return t?.index ?? -1
  }
}

/// Downloads run by the system. They continue when the app is closed. Two at a time at most,
/// otherwise the server transcodes a whole season at once.
final class Downloader: NSObject, URLSessionDownloadDelegate {
  private weak var owner: Downloads?
  private var s: URLSession!
  private var retryCount: [String: Int] = [:]
  private var manualIds = Set<String>()
  static var reportFinished: (() -> Void)?

  init(_ owner: Downloads) {
    self.owner = owner
    super.init()
    let c = URLSessionConfiguration.background(withIdentifier: "de.jellydroid.app.laden")
    c.httpMaximumConnectionsPerHost = 2
    c.sessionSendsLaunchEvents = true
    c.timeoutIntervalForRequest = 300
    s = URLSession(configuration: c, delegate: self, delegateQueue: .main)
  }

  private func leftover(_ id: String) -> URL { URL.cachesDirectory.appending(path: "rest-\(id)") }
  func hasResumeData(_ id: String) -> Bool { FileManager.default.fileExists(atPath: leftover(id).path) }

  func runningTasks() async -> Set<String> { Set(await s.allTasks.compactMap(\.taskDescription)) }

  func enqueue(_ id: String, _ url: URL, _ head: [String: String], wifiOnly: Bool) {
    var r = URLRequest(url: url)
    head.forEach { r.setValue($1, forHTTPHeaderField: $0) }
    r.allowsCellularAccess = !wifiOnly
    kickOff(s.downloadTask(with: r), id)
  }

  private func kickOff(_ t: URLSessionDownloadTask, _ id: String) {
    try? FileManager.default.removeItem(at: leftover(id))
    t.taskDescription = id
    t.resume()
  }

  func resumeTask(_ id: String, wifiOnly: Bool) -> Bool {
    guard let d = try? Data(contentsOf: leftover(id)) else { return false }
    kickOff(s.downloadTask(withResumeData: d), id)
    return true
  }

  /// true if there was something to pause.
  func suspendTask(_ id: String) async -> Bool {
    guard let t = await s.allTasks.first(where: { $0.taskDescription == id }) as? URLSessionDownloadTask else { return false }
    manualIds.insert(id)
    if let d = await t.cancelByProducingResumeData() { try? d.write(to: leftover(id)) }
    return true
  }

  func removeTask(_ id: String) {
    try? FileManager.default.removeItem(at: leftover(id))
    s.getAllTasks { l in l.filter { $0.taskDescription == id }.forEach { $0.cancel() } }
  }

  func urlSession(_ s: URLSession, downloadTask t: URLSessionDownloadTask, didWriteData n: Int64, totalBytesWritten got: Int64, totalBytesExpectedToWrite expectedBytes: Int64) {
    if let id = t.taskDescription { owner?.reportProgress(id, got, expectedBytes) }
  }

  func urlSession(_ s: URLSession, downloadTask t: URLSessionDownloadTask, didFinishDownloadingTo touchPoint: URL) {
    guard let id = t.taskDescription, let owner, let d = owner.of(id), (200...299).contains((t.response as? HTTPURLResponse)?.statusCode ?? 0) else { return }
    // The file has to be moved before this method returns
    let afterDelay = owner.path(d)
    try? FileManager.default.createDirectory(at: owner.folder(d), withIntermediateDirectories: true)
    try? FileManager.default.removeItem(at: afterDelay)
    guard (try? FileManager.default.moveItem(at: touchPoint, to: afterDelay)) != nil else { return }
    retryCount[id] = nil
    Task { await owner.arrived(id) }
  }

  func urlSession(_ s: URLSession, task t: URLSessionTask, didCompleteWithError e: Error?) {
    guard let id = t.taskDescription else { return }
    if manualIds.remove(id) != nil { return }
    let code = (t.response as? HTTPURLResponse)?.statusCode ?? 0
    if e == nil, (200...299).contains(code) { return }
    #if DEBUG
      print("TRACE \(id): \(code), \(e.map { "\($0)" } ?? "no error")")
    #endif
    if (e as? URLError)?.code == .cancelled {
      owner?.didFail(id, hasResumeData: true)
      return
    }
    // Retry three times when the connection drops
    let n = retryCount[id] ?? 0
    if let e = e as? URLError, n < 3, let u = t.originalRequest {
      retryCount[id] = n + 1
      if let d = e.downloadTaskResumeData { kickOff(self.s.downloadTask(withResumeData: d), id) } else { kickOff(self.s.downloadTask(with: u), id) }
      return
    }
    retryCount[id] = nil
    owner?.didFail(id, hasResumeData: false)
  }

  func urlSessionDidFinishEvents(forBackgroundURLSession s: URLSession) {
    Self.reportFinished?()
    Self.reportFinished = nil
  }
}
