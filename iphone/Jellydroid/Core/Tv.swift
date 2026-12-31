import Foundation
import Observation

struct TvError: Error {
  let code: String
  var left: Int?
  init(_ code: String, _ left: Int? = nil) {
    self.code = code
    self.left = left
  }
}

/// What the Jellydroid player on the TV is playing.
struct TvPlayer {
  let j: J
  let at = Date()

  var itemId: String { j["itemId"].str ?? "" }
  var title: String { j["title"].str ?? "" }
  var line: String { j["line"].str ?? "" }
  var seriesId: String? { j["seriesId"].str }
  var episode: Bool { j["type"].str == "Episode" }
  var playing: Bool { j["playing"].bool }
  var loading: Bool { j["loading"].bool }
  var error: String? { j["error"].str }
  var duration: Double { (j["dur"].num ?? 0) / 1000 }
  var position: Double {
    let p = (j["pos"].num ?? 0) / 1000 + (playing && !loading ? Date().timeIntervalSince(at) : 0)
    return duration > 0 ? min(p, duration) : p
  }

  private func l(_ k: String) -> [(Int, String)] { j[k].list.map { ($0["i"].int ?? -1, $0["label"].str ?? "") } }
  var audios: [(Int, String)] { l("audios") }
  var subs: [(Int, String)] { l("subs") }
  var qualities: [String] { j["qualities"].list.compactMap(\.str) }
  var audio: Int { j["audio"].int ?? -1 }
  var sub: Int { j["sub"].int ?? -1 }
  var quality: Int { j["quality"].int ?? 0 }
  var prev: Bool { j["prev"].bool }
  var next: Bool { j["next"].bool }
}

struct PairLink: Equatable {
  let host: String, port: Int, id: String, name: String, secret: String

  /// jellydroid://pair?v=1&h=…&p=…&i=…&n=…&s=…
  static func parse(_ s: String) -> PairLink? {
    guard let u = URLComponents(string: s), u.scheme == "jellydroid", u.host == "pair" else { return nil }
    let q = Dictionary((u.queryItems ?? []).map { ($0.name, $0.value ?? "") }) { a, _ in a }
    guard let h = q["h"], let p = q["p"].flatMap(Int.init), let i = q["i"], let s = q["s"] else { return nil }
    return PairLink(host: h, port: p, id: i, name: q["n"] ?? "Fernseher", secret: s)
  }
}

private let socketSession = URLSession(configuration: .ephemeral)

/// WebSocket to the TV.
private func openSocket(_ host: String, _ port: Int) throws -> URLSessionWebSocketTask {
  let h = host.contains(":") ? "[\(host.replacingOccurrences(of: "%", with: "%25"))]" : host
  guard let u = URL(string: "ws://\(h):\(port)/v1") else { throw TvError("failed") }
  let ws = socketSession.webSocketTask(with: URLRequest(url: u, timeoutInterval: 6))
  ws.maximumMessageSize = 8 << 20
  ws.resume()
  return ws
}

private func withDeadline<T>(_ s: Double, _ ws: URLSessionWebSocketTask, _ f: () async throws -> T) async throws -> T {
  // A cancelled WebSocket also ends the wait for messages
  let timerTask = Task {
    try await Task.sleep(nanoseconds: UInt64(s * 1e9))
    ws.cancel()
  }
  defer { timerTask.cancel() }
  return try await f()
}

/// Pairing in progress: start shows the code on the TV, prove sends it back.
final class Pairing {
  let host: String, port: Int
  private var ws: URLSessionWebSocketTask?
  private var mac = Data()
  private var key = Data()
  private(set) var tvId = ""
  private(set) var name = ""

  init(_ host: String, _ port: Int) {
    self.host = host
    self.port = port
  }

  private func next() async throws -> J {
    guard let ws else { throw TvError("closed") }
    let m: URLSessionWebSocketTask.Message
    do { m = try await withDeadline(15, ws) { try await ws.receive() } } catch { throw TvError("closed") }
    guard case .string(let s) = m else { throw TvError("failed") }
    let j = J(text: s)
    if j["t"].str == "error" { throw TvError(j["e"].str ?? "failed", j["left"].int) }
    return j
  }

  func start(qr: Bool) async throws {
    let ws = try openSocket(host, port)
    self.ws = ws
    let own = PairKey()
    do {
      try await withDeadline(6, ws) {
        try await ws.send(.string(jsonText(["t": "pair", "v": 1, "id": Store.deviceId, "name": "iPhone", "pk": own.pub.base64EncodedString(), "qr": qr])))
      }
    } catch { throw TvError("failed") }
    let a = try await next()
    tvId = a["id"].str ?? ""
    name = a["name"].str ?? "Fernseher"
    let k = try pairKeys(own, Data(base64Encoded: a["pk"].str ?? "") ?? Data())
    mac = k.mac
    key = k.device
  }

