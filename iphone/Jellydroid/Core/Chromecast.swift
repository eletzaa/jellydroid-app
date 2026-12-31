import Foundation
import Network
import Observation

/// Chromecast over the open Cast protocol (TLS on port 8009, protobuf frames carrying JSON)
/// and Google's default receiver. The app needs no Google SDK for it.
struct CastFrame: Equatable {
  let source: String, dest: String, ns: String, payload: String

  func encode() -> Data {
    var b = Data([8, 0])  // protocol_version = CASTV2_1_0
    func varint(_ n: Int) {
      var v = n
      while v > 127 {
        b.append(UInt8(v & 127 | 128))
        v >>= 7
      }
      b.append(UInt8(v))
    }
    func str(_ panel: Int, _ s: String) {
      varint(panel << 3 | 2)
      varint(s.utf8.count)
      b.append(contentsOf: s.utf8)
    }
    str(2, source)
    str(3, dest)
    str(4, ns)
    b.append(contentsOf: [5 << 3, 0])  // payload_type = STRING
    str(6, payload)
    return withUnsafeBytes(of: UInt32(b.count).bigEndian) { Data($0) } + b
  }

  static func decode(_ d: Data) throws -> CastFrame {
    let b = [UInt8](d)
    var i = 0, f: [Int: String] = [:]
    func varint() throws -> Int {
      var r = 0, s = 0
      while i < b.count, s < 63 {
        let x = Int(b[i])
        i += 1
        r |= (x & 127) << s
        if x < 128 { return r }
        s += 7
      }
      throw UserError("Cast-Rahmen")
    }
    while i < b.count {
      let tag = try varint()
      switch tag & 7 {
      case 0: _ = try varint()
      case 2:
        let n = try varint()
        guard n >= 0, n <= b.count - i else { throw UserError("Cast-Rahmen") }
        f[tag >> 3] = String(decoding: b[i..<i + n], as: UTF8.self)
        i += n
      default: throw UserError("Cast-Rahmen")
      }
    }
    return CastFrame(source: f[2] ?? "", dest: f[3] ?? "", ns: f[4] ?? "", payload: f[6] ?? "")
  }
}

let cast = Cast()

@Observable
final class Cast {
  let finder = Finder("_googlecast._tcp")

  private static let conn = "urn:x-cast:com.google.cast.tp.connection", beat = "urn:x-cast:com.google.cast.tp.heartbeat"
  private static let recv = "urn:x-cast:com.google.cast.receiver", media = "urn:x-cast:com.google.cast.media", app = "CC1AD845"

  private(set) var device: Found?
  @ObservationIgnored private var s: NWConnection?
  @ObservationIgnored private var buf = Data()
  @ObservationIgnored private var lastRequestId = 0
  @ObservationIgnored private var pendingReplies: [Int: Deferred] = [:]
  @ObservationIgnored private var transport: String?
  @ObservationIgnored private var session: String?
  @ObservationIgnored private var mediaSession: Int?
  @ObservationIgnored private var ticker: Task<Void, Never>?
  @ObservationIgnored private var lastHeard = Date()
  @ObservationIgnored private var isFetching = false
  @ObservationIgnored private var resumeAgain = false

  private(set) var playing = false
  private(set) var loading = false
  private(set) var duration = 0.0
  private var pos = 0.0
  private var at = Date()
  private(set) var volume = 0.5

  /// Playback finished (true) or stopped from outside (false).
  @ObservationIgnored var onEnd: ((Bool) -> Void)?

  var active: Bool { device != nil }
  var position: Double {
    let p = pos + (playing && !loading ? Date().timeIntervalSince(at) : 0)
    return duration > 0 ? min(p, duration) : p
  }

  static func nameOf(_ f: Found) -> String { f.attrs["fn"] ?? f.name }

  /// Devices with a screen. Capability bit 0 means video output.
  var devices: [Found] { finder.found.filter { (Int($0.attrs["ca"] ?? "") ?? 1) & 1 == 1 } }

