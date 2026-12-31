import SwiftUI

struct ProfilKnopf: View {
  var body: some View {
    Druck(label: "Profil und Einstellungen", scale: 1.1, onTap: { seite(.einstellungen) }) {
      Avatar(app.jf.userName, 44, image: app.jf.loggedIn ? app.jf.profilbild(app.jf.userId) : nil).frame(width: Mass.tipp, height: Mass.tipp)
    }
  }
}

struct StartSeite: View {
  @Environment(\.farben) private var f

  var body: some View {
    let cw = app.visible(app.resume), next = app.visible(app.next), neu = app.visible(app.latest)
    if app.offline {
      Seite {
        Kopf("Start") { ProfilKnopf() }
        Hinweis(text: "Keine Verbindung. Downloads sind verfügbar.")
        DownloadListe(nurFertige: true)
      }
    } else if app.jfOk == false, neu.isEmpty {
      Seite(onRefresh: { await app.home(force: true) }) {
        Kopf("Start") { ProfilKnopf() }
        Leer("plug", app.jf.loggedIn ? "Jellyfin ist nicht erreichbar" : "Nicht bei Jellyfin angemeldet") {
          if app.jf.loggedIn { Knopf("Erneut verbinden", icon: "reset", primary: true, busy: app.loadingHome) { Task { await app.refresh(force: true) } } }
          Knopf(app.jf.loggedIn ? "Adresse prüfen" : "Anmelden", icon: "gear") { seite(.konten) }
        }
      }
    } else if let h = cw.first ?? next.first ?? neu.first {
      inhalt(h, Array(cw.dropFirst()), next.filter { $0.id != h.id }, neu)
    } else {
      Seite(onRefresh: { await app.home(force: true) }) {
        Kopf("Start") {
          GeraeteKnopf()
          ProfilKnopf()
        }
        if app.jfOk == nil || app.loadingHome { Lade(oben: 180) } else { Leer("lib", "Die Mediathek ist leer") }
      }
    }
  }

  private func inhalt(_ h: Media, _ rest: [Media], _ folgen: [Media], _ neu: [Media]) -> some View {
    Seite(oben: false, onRefresh: { await app.home(force: true) }) {
      ZStack(alignment: .bottomLeading) {
        Druck(label: h.title, scale: 1, onTap: { zeigeDetail(h) }) { Titelbild(url: h.backdrop, ersatz: h.image).frame(height: 500) }
        VStack(alignment: .leading, spacing: 0) {
          Text(h.title).disp(38, .fett, line: 42, spacing: -0.03, f.ink).lineLimit(2).minimumScaleFactor(0.7).allowsHitTesting(false)
          if !h.subtitle.isEmpty { Text(h.subtitle).txt(15, line: 20, f.dim).lineLimit(1).padding(.top, 2).allowsHitTesting(false) }
          if h.progress > 0 { Restzeit(m: h).padding(.top, 14) }
          GlasGruppe(abstand: 10) {
            HStack(spacing: 10) {
              Knopf(h.progress > 0 ? "Weiterschauen" : "Abspielen", icon: "play", primary: true, wide: true) { abspielen(h) }
              Rund("info", "Details", size: 48) { zeigeDetail(h) }
            }
          }
          .padding(.top, 16)
        }
        .frame(maxWidth: Mass.schmal, alignment: .leading).padding(EdgeInsets(top: 0, leading: 20, bottom: 4, trailing: 20))
      }
      .frame(height: 500)
      .overlay(alignment: .topTrailing) {
        GlasGruppe(abstand: 8, bild: true) {
          HStack(spacing: 4) {
            GeraeteKnopf(bild: true)
            ProfilKnopf()
          }
        }
        .padding(.trailing, 14).padding(.top, Fenster.oben + 6)
      }
      .padding(.bottom, 26)
      UpdateHinweis()
      if !rest.isEmpty { Reihe("Weiterschauen") { ForEach(rest) { Kachel(m: $0, w: 236, fortschritt: true, spielt: true) } } }
      if !folgen.isEmpty { Reihe("Nächste Folgen") { ForEach(folgen) { Kachel(m: $0, w: 200, spielt: true) } } }
      if tv.connected { AppReihe() }
      if !neu.isEmpty {
        Reihe("Neu in der Mediathek", onTap: {
          wege.mediathekTeil = 0
          app.wahl.set("sort", 1)
          zuReiter(2)
        }) { ForEach(neu) { Kachel(m: $0, w: 200) } }
      }
    }
  }
}

struct Hinweis: View {
  let text: String
  @Environment(\.farben) private var f
  var body: some View {
    HStack(spacing: 12) {
      Ic("info", size: 20)
      Text(text).txt(15, line: 20).frame(maxWidth: .infinity, alignment: .leading)
    }
    .foregroundStyle(f.ink).padding(.horizontal, 16).padding(.vertical, 14).background(f.a(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous)).padding(EdgeInsets(top: 0, leading: 20, bottom: 18, trailing: 20))
  }
}
