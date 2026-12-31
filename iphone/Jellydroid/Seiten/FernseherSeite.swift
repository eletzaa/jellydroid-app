import SwiftUI

@Observable
final class TvApp: Identifiable {
  let pkg: String, label: String, fav: Bool
  var bild: UIImage?
  var banner = false
  var id: String { pkg }
  init(_ pkg: String, _ label: String, _ fav: Bool) {
    self.pkg = pkg
    self.label = label
    self.fav = fav
  }
}

let tvApps = TvApps()

/// Apps am Fernseher mit ihren Bildern, einmal je Verbindung geladen.
@Observable
final class TvApps {
  @ObservationIgnored private var da = false
  private(set) var list: [TvApp] = []
  var favs: [TvApp] { list.contains(where: \.fav) ? list.filter(\.fav) : Array(list.prefix(6)) }

  func tvGeaendert() {
    if tv.connected, !da {
      da = true
      Task { await laden() }
    } else if !tv.connected {
      da = false
    }
  }

  func zeige(_ l: [TvApp]) { list = l }

  private func laden() async {
    do {
      let alt = Dictionary(list.map { ($0.pkg, $0) }) { a, _ in a }
      list = try await tv.call("apps")["apps"].list.map { a in
        let n = TvApp(a["pkg"].str ?? "", a["label"].str ?? "", a["fav"].bool), v = alt[n.pkg]
        n.bild = v?.bild
        n.banner = v?.banner ?? false
        return n
      }
      for a in list where a.bild == nil {
        if !tv.connected { return }
        guard let r = try? await tv.call("appimage", ["pkg": a.pkg]), let d = Data(base64Encoded: r["png"].str ?? "") else { continue }
        a.banner = r["banner"].bool
        a.bild = UIImage(data: d)
      }
    } catch { print("Apps: \(error)") }
  }
}

struct AppKachel: View {
  let a: TvApp
  var w: Double? = 112
  var onTap: (() -> Void)?

  var body: some View {
    Druck(label: a.label, onTap: {
      onTap?()
      sende {
        _ = try await tv.call("launch", ["pkg": a.pkg])
        meldung("\(a.label) startet am Fernseher")
      }
    }) {
      Color.clear.aspectRatio(16 / 9, contentMode: .fit)
        .overlay {
          if let b = a.bild, a.banner {
            Image(uiImage: b).resizable().scaledToFill()
          } else {
            namensfarbe(a.label).overlay {
              VStack(spacing: 3) {
                if let b = a.bild { Image(uiImage: b).resizable().scaledToFit().frame(height: 26).clipShape(RoundedRectangle(cornerRadius: 6)) }
                Text(a.label).disp(a.bild == nil ? 14 : 11, line: a.bild == nil ? 17 : 13, .white).lineLimit(a.bild == nil ? 2 : 1).multilineTextAlignment(.center).dynamicTypeSize(.large)
              }
              .padding(8)
            }
          }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
    .frame(width: w.map { CGFloat($0) })
  }
}

struct AppReihe: View {
  var body: some View {
    if !tvApps.favs.isEmpty {
      Reihe("Apps am Fernseher", onTap: { zeigeBlatt { AlleApps() } }) { ForEach(tvApps.favs) { AppKachel(a: $0) } }
    }
  }
}

private struct AlleApps: View {
  var body: some View {
    Blattrahmen("Apps am Fernseher") {
      LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) { ForEach(tvApps.list) { AppKachel(a: $0, w: nil) { wege.blatt = nil } } }
    }
  }
}

typealias Tastendruck = (_ key: String, _ lang: Bool) -> Void

struct FernseherSeite: View {
  @State private var vol: Double?
  @State private var drossel = Drossel()
  @State private var gemeldet = Date.distantPast