  private func connect(_ f: Found) async throws {
    let tls = NWProtocolTLS.Options()
    // Chromecasts use self-signed certificates, as for every sender without the Google SDK
    sec_protocol_options_set_verify_block(tls.securityProtocolOptions, { _, _, ok in ok(true) }, .main)
    let c = NWConnection(host: .init(f.host), port: .init(integerLiteral: UInt16(clamping: f.port)), using: NWParameters(tls: tls)), ready = Deferred()
    s = c
    buf = Data()
    lastHeard = Date()
    c.stateUpdateHandler = { [weak self] z in
      MainActor.assumeIsolated {
        switch z {
        case .ready: ready.fulfill()
        case .failed, .cancelled:
          ready.fail(UserError("Nicht verbunden"))
          self?.dropConnection(c)
        default: break
        }
      }
    }
    c.start(queue: .main)
    do { try await ready.awaitValue(withDeadline: 6) } catch {
      if s === c { s = nil }
      c.cancel()
      throw error
    }
    lies(c)
    transmit(Self.conn, "receiver-0", ["type": "CONNECT"])
    ticker?.cancel()
    ticker = Task {
      while !Task.isCancelled {
        await pause(5)
        if Task.isCancelled { return }
        if Date().timeIntervalSince(lastHeard) > 20 {
          c.cancel()
          return
        }
        transmit(Self.beat, "receiver-0", ["type": "PING"])
      }
    }
  }

  private func lies(_ c: NWConnection) {
    c.receive(minimumIncompleteLength: 1, maximumLength: 1 << 16) { [weak self] d, _, finishPlayback, e in
      MainActor.assumeIsolated {
        guard let self, self.s === c else { return }
        if let d { self.handleData(d, c) }
        if finishPlayback || e != nil { c.cancel() } else { self.lies(c) }
      }
    }
  }

  private func dropConnection(_ c: NWConnection) {
    guard s === c else { return }
    ticker?.cancel()
    s = nil
    fallbackToTranscode()
    guard let d = device, !resumeAgain else { return }
    // After the phone wakes up the film is still playing on the Chromecast: attach again
    resumeAgain = true
    Task {
      for _ in 0..<3 where device != nil {
        do {
          try await connect(d)
          guard accept(try await queryDevice(Self.recv, "receiver-0", ["type": "GET_STATUS"])), let t = transport else { break }
          transmit(Self.conn, t, ["type": "CONNECT"])
          status(try await queryDevice(Self.media, t, ["type": "GET_STATUS"]))
          resumeAgain = false
          return
        } catch { await pause(2) }
      }
      resumeAgain = false
      finishPlayback(false)
    }
  }

  /// App back in the foreground.
  func resume() {
    if device != nil, let s, Date().timeIntervalSince(lastHeard) > 8 { s.cancel() }
  }

  private func fallbackToTranscode() {
    let o = pendingReplies.values
    pendingReplies = [:]
    o.forEach { $0.fail(UserError("Verbindung getrennt")) }
  }

  private func transmit(_ ns: String, _ dest: String, _ m: [String: Any]) {
    s?.send(content: CastFrame(source: "sender-0", dest: dest, ns: ns, payload: jsonText(m)).encode(), completion: .contentProcessed { _ in })
  }

  @discardableResult
  private func queryDevice(_ ns: String, _ dest: String, _ m: [String: Any], withDeadline: Double = 20) async throws -> J {
    guard s != nil else { throw UserError("Nicht verbunden") }
    lastRequestId += 1
    let id = lastRequestId, z = Deferred()
    pendingReplies[id] = z
    defer { pendingReplies[id] = nil }
    transmit(ns, dest, m.merging(["requestId": id]) { $1 })
    return try await z.awaitValue(withDeadline: withDeadline)
  }

  private func handleData(_ d: Data, _ c: NWConnection) {
    lastHeard = Date()
    buf.append(d)
    while buf.count >= 4 {
      let n = buf.prefix(4).reduce(0) { $0 << 8 | Int($1) }
      if n > 1 << 20 { return c.cancel() }
      if buf.count - 4 < n { return }
      let r = Data(buf.dropFirst(4).prefix(n))
      buf = Data(buf.dropFirst(4 + n))
      if let f = try? CastFrame.decode(r) { handleFrame(f) }
    }
  }

  private func handleFrame(_ f: CastFrame) {
    guard !f.payload.isEmpty else { return }
    let j = J(text: f.payload), mediaKind = j["type"].str
    if f.ns == Self.beat {
      if mediaKind == "PING" { transmit(Self.beat, f.source, ["type": "PONG"]) }
      return
    }
    if f.ns == Self.conn, mediaKind == "CLOSE", f.source == transport { return finishPlayback(false) }
    if mediaKind == "RECEIVER_STATUS" {
      if let v = j["status"]["volume"]["level"].num { volume = v }
      // Another app took over
      if let id = session, !resumeAgain, !j["status"]["applications"].list.contains(where: { $0["sessionId"].str == id }) {
        session = nil
        return finishPlayback(false)
      }
    } else if mediaKind == "MEDIA_STATUS" {
      status(j)
    }
    if let id = j["requestId"].int { pendingReplies.removeValue(forKey: id)?.fulfill(j) }
  }

  private func accept(_ j: J) -> Bool {
    guard let a = j["status"]["applications"].list.first(where: { $0["appId"].str == Self.app }) else { return false }
    transport = a["transportId"].str
    session = a["sessionId"].str
    return transport != nil
  }

