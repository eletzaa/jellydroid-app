import SwiftUI

struct EntdeckenSeite: View {
  @State private var art = 0

  private func passend(_ l: [Media]) -> [Media] { app.visible(l).filter { art == 0 || (art == 2) == $0.isSeries } }

  private struct Block: Identifiable {
    let id: String, titel: [Media]
    var w = 200.0
    var anfragen = false
  }

  private var bloecke: [Block] {
    var l: [Block] = []
    if app.seerr.loggedIn {
      l.append(Block(id: "Beliebt", titel: app.trending, w: 280))
      l.append(Block(id: "Deine Anfragen", titel: app.requests, anfragen: true))
      for s in services { l.append(Block(id: "Neu bei \(s.name)", titel: app.onService[s.name] ?? [])) }
      l.append(Block(id: "Beliebte Filme", titel: app.movies))
      l.append(Block(id: "Beliebte Serien", titel: app.series))
    } else {
      l.append(Block(id: "Neu in deiner Mediathek", titel: app.latest, w: 280))
    }
    l += app.genreRows.map { Block(id: $0.name, titel: $0.titel) }
    return l.map { Block(id: $0.id, titel: passend($0.titel), w: $0.w, anfragen: $0.anfragen) }.filter { !$0.titel.isEmpty }
  }

  var body: some View {
    if app.offline {
      Seite {
        Kopf("Entdecken") { ProfilKnopf() }
        Leer("plug", "Keine Verbindung") { Knopf("Zu den Downloads", icon: "install", primary: true, onTap: zuDownloads) }
      }
    } else {
      let l = bloecke
      Seite(onRefresh: { await app.discover(force: true) }) {
        Kopf("Entdecken") {
          GeraeteKnopf()
          ProfilKnopf()
        }
        Suchknopf(text: "Filme, Serien, Personen") { seite(.suche("")) }.padding(EdgeInsets(top: 0, leading: 20, bottom: 10, trailing: 20))
        Chips(names: ["Alle", "Filme", "Serien"], current: art) { art = $0 }
        ForEach(l) { b in Reihe(b.id, onTap: b.anfragen ? { seite(.anfragen) } : nil) { ForEach(b.titel) { Kachel(m: $0, w: b.w) } } }
        if l.isEmpty { if app.loadingDisc { Lade() } else { Leer("compass", "Hier gibt es noch nichts") } }
      }
    }
  }
}

struct SucheSeite: View {
  let q: String
  @State private var text: String
  @State private var art = 0
  @State private var da: [Media] = []
  @State private var fehlt: [Media] = []
  @State private var laedt = false
  @State private var genres: [String] = []
  @Environment(\.dismiss) private var zurueck
  @Environment(\.farben) private var f

  init(q: String) {
    self.q = q
    _text = State(initialValue: q)
  }

  private var wort: String { text.trimmingCharacters(in: .whitespaces) }

  private var treffer: [Media] {
    func k(_ m: Media) -> String { "\(m.type)\(m.tmdb ?? "")" }
    let ids = Set(da.filter { $0.tmdb != nil }.map(k))
    return (da + fehlt.filter { !ids.contains(k($0)) }).filter { art == 0 || (art == 1) == $0.inLibrary }
  }

  var body: some View {
    let hits = treffer
    Seite {
      GlasGruppe(abstand: 14) {
        HStack(spacing: 10) {
          Rund("back", "Zurück", ic: 20) { zurueck() }
          Feld(text: $text, hint: "Filme, Serien, Personen", auto: q.isEmpty, suche: true, h: 48, taste: .search) { app.searched(wort) }
        }
      }
      .padding(EdgeInsets(top: 6, leading: 14, bottom: 14, trailing: 16))
      if wort.isEmpty {
        if !app.searches.isEmpty { Kasten(title: "Zuletzt gesucht") { ForEach(app.searches, id: \.self) { s in Zeile(s, icon: "clock") { text = s } } } }
        if !genres.isEmpty {
          Titelzeile(title: "Genres")
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 240), spacing: 12)], spacing: 12) {
            ForEach(Array(genres.enumerated()), id: \.element) { i, g in Genre(name: g, i: i) { text = g } }
          }
          .padding(.horizontal, 20)
        }
      } else {
        Chips(names: ["Alle", "Vorhanden", "Anfragen"], current: art) { art = $0 }
        if hits.isEmpty { if laedt { Lade(oben: 120) } else { Leer("search", "Nichts zu „\(wort)“ gefunden") } }
        ForEach(Array(hits.prefix(40).enumerated()), id: \.element.id) { i, m in Auftritt(index: i) { zeile(m) }.padding(EdgeInsets(top: 0, leading: 20, bottom: 4, trailing: 16)) }
      }
    }
    .task { if app.jf.loggedIn, !app.offline { genres = Array(((try? await app.jf.genres()) ?? []).prefix(8)) } }
    .task(id: wort) { await suche() }
    .onDisappear { if !da.isEmpty || !fehlt.isEmpty { app.searched(wort) } }
  }

  private func zeile(_ m: Media) -> some View {
    Bildzeile(image: m.image, title: m.title, sub: [m.kind, m.inLibrary ? nil : m.statusLabel ?? "Nicht in der Mediathek"].compactMap { $0 }.joined(separator: " · "), onTap: {
      app.searched(wort)
      zeigeDetail(m)
    }, right: {
      if m.inLibrary {
        Rund("play", "Abspielen", size: 40) { abspielen(m) }
      } else if m.statusLabel != nil {
        Ic(m.seerr == 5 ? "check" : "clock", size: 18).foregroundStyle(m.seerr == 5 ? f.okText : f.warm).frame(width: Mass.tipp, height: Mass.tipp)
      } else {
        Rund("plus", "Anfragen", size: 40) { anfrageBlatt(m) }
      }
    })
  }

  private func suche() async {
    let w = wort
    guard !w.isEmpty else {
      da = []
      fehlt = []
      return
    }
    laedt = true
    if w != q || !da.isEmpty { await pause(0.3) }
    if Task.isCancelled { return }
    async let a: Void = {
      let l = app.jf.loggedIn ? (try? await app.jf.search(w)) ?? [] : []
      if !Task.isCancelled { da = l }
    }()
    async let b: Void = {
      let l = app.seerr.loggedIn ? (try? await app.seerr.search(w)) ?? [] : []
      if !Task.isCancelled { fehlt = l }
    }()
    _ = await (a, b)
    if !Task.isCancelled { laedt = false }
  }

  private struct Genre: View {
    let name: String, i: Int
    let onTap: () -> Void
    private static let b = ["wald", "neon", "weltall", "meer", "schnee", "canyon", "stadt", "polarlicht"]
    var body: some View {
      Druck(label: name, onTap: onTap) {
        Color.clear.aspectRatio(2.2, contentMode: .fit)
          .overlay { Beispielbild(Self.b[i % Self.b.count]) }
          .overlay { LinearGradient(colors: [Color(argb: 0x4006_080E), Color(argb: 0xB806_080E)], startPoint: .top, endPoint: .bottom) }
          .overlay(alignment: .bottomLeading) { Text(name).disp(16, line: 20, .white).lineLimit(1).padding(.horizontal, 14).padding(.bottom, 10) }
          .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
      }
    }
  }
}

/// Mitgeliefertes Foto.
struct Beispielbild: View {
  let name: String
  init(_ name: String) { self.name = name }
  var body: some View {
    Color.clear.overlay { if let p = Bundle.main.path(forResource: name, ofType: "jpg"), let b = UIImage(contentsOfFile: p) { Image(uiImage: b).resizable().scaledToFill() } }.clipped()
  }
}
