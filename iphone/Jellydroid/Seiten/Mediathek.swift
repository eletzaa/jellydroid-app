import SwiftUI

struct MediathekSeite: View {
  private static let teile = ["Filme", "Serien", "Sammlungen", "Merkliste", "Downloads"], typ = ["Movie", "Series", "BoxSet", "Movie,Series"]
  @State private var l: [Media]?
  @State private var anzahl = 0
  @State private var lauf = 0
  @State private var mehr = false
  @State private var fehler: String?
  @Environment(\.farben) private var f

  /// Ändert sich etwas davon, lädt die Seite neu.
  private var soll: String { "\(wege.mediathekTeil) \(app.wahl.i("sort")) \(app.wahl.b("unseen")) \(app.jf.loggedIn ? app.jf.userId ?? "" : "") \(app.offline)" }

  var body: some View {
    let t = wege.mediathekTeil, extra = t == 3 ? app.markedMissing : [], alle = extra + (l ?? [])
    Seite(onRefresh: { await lade() }, onEnde: { Task { await lade(weiter: true) } }) {
      Kopf("Mediathek") {
        Rund("search", "Suchen") { seite(.suche("")) }
        GeraeteKnopf()
        ProfilKnopf()
      }
      Chips(names: Self.teile, current: t) { wege.mediathekTeil = $0 }
      if t == 4 {
        DownloadListe()
      } else if app.offline {
        Leer("plug", "Keine Verbindung") { Knopf("Zu den Downloads", icon: "install", primary: true) { wege.mediathekTeil = 4 } }
      } else if let fehler, alle.isEmpty {
        Leer("plug", fehler) { Knopf("Erneut versuchen", icon: "reset", primary: true) { Task { await lade() } } }
      } else if l == nil {
        Lade()
      } else {
        if t != 2 { sortierung(t, anzahl + extra.count) }
        if alle.isEmpty {
          if t == 3 {
            Leer("mark", "Die Merkliste ist leer") { Knopf("Entdecken", icon: "compass", primary: true) { zuReiter(1) } }
          } else {
            Leer(t == 2 ? "lib" : "check", t == 2 ? "Keine Sammlungen" : app.wahl.b("unseen") ? "Alles gesehen" : "Nichts gefunden")
          }
        } else {
          Raster(l: alle) { m in
            if t == 2 { Kachel(m: m, sub: (m.childCount ?? 0) > 0 ? "\(m.childCount ?? 0) Titel" : " ") { seite(.sammlung(m)) } } else { Kachel(m: m, sub: m.isSeerr ? nil : unterzeile(m)) }
          }
        }
      }
    }
    .task(id: soll) {
      l = nil
      await lade()
    }
  }

  private func sortierung(_ t: Int, _ n: Int) -> some View {
    HStack {
      Druck(label: "Sortieren", onTap: { zeigeBlatt { Sortieren(teil: t) } }) {
        HStack(spacing: 8) {
          Text(Wahlen.sortierung[app.wahl.i("sort")]).disp(15, .mittel, line: 20, f.ink)
          Winkel(offen: false, size: 24)
        }
        .frame(height: Mass.tipp)
      }
      Spacer()
      Text("\(n) Titel\(t < 2 && app.wahl.b("unseen") ? " ungesehen" : "")").txt(13, line: 18, f.dim, ziffern: true)
    }
    .padding(EdgeInsets(top: 0, leading: 20, bottom: 8, trailing: 20))
  }

  private func lade(weiter: Bool = false) async {
    let t = wege.mediathekTeil
    if t == 4 || app.offline || !app.jf.loggedIn { return }
    if weiter, mehr || l == nil || (l?.count ?? 0) >= anzahl { return }
    if !weiter { lauf += 1 }
    let r = lauf
    mehr = true
    defer { if r == lauf { mehr = false } }
    do {
      let (neu, n) = try await app.jf.library(Self.typ[t], sort: t == 2 ? 0 : app.wahl.i("sort"), unseen: t < 2 && app.wahl.b("unseen"), favorites: t == 3, start: weiter ? l?.count ?? 0 : 0)
      guard r == lauf else { return }
      l = weiter ? (l ?? []) + neu : neu
      anzahl = n
      fehler = nil
    } catch { if r == lauf, !Task.isCancelled { fehler = AppModell.fehler(error) } }
  }
}