  private func status(_ j: J) {
    guard let s = j["status"].list.first else { return }
    mediaSession = s["mediaSessionId"].int ?? mediaSession
    let z = s["playerState"].str
    playing = z == "PLAYING" || z == "BUFFERING"
    loading = z == "BUFFERING" || z == "LOADING"
    if let t = s["currentTime"].num {
      pos = t
      at = Date()
    }
    if let d = s["media"]["duration"].num, d > 0 { duration = d }
    if z == "IDLE", !isFetching {
      let why = s["idleReason"].str
      if why == "FINISHED" { finishPlayback(true) } else if why == "CANCELLED" || why == "ERROR" { finishPlayback(false) }
    }
  }

  private func finishPlayback(_ completed: Bool) {
    guard device != nil else { return }
    if !completed { clearPlayback() }
    onEnd?(completed)
  }

  private func clearPlayback() {
    device = nil
    ticker?.cancel()
    let c = s
    s = nil
    c?.cancel()
    fallbackToTranscode()
    transport = nil
    session = nil
    mediaSession = nil
    playing = false
    loading = false
    pos = 0
    duration = 0
  }

  /// Starts [url] (HLS) on the device. Subtitles are sent along as WebVTT.
  func load(_ f: Found, url: String, title: String, line: String? = nil, image: String? = nil, start: Double = 0, total: Double = 0, subtitle: String? = nil, play: Bool = true) async throws {
    if let d = device, d.name != f.name { await stop() }
    let freshCopy = device == nil || s == nil
    device = f
    loading = true
    pos = start
    at = Date()
    duration = total
    do {
      if freshCopy {
        try await connect(f)
        var st = try await queryDevice(Self.recv, "receiver-0", ["type": "LAUNCH", "appId": Self.app]), i = 0
        while !accept(st) {
          if st["type"].str == "LAUNCH_ERROR" || i > 12 { throw UserError("Chromecast startet nicht") }
          i += 1
          await pause(0.7)
          st = try await queryDevice(Self.recv, "receiver-0", ["type": "GET_STATUS"])
        }
        transmit(Self.conn, transport!, ["type": "CONNECT"])
      }
      guard let t = transport else { throw UserError("Nicht verbunden") }
      var meta: [String: Any] = ["metadataType": 0, "title": title]
      meta["subtitle"] = line
      meta["images"] = image.map { [["url": $0]] }
      var media: [String: Any] = [
        "contentId": url, "contentUrl": url, "contentType": "application/x-mpegurl", "streamType": "BUFFERED", "hlsSegmentFormat": "ts", "hlsVideoSegmentFormat": "mpeg2_ts", "duration": total, "metadata": meta,
        "textTrackStyle": ["backgroundColor": "#00000000", "foregroundColor": "#FFFFFFFF", "edgeType": "DROP_SHADOW", "edgeColor": "#000000FF", "fontScale": 1],
      ]
      var m: [String: Any] = ["type": "LOAD", "autoplay": play, "currentTime": start]
      if let subtitle {
        m["activeTrackIds"] = [1]
        media["tracks"] = [["trackId": 1, "type": "TEXT", "subtype": "SUBTITLES", "trackContentId": subtitle, "trackContentType": "text/vtt", "name": "Untertitel", "language": "de"] as [String: Any]]
      }
      m["media"] = media
      isFetching = true
      let r = try await queryDevice(Self.media, t, m)
      isFetching = false
      guard r["type"].str == "MEDIA_STATUS" else { throw UserError("Chromecast kann den Titel nicht abspielen") }
      status(r)
    } catch {
      isFetching = false
      clearPlayback()
      throw error
    }
  }

  private func cmd(_ type: String, _ additional: [String: Any] = [:]) async throws {
    guard let t = transport, let id = mediaSession else { return }
    status(try await queryDevice(Self.media, t, additional.merging(["type": type, "mediaSessionId": id]) { $1 }))
  }

  func toggle() async throws { try await cmd(playing ? "PAUSE" : "PLAY") }

  func seek(_ p: Double) async throws {
    pos = p
    at = Date()
    try await cmd("SEEK", ["currentTime": p])
  }

  func setVolume(_ v: Double) async throws {
    volume = v
    try await queryDevice(Self.recv, "receiver-0", ["type": "SET_VOLUME", "volume": ["level": v]])
  }

  func stop() async {
    if let id = session, s != nil {
      session = nil
      _ = try? await queryDevice(Self.recv, "receiver-0", ["type": "STOP", "sessionId": id], withDeadline: 3)
    }
    clearPlayback()
  }
}