  var body: some View {
    if !tv.paired {
      Seite {
        Kopf("Fernseher")
        Leer("tv", "Kein Fernseher verbunden") { Knopf("Fernseher verbinden", icon: "plus", primary: true) { wege.zeige(.koppeln) } }
      }
    } else if tv.link == .unknown {
      Seite {
        Kopf(tv.name)
        Leer("tv", "Der Fernseher kennt dieses Handy nicht mehr") { Knopf("Neu verbinden", icon: "plus", primary: true) { wege.zeige(.koppeln) } }
      }
    } else if !tv.connected {
      let sucht = tv.link == .searching
      Seite {
        Kopf(tv.name) { Rund("gear", "Fernseher einstellen") { seite(.tvEinstellungen) } }
        Leer("tv", sucht ? "Verbindung wird aufgebaut" : app.wifi ? "Der Fernseher ist nicht erreichbar" : "Nur im Heimnetz erreichbar") {
          if sucht { Dreher() } else { Knopf("Erneut verbinden", icon: "reset", primary: true) { tv.networkChanged() } }
        }
      }
    } else if !tv.on {
      Seite {
        kopf
        UpdateHinweis()
        Leer("power", "Der Fernseher ist aus") { Knopf("Einschalten", icon: "power", primary: true) { schalte(true) } }
      }
    } else {
      Seite {
        kopf
        UpdateHinweis()
        steuerung.frame(maxWidth: Mass.schmal).frame(maxWidth: .infinity).padding(.horizontal, 20).padding(.bottom, 14)
        Reihe("", unten: 0) {
          Glasknopf(label: "Quelle", r: 16, onTap: {
            Haptik.wahl()
            zeigeBlatt { Quellen() }
          }) { Kacheltaste(text: "Quelle", icon: "source") }
          ForEach(tvApps.favs) { AppKachel(a: $0) }
        }
      }
    }
  }

  private func schalte(_ an: Bool) { sende { _ = try await tv.call("power", ["on": an]) } }

  private var kopf: some View {
    Kopf(tv.name) {
      Rund("gear", "Fernseher einstellen") { seite(.tvEinstellungen) }
      Rund("power", tv.on ? "Ausschalten" : "Einschalten", on: !tv.on) { schalte(!tv.on) }
    }
  }

  private func taste(_ k: String, _ lang: Bool = false) {
    Haptik.wahl()
    Task {
      do { _ = try await tv.call("key", lang ? ["k": k, "long": true] : ["k": k]) } catch {
        if (error as? TvError)?.code == "keys_blocked", -gemeldet.timeIntervalSinceNow < 6 { return }
        gemeldet = Date()
        meldung(AppModell.fehler(error))
      }
    }
  }

  private var steuerung: some View {
    let pad = app.wahl.i("pad")
    return VStack(spacing: 14) {
      Umschalter(names: ["Wischfeld", "Tasten"], current: pad) { app.wahl.set("pad", $0) }
      ZStack { if pad == 0 { Wischfeld(taste: taste).transition(.opacity) } else { Tastenkreuz(taste: taste).transition(.opacity) } }.animation(Zeit.kurz, value: pad)
      GlasGruppe {
        HStack(spacing: 0) {
          Rund("ret", "Zurück", size: 52) { taste("back") }
          Spacer(minLength: 0)
          Rund("house", "Startseite", size: 52) { taste("home") }
          Spacer(minLength: 0)
          Rund("sidebar", "Sidebar", size: 52) { taste("menu") }
          Spacer(minLength: 0)
          Rund("keyb", "Tastatur", size: 52) { zeigeBlatt { Schreiben() } }
        }
      }
      .padding(.horizontal, 6)
      GlasGruppe {
        HStack(spacing: 12) {
          Halten(icon: "minus", label: "Leiser", ic: 22) { lauter(-1) }
          if let v = tv.volume { Schieber(value: vol ?? (tv.muted ? 0 : Double(v) / 100), label: "Lautstärke", dick: true, onChange: { setze($0) }) { setze($0, ende: true) } } else { Spacer() }
          Halten(icon: "plus", label: "Lauter", ic: 22) { lauter(1) }
          Rund(tv.muted ? "mute" : "speaker", "Stumm", size: 52, on: tv.muted) { sende { _ = try await tv.call("mute") } }
        }
      }
      .padding(.horizontal, 6)
    }
  }

  private func lauter(_ d: Int) {
    Haptik.wahl()
    sende { _ = try await tv.call("vol", ["d": d]) }
  }

  private func setze(_ v: Double, ende: Bool = false) {
    vol = ende ? nil : v
    if drossel.darf(ende: ende) { sende { _ = try await tv.call("vol", ["set": Int((v * 100).rounded())]) } }
  }
}

/// Inhalt einer Kacheltaste in der Größe der App-Kacheln.
struct Kacheltaste: View {
  let text: String, icon: String
  @Environment(\.farben) private var f
  var body: some View {
    HStack(spacing: 8) {
      Ic(icon, size: 20)
      Text(text).disp(14, line: 17).lineLimit(1).dynamicTypeSize(.large)
    }
    .foregroundStyle(f.ink).frame(width: 112, height: 63)
  }
}

/// Wischen bewegt, tippen ist OK, halten ist OK lang.
struct Wischfeld: View {
  let taste: Tastendruck
  @State private var p = CGPoint.zero
  @State private var von = CGPoint.zero
  @State private var an = false
  @State private var bewegt = false
  @State private var lang = false
  @State private var uhr: Task<Void, Never>?
  @Environment(\.farben) private var f
  private static let schritt = 36.0

