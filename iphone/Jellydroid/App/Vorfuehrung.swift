#if DEBUG
  import SwiftUI

  /// Startet die App mit erfundenen Titeln von tool/demo.py, für Prüfungen im Simulator und die Bilder im README.
  enum Vorfuehrung {
    private static let url = ProcessInfo.processInfo.environment["JD_DEMO"]
    static var an: Bool { url != nil }
    /// Im Test tippt nichts innerhalb von fünf Sekunden, solange ein Film läuft.
    static let bedienungBleibt = ProcessInfo.processInfo.environment["JD_BLEIBT"] != nil
    private static var lief = false

    static func richteEin() {
      guard let url else { return }
      let d = UserDefaults.standard, e = ProcessInfo.processInfo.environment
      if let b = Bundle.main.bundleIdentifier { d.removePersistentDomain(forName: b) }
      d.set("vorfuehrung", forKey: "flutter.device_id")
      Store.set("w.design", e["JD_DESIGN"] ?? "DARK")
      if e["JD_LEER"] != nil { return }
      for (k, v) in [("jf.url", url), ("jf.user", "lena"), ("jf.name", "Lena"), ("sr.url", url)] { Store.set(k, v) }
      Store.set("sr.user", 1)
      Store.set("fertig", true)
      Store.setSecret("jf.token", "demo")
      Store.setSecret("sr.cookie", "connect.sid=demo")
      Store.setJson("tv", ["id": "demo", "name": "Wohnzimmer", "host": "127.0.0.1", "port": 1])
      for b in ["herbst", "wald", "canyon", "schnee"] {
        guard let p = Bundle.main.path(forResource: b, ofType: "jpg"), let i = UIImage(contentsOfFile: p) else { continue }
        for g in ["w780", "w1280"] { Bilder.merke("https://image.tmdb.org/t/p/\(g)/\(b).jpg", i) }
      }
    }

    static func start() {
      if lief || !app.ready { return }
      lief = true
      Task {
        await app.refresh(force: true)
        let jf = app.jf
        guard let meer = try? await jf.item("meer"), let berge = try? await jf.item("berge"), let folge = try? await jf.item("f26") else { return print("Vorführung: Server fehlt") }
        downloads.total = 128_000_000_000
        downloads.free = 47_300_000_000
        let a = Download(meer, 1, size: 4_100_000_000), b = Download(folge, 1, size: 1_900_000_000), c = Download(berge, 2, size: 1_400_000_000)
        a.state = "fertig"
        b.state = "fertig"
        c.state = "laden"
        c.progress = 0.62
        downloads.list = [a, b, c]
      }
      tv.link = .connected
      tv.state = J(["tv": ["name": "Wohnzimmer", "on": true, "keys": "all"], "vol": ["level": 34, "mute": false]])
      tvApps.zeige([TvApp("plezy", "Plezy", true), TvApp("mediathek", "Mediathek", true), TvApp("youtube", "YouTube", true)])
      if ProcessInfo.processInfo.environment["JD_TV"] != nil {
        tv.player = TvPlayer(j: J([
          "itemId": "meer", "title": "Der Leuchtturm", "line": "2023 · 118 Min · Drama", "type": "Movie", "dur": 118 * 60000, "pos": 76 * 60000, "playing": true, "qualities": ["Original · 1080p · 12 Mbit/s"],
          "audios": [["i": 1, "label": "Deutsch - Dolby Digital+ - 5.1"]], "audio": 1, "subs": [["i": 2, "label": "Deutsch"]], "sub": -1,
        ]))
      }
    }
  }
#endif