private struct Sortieren: View {
  let teil: Int
  var body: some View {
    Blattrahmen("Sortieren") {
      WahlKasten(unten: teil < 2 ? 14 : 0) {
        ForEach(Array(Wahlen.sortierung.enumerated()), id: \.offset) { i, s in
          Wahl(s, sel: app.wahl.i("sort") == i) {
            app.wahl.set("sort", i)
            wege.blatt = nil
          }
        }
      }
      if teil < 2 { Kasten(pad: .null) { Schalter("Nur Ungesehenes", app.wahl.b("unseen")) { app.wahl.set("unseen", $0) } } }
    }
  }
}

private func unterzeile(_ m: Media) -> String {
  let n = m.childCount ?? 0
  return [m.year.map(String.init), m.type == "Movie" && m.minuten > 0 ? "\(m.minuten) Min" : nil, m.type == "Series" && n > 0 ? (n == 1 ? "1 Staffel" : "\(n) Staffeln") : nil].compactMap { $0 }.joined(separator: " · ")
}

struct SammlungSeite: View {
  let m: Media
  @State private var l: [Media]?
  @State private var fehler: String?
  var body: some View {
    Seite {
      Unterkopf(m.name) { GeraeteKnopf() }
      if let fehler { Leer("plug", fehler) } else if let l { Raster(l: l) { Kachel(m: $0, sub: unterzeile($0)) } } else { Lade() }
    }
    .task {
      guard l == nil else { return }
      do { l = try await app.jf.boxItems(m.id) } catch { fehler = AppModell.fehler(error) }
    }
  }
}

struct AnfragenSeite: View {
  private static let st = ["Angefragt", "Genehmigt", "Lädt", "Verfügbar"]
  private static func stufe(_ m: Media) -> Int { (m.seerr ?? 0) >= 5 ? 3 : (m.seerr ?? 0) >= 3 ? 2 : m.requestStatus == 2 ? 1 : 0 }
  @Environment(\.farben) private var f

  var body: some View {
    Seite(schmal: true, onRefresh: { await app.loadRequests() }) {
      Unterkopf("Deine Anfragen")
      if app.requests.isEmpty { Leer("clock", "Noch keine Anfragen") }
      ForEach(Array(app.requests.enumerated()), id: \.element.id) { i, m in Auftritt(index: i) { karte(m) }.padding(EdgeInsets(top: 0, leading: 20, bottom: 10, trailing: 20)) }
    }
  }

  private func karte(_ m: Media) -> some View {
    let s = Self.stufe(m), nein = m.requestStatus == 3
    return Druck(scale: 0.985, onTap: { zeigeDetail(m) }) {
      HStack(spacing: 14) {
        Bildkachel(m.image, r: 14).frame(width: 124)
        VStack(alignment: .leading, spacing: 0) {
          Text(m.name).disp(16, line: 21, f.ink).lineLimit(2)
          Text(m.seerr == 4 ? "Einige Staffeln sind verfügbar" : m.kind).txt(13, line: 18, f.dim, ziffern: true).lineLimit(2)
          HStack(spacing: 4) { ForEach(0..<4, id: \.self) { n in Capsule().fill(nein ? f.a(0.16) : s == 3 ? Farben.ok : n <= s ? f.warm : f.a(0.16)).frame(height: 4) } }.padding(.top, 8).padding(.bottom, 4)
          Text(nein ? "Abgelehnt" : Self.st[s]).txt(13, line: 18, nein ? f.erText : f.ink)
        }
        .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
      }
      .padding(12).background(f.a(0.07), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
  }
}