  /// A wrong code throws TvError with the number of attempts left.
  func prove(_ code: String) async throws {
    try await ws?.send(.string(jsonText(["t": "proof", "mac": hmac(mac, proofText("phone", code, Store.deviceId, tvId)).base64EncodedString()])))
    let r = try await next()
    guard r["t"].str == "paired", same(Data(base64Encoded: r["mac"].str ?? "") ?? Data(), hmac(mac, proofText("tv", code, Store.deviceId, tvId))) else { throw TvError("failed") }
    tv.adopt(id: tvId, name: name, host: host, port: port, key: key.base64EncodedString())
    close()
  }

  func close() {
    ws?.cancel(with: .normalClosure, reason: nil)
    ws = nil
  }
}

enum TvLink { case none, searching, connected, away, unknown }

let tv = Tv()

/// Connection to the paired TV. Reconnects on its own while the app is open.
@Observable
final class Tv {
  let finder = Finder("_jellydroid._tcp")

  private var saved = Store.json("tv")
  var paired: Bool { saved.map != nil }
  var id: String { saved["id"].str ?? "" }
  var name: String { state["tv"]["name"].str ?? saved["name"].str ?? "Fernseher" }

  var link = TvLink.none
  var state = J(nil)
  var connected: Bool { link == .connected }
  var on: Bool { !(state["tv"]["on"].exists && !state["tv"]["on"].bool) }
  var allKeys: Bool { state["tv"]["keys"].str == "all" }
  var volume: Int? { state["vol"]["level"].int }
  var muted: Bool { state["vol"]["mute"].bool }
  var player: TvPlayer?

  @ObservationIgnored private var ws: URLSessionWebSocketTask?
  @ObservationIgnored private var up: Sealer?
  @ObservationIgnored private var down: Sealer?
  @ObservationIgnored private var lastRequestId = 0
  @ObservationIgnored private var fails = 0
  @ObservationIgnored private var run = 0
  @ObservationIgnored private var pendingReplies: [Int: Deferred] = [:]
  @ObservationIgnored private var pendingTask: Task<Void, Never>?
  @ObservationIgnored private(set) var active = false
  /// After every change of state.
  @ObservationIgnored var onStateChange: (() -> Void)?

  private func saveChanges(_ j: [String: Any]?) {
    Store.setJson("tv", j)
    saved = J(j)
  }

  func adopt(id: String, name: String, host: String, port: Int, key: String) {
    Store.setSecret("tv.key", key)
    saveChanges(["id": id, "name": name, "host": host, "port": port])
    drop()
    state = J(nil)
    player = nil
    active = true
    connect()
  }

  /// App in the foreground.
  func resume() {
    active = true
    fails = 0
    if paired, ws == nil, link != .unknown { connect() }
  }

  /// App in the background: close the connection cleanly, otherwise iOS would cut it.
  func pause() {
    active = false
    pendingTask?.cancel()
    drop()
    finder.stop()
    if paired { link = .searching }
  }

  func networkChanged() {
    guard active, paired else { return }
    drop()
    fails = 0
    finder.restart()
    connect()
  }

  private func drop() {
    run += 1
    ws?.cancel(with: .normalClosure, reason: nil)
    ws = nil
    let o = pendingReplies.values
    pendingReplies = [:]
    o.forEach { $0.fail(TvError("failed")) }
  }

  private func connect() {
    pendingTask?.cancel()
    guard paired, active, let key = Store.secret("tv.key").flatMap({ Data(base64Encoded: $0) }) else { return }
    run += 1
    let r = run
    if link != .away { link = .searching }
    finder.start()
    Task { await openConnection(r, key) }
  }

  private func openConnection(_ r: Int, _ key: Data) async {
    // First the last address, then whatever was found on the home network
    var tried = Set<String>(), foreign = false
    for roundCount in 0..<2 where r == run && !foreign {
      var candidates = roundCount == 0 ? [(saved["host"].str ?? "", saved["port"].int ?? 0)] : []
      candidates += finder.found.filter { $0.attrs["id"] == id }.map { ($0.host, $0.port) }
      for (host, port) in candidates {
        if r != run { return }
        guard tried.insert("\(host):\(port)").inserted else { continue }
        do {
          try await runSession(r, host, port, key)
          return
        } catch let e as TvError where e.code == "unknown_phone" {
          foreign = true
          break
        } catch {}
      }
      if roundCount == 0, !foreign { await Jellydroid.pause(1.5) }
    }
    guard r == run else { return }
    if foreign {
      link = .unknown
      return
    }
    link = .away
    state = J(nil)
    player = nil
    onStateChange?()
    tryAgain()
  }

