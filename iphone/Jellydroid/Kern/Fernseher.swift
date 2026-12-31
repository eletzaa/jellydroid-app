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

/// Was am Fernseher im Jellydroid-Player läuft.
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

private let leitungen = URLSession(configuration: .ephemeral)

/// WebSocket zum Fernseher.
private func leitung(_ host: String, _ port: Int) throws -> URLSessionWebSocketTask {
  let h = host.contains(":") ? "[\(host.replacingOccurrences(of: "%", with: "%25"))]" : host
  guard let u = URL(string: "ws://\(h):\(port)/v1") else { throw TvError("failed") }
  let ws = leitungen.webSocketTask(with: URLRequest(url: u, timeoutInterval: 6))
  ws.maximumMessageSize = 8 << 20
  ws.resume()
  return ws
}

private func frist<T>(_ s: Double, _ ws: URLSessionWebSocketTask, _ f: () async throws -> T) async throws -> T {
  // Ein abgebrochener WebSocket beendet auch das Warten auf Nachrichten
  let uhr = Task {
    try await Task.sleep(nanoseconds: UInt64(s * 1e9))
    ws.cancel()
  }
  defer { uhr.cancel() }
  return try await f()
}

/// Laufende Kopplung: start zeigt den Code am Fernseher, prove schickt ihn zurück.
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
    do { m = try await frist(15, ws) { try await ws.receive() } } catch { throw TvError("closed") }
    guard case .string(let s) = m else { throw TvError("failed") }
    let j = J(text: s)
    if j["t"].str == "error" { throw TvError(j["e"].str ?? "failed", j["left"].int) }
    return j
  }

  func start(qr: Bool) async throws {
    let ws = try leitung(host, port)
    self.ws = ws
    let own = PairKey()
    do {
      try await frist(6, ws) {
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

  /// Bei falschem Code kommt TvError mit der Zahl der übrigen Versuche.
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

/// Verbindung zum gekoppelten Fernseher. Verbindet sich von selbst neu, solange die App offen ist.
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
  var on: Bool { !(state["tv"]["on"].da && !state["tv"]["on"].bool) }
  var allKeys: Bool { state["tv"]["keys"].str == "all" }
  var volume: Int? { state["vol"]["level"].int }
  var muted: Bool { state["vol"]["mute"].bool }
  var player: TvPlayer?

  @ObservationIgnored private var ws: URLSessionWebSocketTask?
  @ObservationIgnored private var up: Sealer?
  @ObservationIgnored private var down: Sealer?
  @ObservationIgnored private var nr = 0
  @ObservationIgnored private var fails = 0
  @ObservationIgnored private var run = 0
  @ObservationIgnored private var offen: [Int: Zusage<J>] = [:]
  @ObservationIgnored private var spaeter: Task<Void, Never>?
  @ObservationIgnored private(set) var active = false
  /// Nach jeder Änderung von state.
  @ObservationIgnored var geaendert: (() -> Void)?

  private func speichere(_ j: [String: Any]?) {
    Store.setJson("tv", j)
    saved = J(j)
  }

  func adopt(id: String, name: String, host: String, port: Int, key: String) {
    Store.setSecret("tv.key", key)
    speichere(["id": id, "name": name, "host": host, "port": port])
    drop()
    state = J(nil)
    player = nil
    active = true
    connect()
  }

  /// App im Vordergrund.
  func resume() {
    active = true
    fails = 0
    if paired, ws == nil, link != .unknown { connect() }
  }

  /// App im Hintergrund: Verbindung sauber schließen, iOS würde sie sonst abreißen lassen.
  func pause() {
    active = false
    spaeter?.cancel()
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
    let o = offen.values
    offen = [:]
    o.forEach { $0.brich(TvError("failed")) }
  }

  private func connect() {
    spaeter?.cancel()
    guard paired, active, let key = Store.secret("tv.key").flatMap({ Data(base64Encoded: $0) }) else { return }
    run += 1
    let r = run
    if link != .away { link = .searching }
    finder.start()
    Task { await verbinde(r, key) }
  }

  private func verbinde(_ r: Int, _ key: Data) async {
    // Erst die letzte Adresse, dann was im Heimnetz gefunden wurde
    var tried = Set<String>(), fremd = false
    for runde in 0..<2 where r == run && !fremd {
      var wo = runde == 0 ? [(saved["host"].str ?? "", saved["port"].int ?? 0)] : []
      wo += finder.found.filter { $0.attrs["id"] == id }.map { ($0.host, $0.port) }
      for (host, port) in wo {
        if r != run { return }
        guard tried.insert("\(host):\(port)").inserted else { continue }
        do {
          try await sitzung(r, host, port, key)
          return
        } catch let e as TvError where e.code == "unknown_phone" {
          fremd = true
          break
        } catch {}
      }
      if runde == 0, !fremd { await Jellydroid.pause(1.5) }
    }
    guard r == run else { return }
    if fremd {
      link = .unknown
      return
    }
    link = .away
    state = J(nil)
    player = nil
    geaendert?()
    nochmal()
  }

  private func nochmal() {
    spaeter?.cancel()
    guard active else { return }
    let s = [2.0, 5, 10, 20, 30][min(fails, 4)]
    fails += 1
    spaeter = Task {
      await Jellydroid.pause(s)
      if !Task.isCancelled { connect() }
    }
  }

  private func sitzung(_ r: Int, _ host: String, _ port: Int, _ key: Data) async throws {
    let ws = try leitung(host, port), mine = Store.randomBytes(16)
    do {
      try await frist(6, ws) {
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
    speichere(["id": id, "host": host, "port": port, "name": name])
    geaendert?()
    klopfe(ws, r)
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
      nochmal()
    }
  }

  /// Merkt, wenn der Fernseher ohne Abschied verschwindet.
  private func klopfe(_ ws: URLSessionWebSocketTask, _ r: Int) {
    Task {
      while r == run {
        await Jellydroid.pause(15)
        guard r == run else { return }
        let z = Zusage<Void>()
        ws.sendPing { e in
          Task { @MainActor in
            if let e { z.brich(e) } else { z.erfuelle(()) }
          }
        }
        do { try await z.wert(frist: 15) } catch { ws.cancel() }
      }
    }
  }

  private func message(_ j: J) {
    if j["ev"].str == "state" {
      setState(j["d"])
      geaendert?()
    } else if j["ev"].str == "unpaired" {
      Task { await forget(tell: false) }
    } else if let i = j["id"].int, let z = offen.removeValue(forKey: i) {
      if j["ok"].bool { z.erfuelle(j["r"]) } else { z.brich(TvError(j["e"].str ?? "failed")) }
    }
  }

  private func setState(_ s: J) {
    state = s
    player = s["player"].da ? TvPlayer(j: s["player"]) : nil
  }

  /// Ändert einen Teil von state, bevor der Fernseher ihn meldet.
  func setze(_ k: String, _ v: J) {
    var m = state.map ?? [:]
    m[k] = v.v
    state = J(m)
    geaendert?()
  }

  @discardableResult
  func call(_ method: String, _ p: [String: Any]? = nil) async throws -> J {
    guard let ws, let up else { throw TvError("failed") }
    nr += 1
    let id = nr, z = Zusage<J>()
    offen[id] = z
    defer { offen[id] = nil }
    var m: [String: Any] = ["id": id, "m": method]
    m["p"] = p
    // Verschlüsseln und Absenden in derselben Reihenfolge, sonst passt der Zähler nicht
    ws.send(.data(try up.seal(jsonText(m)))) { _ in }
    return try await z.wert(frist: 15, TvError("failed"))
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

  /// Beendet die Wiedergabe am Fernseher und liefert Titel und Stelle.
  func take() async throws -> (id: String, pos: Double) {
    let r = try await call("take")
    return (r["itemId"].str ?? "", (r["pos"].num ?? 0) / 1000)
  }

  func forget(tell: Bool = true) async {
    if tell, connected { _ = try? await call("unpair") }
    spaeter?.cancel()
    drop()
    Store.setSecret("tv.key", nil)
    speichere(nil)
    link = .none
    state = J(nil)
    player = nil
    geaendert?()
  }
}