  var body: some View {
    Canvas { c, s in
      let nx = Int(s.width / 22), ny = Int(s.height / 22), x0 = (s.width - Double(nx - 1) * 22) / 2, y0 = (s.height - Double(ny - 1) * 22) / 2
      for x in 0..<max(0, nx) { for y in 0..<max(0, ny) { c.fill(Path(ellipseIn: CGRect(x: x0 + Double(x) * 22 - 1.5, y: y0 + Double(y) * 22 - 1.5, width: 3, height: 3)), with: .color(f.a(0.2))) } }
    }
    .overlay(alignment: .topLeading) {
      Circle().fill(Farben.wisch.opacity(lang ? 0.6 : 0.35)).frame(width: 64, height: 64).scaleEffect(!an ? 0.6 : lang ? 1.25 : 1).opacity(an ? 1 : 0)
        .animation(Zeit.kurz, value: an).animation(Zeit.kurz, value: lang).offset(x: p.x - 32, y: p.y - 32)
    }
    .frame(height: 250).clipShape(RoundedRectangle(cornerRadius: 40, style: .continuous)).contentShape(Rectangle())
    .glas(40, dunkel: f.dark, beweglich: true)
    .gesture(Beruehrung(tu: beruehrt))
    .onDisappear { uhr?.cancel() }
    .accessibilityElement().accessibilityLabel("Wischfeld: wischen bewegt, tippen ist OK, halten ist OK lang").accessibilityAddTraits(.isButton)
    .accessibilityAction { taste("ok", false) }
    .accessibilityScrollAction { e in taste(e == .leading ? "left" : e == .trailing ? "right" : e == .top ? "up" : "down", false) }
  }

  private func beruehrt(_ zustand: UIGestureRecognizer.State, _ ort: CGPoint) {
    switch zustand {
    case .began:
      p = ort
      von = ort
      an = true
      bewegt = false
      lang = false
      uhr = Task {
        await pause(0.5)
        if Task.isCancelled || bewegt { return }
        lang = true
        Haptik.stoss(.medium)
        taste("ok", true)
      }
    case .changed:
      p = ort
      let dx = ort.x - von.x, dy = ort.y - von.y
      if lang || (abs(dx) < Self.schritt && abs(dy) < Self.schritt) { return }
      bewegt = true
      uhr?.cancel()
      von = ort
      taste(abs(dx) > abs(dy) ? (dx > 0 ? "right" : "left") : (dy > 0 ? "down" : "up"), false)
    default:
      uhr?.cancel()
      if zustand == .ended, !bewegt, !lang { taste("ok", false) }
      an = false
      lang = false
    }
  }

  /// Greift ab dem ersten Kontakt, damit die Seite nicht mitrollt.
  private struct Beruehrung: UIGestureRecognizerRepresentable {
    let tu: (UIGestureRecognizer.State, CGPoint) -> Void
    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
      let g = UILongPressGestureRecognizer()
      g.minimumPressDuration = 0
      g.allowableMovement = .greatestFiniteMagnitude
      g.cancelsTouchesInView = false
      return g
    }
    func handleUIGestureRecognizerAction(_ g: UILongPressGestureRecognizer, context: Context) { tu(g.state, context.converter.localLocation) }
  }
}

struct Tastenkreuz: View {
  let taste: Tastendruck
  @Environment(\.farben) private var f

  var body: some View {
    ZStack {
      pfeil("up", "Hoch", 180).frame(width: 110, height: 74).frame(maxHeight: .infinity, alignment: .top)
      pfeil("down", "Runter", 0).frame(width: 110, height: 74).frame(maxHeight: .infinity, alignment: .bottom)
      pfeil("left", "Links", 90).frame(width: 74, height: 110).frame(maxWidth: .infinity, alignment: .leading)
      pfeil("right", "Rechts", 270).frame(width: 74, height: 110).frame(maxWidth: .infinity, alignment: .trailing)
      Glasknopf(label: "OK", onTap: { taste("ok", false) }, onLong: { taste("ok", true) }) { Text("OK").disp(20, line: 25, f.ink).dynamicTypeSize(.large).frame(width: 100, height: 100) }
    }
    .frame(width: 250, height: 250)
    .glas(Circle(), dunkel: f.dark)
    .frame(maxWidth: .infinity)
  }

  private func pfeil(_ key: String, _ label: String, _ grad: Double) -> some View {
    Wiederhole(label: label, tu: { taste(key, false) }) { Ic("chevD", size: 24).foregroundStyle(f.ink).rotationEffect(.degrees(grad)).frame(maxWidth: .infinity, maxHeight: .infinity) }
  }

