#if DEBUG
  import SwiftUI

  /// Starts the app with made-up titles from tool/demo.py, for simulator checks and the README pictures.
  enum DemoMode {
    private static let url = ProcessInfo.processInfo.environment["JD_DEMO"]
    static var isActive: Bool { url != nil }
    /// In tests nothing taps within five seconds while a film is playing.
    static let controlsStay = ProcessInfo.processInfo.environment["JD_KEEP_CONTROLS"] != nil
    private static var didRun = false

    static func configure() {
      guard let url else { return }
      let d = UserDefaults.standard, e = ProcessInfo.processInfo.environment
      if let b = Bundle.main.bundleIdentifier { d.removePersistentDomain(forName: b) }
      d.set("demo", forKey: "flutter.device_id")
      Store.set("w.design", e["JD_DESIGN"] ?? "DARK")
      if e["JD_EMPTY"] != nil { return }
      for (k, v) in [("jf.url", url), ("jf.user", "lena"), ("jf.name", "Lena"), ("sr.url", url)] { Store.set(k, v) }
      Store.set("sr.user", 1)
      Store.set("fertig", true)
      Store.setSecret("jf.token", "demo")
      Store.setSecret("sr.cookie", "connect.sid=demo")
      Store.setJson("tv", ["id": "demo", "name": "Wohnzimmer", "host": "127.0.0.1", "port": 1])
      for b in ["autumn", "forest", "canyon", "snow"] {
        guard let p = Bundle.main.path(forResource: b, ofType: "jpg"), let i = UIImage(contentsOfFile: p) else { continue }
        for g in ["w780", "w1280"] { ImageLoader.remember("https://image.tmdb.org/t/p/\(g)/\(b).jpg", i) }
      }
    }

    static func start() {
      if didRun || !app.ready { return }
      didRun = true
      Task {
        await app.refresh(force: true)
        let jf = app.jf
        guard let sea = try? await jf.item("sea"), let mountains = try? await jf.item("mountains"), let episodeItem = try? await jf.item("f26") else { return print("Vorführung: Server fehlt") }
        downloads.total = 128_000_000_000
        downloads.free = 47_300_000_000
        let a = Download(sea, 1, size: 4_100_000_000), b = Download(episodeItem, 1, size: 1_900_000_000), c = Download(mountains, 2, size: 1_400_000_000)
        a.state = "fertig"
        b.state = "fertig"
        c.state = "laden"
        c.progress = 0.62
        downloads.list = [a, b, c]
      }
      tv.link = .connected
      tv.state = J(["tv": ["name": "Wohnzimmer", "on": true, "keys": "all"], "vol": ["level": 34, "mute": false]])
      tvApps.present([TvApp("plezy", "Plezy", true), TvApp("mediathek", "Mediathek", true), TvApp("youtube", "YouTube", true)])
      if ProcessInfo.processInfo.environment["JD_TV"] != nil {
        tv.player = TvPlayer(j: J([
          "itemId": "sea", "title": "Der Leuchtturm", "line": "2023 · 118 Min · Drama", "type": "Movie", "dur": 118 * 60000, "pos": 76 * 60000, "playing": true, "qualities": ["Original · 1080p · 12 Mbit/s"],
          "audios": [["i": 1, "label": "Deutsch - Dolby Digital+ - 5.1"]], "audio": 1, "subs": [["i": 2, "label": "Deutsch"]], "sub": -1,
        ]))
      }
    }
  }
#endif