  private func tryAgain() {
    pendingTask?.cancel()
    guard active else { return }
    let s = [2.0, 5, 10, 20, 30][min(fails, 4)]
    fails += 1
    pendingTask = Task {
      await Jellydroid.pause(s)
      if !Task.isCancelled { connect() }
    }
  }

  private func runSession(_ r: Int, _ host: String, _ port: Int, _ key: Data) async throws {
    let ws = try openSocket(host, port), mine = Store.randomBytes(16)
    do {
      try await withDeadline(6, ws) {
        try await ws.send(.string(jsonText(["t": "hello", "v": 1, "id": Store.deviceId, "n": mine.base64EncodedString()])))
        guard case .string(let s) = try await ws.receive() else { throw TvError("failed") }
        let j = J(text: s)
        guard j["t"].str == "hello", let n = Data(base64Encoded: j["n"].str ?? "") else { throw TvError(j["e"].str ?? "failed") }
        let k = sessionKeys(key, mine, n)
        up = Sealer(k.up)
        down = Sealer(k.down)
      }
    } catch {
      ws.cancel()
      throw error
    }
    guard r == run else {
      ws.cancel()
      return
    }
    self.ws = ws
    fails = 0
    lies(ws, r)
    setState(try await call("state"))
    guard r == run else { return }
    link = .connected
    saveChanges(["id": id, "host": host, "port": port, "name": name])
    onStateChange?()
    heartbeat(ws, r)
  }

  private func lies(_ ws: URLSessionWebSocketTask, _ r: Int) {
    Task {
      do {
        while r == run {
          guard case .data(let d) = try await ws.receive(), r == run, let down else { break }
          message(J(text: try down.open(d)))
        }
      } catch {}
      ws.cancel()
      guard r == run, self.ws === ws else { return }
      drop()
      link = .searching
      tryAgain()
    }
  }

  /// Notices when the TV disappears without saying goodbye.
  private func heartbeat(_ ws: URLSessionWebSocketTask, _ r: Int) {
    Task {
      while r == run {
        await Jellydroid.pause(15)
        guard r == run else { return }
        let z = Deferred()
        ws.sendPing { e in
          Task { @MainActor in
            if let e { z.fail(e) } else { z.fulfill() }
          }
        }
        do { try await z.awaitValue(withDeadline: 15) } catch { ws.cancel() }
      }
    }
  }

  private func message(_ j: J) {
    if j["ev"].str == "state" {
      setState(j["d"])
      onStateChange?()
    } else if j["ev"].str == "unpaired" {
      Task { await forget(tell: false) }
    } else if let i = j["id"].int, let z = pendingReplies.removeValue(forKey: i) {
      if j["ok"].bool { z.fulfill(j["r"]) } else { z.fail(TvError(j["e"].str ?? "failed")) }
    }
  }

  private func setState(_ s: J) {
    state = s
    player = s["player"].exists ? TvPlayer(j: s["player"]) : nil
  }

  /// Changes part of state before the TV reports it.
  func applyValue(_ k: String, _ v: J) {
    var m = state.map ?? [:]
    m[k] = v.v
    state = J(m)
    onStateChange?()
  }

  @discardableResult
  func call(_ method: String, _ p: [String: Any]? = nil) async throws -> J {
    guard let ws, let up else { throw TvError("failed") }
    lastRequestId += 1
    let id = lastRequestId, z = Deferred()
    pendingReplies[id] = z
    defer { pendingReplies[id] = nil }
    var m: [String: Any] = ["id": id, "m": method]
    m["p"] = p
    // Encrypt and send in the same order, otherwise the counter is off
    ws.send(.data(try up.seal(jsonText(m)))) { _ in }
    return try await z.awaitValue(withDeadline: 15, TvError("failed"))
  }

  func play(_ item: String, pos: Double? = nil, audio: Int? = nil, sub: Int? = nil) async throws {
    var p: [String: Any] = ["itemId": item, "playing": true]
    p["pos"] = pos.map { Int($0 * 1000) }
    p["audio"] = audio
    p["sub"] = sub
    try await call("play", p)
  }

  func cmd(_ what: String, _ v: Int? = nil) async throws {
    var p: [String: Any] = ["do": what]
    p["v"] = v
    try await call("player", p)
  }

  /// Stops playback on the TV and returns title and position.
  func take() async throws -> (id: String, pos: Double) {
    let r = try await call("take")
    return (r["itemId"].str ?? "", (r["pos"].num ?? 0) / 1000)
  }

  func forget(tell: Bool = true) async {
    if tell, connected { _ = try? await call("unpair") }
    pendingTask?.cancel()
    drop()
    Store.setSecret("tv.key", nil)
    saveChanges(nil)
    link = .none
    state = J(nil)
    player = nil
    onStateChange?()
  }
}