  /// Wiederholt eine Taste, solange sie gehalten wird.
  private struct Wiederhole<I: View>: View {
    let label: String
    let tu: () -> Void
    @ViewBuilder let inhalt: I
    @State private var lauf: Task<Void, Never>?
    @State private var gezaehlt = false
    var body: some View {
      Druck(label: label, licht: true, onTap: { if !gezaehlt { tu() } }, gehalten: { an in
        lauf?.cancel()
        guard an else { return }
        gezaehlt = false
        lauf = Task {
          await pause(0.42)
          while !Task.isCancelled {
            gezaehlt = true
            tu()
            await pause(0.13)
          }
        }
      }) { inhalt }
      .onDisappear { lauf?.cancel() }
    }
  }
}

private struct Schreiben: View {
  @State private var text = ""
  @State private var uhr: Task<Void, Never>?
  var body: some View {
    Blattrahmen("Am Fernseher schreiben") {
      Feld(text: $text, hint: "Suchen", auto: true, onChange: {
        uhr?.cancel()
        let t = text
        uhr = Task {
          await pause(0.15)
          if !Task.isCancelled { sende { _ = try await tv.call("text", ["t": t]) } }
        }
      }) {
        uhr?.cancel()
        let t = text
        sende { _ = try await tv.call("text", ["t": t, "done": true]) }
        wege.blatt = nil
      }
    }
  }
}

private struct Quellen: View {
  @State private var l: [(id: String, label: String)]?
  @State private var fehler: String?

  var body: some View {
    Blattrahmen("Quelle") {
      if let fehler {
        Blattfehler(text: fehler)
      } else if let l {
        WahlKasten(unten: 0) {
          ForEach(l, id: \.id) { q in Wahl(q.label, sel: false) { waehle(q.id) } }
          Wahl("Quellen-Menü am Fernseher", sel: false) { waehle("menu") }
        }
      } else {
        Dreher().padding(30)
      }
    }
    .task { do { l = try await tv.call("sources")["sources"].list.map { ($0["id"].str ?? "", $0["label"].str ?? "") } } catch { fehler = AppModell.fehler(error) } }
  }

  private func waehle(_ id: String) {
    wege.blatt = nil
    sende { _ = try await tv.call("source", ["id": id]) }
  }
}

struct TvEinstellungen: View {
  @State private var c: J?
  private static let designs = ["AUTO", "DARK", "LIGHT"]

  var body: some View {
    Seite(schmal: true) {
      Unterkopf(tv.name)
      if tv.connected, let c {
        let players = c["players"].list
        Kasten(title: "Design am Fernseher") { ChipKasten(names: ["Dynamisch", "Dunkel", "Hell"], cur: Self.designs.firstIndex(of: c["theme"].str ?? "AUTO") ?? 0) { setze("theme", Self.designs[$0]) } }
        Kasten(title: "Wiedergabe") {
          if !players.isEmpty { Auswahl("Abspielen mit", players.map { $0["label"].str ?? "" }, players.firstIndex { $0["id"].str == c["player"].str } ?? 0) { setze("player", players[$0]["id"].str ?? "") } }
          if c["airplay"].da { Schalter("AirPlay-Empfang", c["airplay"].bool) { setze("airplay", $0) } }
        }
      } else {
        Kasten { Zeile("Verbindung") { Verbunden(ok: tv.connected) } }
      }
      Kasten(title: "Jellydroid am Fernseher") {
        Zeile("Updates", value: update.version.map { "V\($0) verfügbar" } ?? update.installed.map { "V\($0)" }, icon: "install", onTap: { seite(.update) })
        if update.offen > 0 { Zeile("Noch nicht eingerichtet", value: "\(update.offen)", icon: "sliders", onTap: { seite(.funktionen) }) }
      }
      Knopf("Fernseher entfernen", icon: "trash") {
        fragBlatt("\(tv.name) entfernen", "Entfernen", icon: "trash", nein: "Abbrechen") {
          if app.target == "tv" { app.target = "phone" }
          Task { await tv.forget() }
          zuReiter(3)
        }
      }
      .frame(maxWidth: .infinity)
    }
    .task(id: tv.connected) { await lade() }
  }

  private func setze(_ k: String, _ v: Any) {
    if var m = c?.map {
      m[k] = v
      c = J(m)
    }
    Task { await lade([k: v]) }
  }

  private func lade(_ p: [String: Any]? = nil) async {
    guard tv.connected else { return }
    do { c = try await tv.call("config", p) } catch { meldung(AppModell.fehler(error)) }
  }
}
