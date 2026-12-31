import SwiftUI

struct EinstellungenSeite: View {
  private static let designs = ["SYS", "DARK", "LIGHT"]
  @Environment(\.farben) private var f

  var body: some View {
    let an = ["pReq", "pEp", "pDl"].count { app.wahl.b($0) }
    Seite(schmal: true) {
      Unterkopf("Einstellungen")
      Druck(scale: 0.985, onTap: { zeigeBlatt { Profile() } }) {
        HStack(spacing: 16) {
          Avatar(app.jf.userName, 64, image: app.jf.loggedIn ? app.jf.profilbild(app.jf.userId) : nil)
          VStack(alignment: .leading, spacing: 0) {
            Text(app.jf.loggedIn ? app.jf.userName : "Nicht angemeldet").disp(20, line: 26, f.ink)
            Text("Jellyfin-Profil").txt(13, line: 18, f.dim)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          Ic("chevR", size: 14).foregroundStyle(f.a(0.5))
        }
        .padding(EdgeInsets(top: 0, leading: 20, bottom: 26, trailing: 20))
      }
      Kasten(title: "Design") { ChipKasten(names: ["System", "Dunkel", "Hell"], cur: Self.designs.firstIndex(of: app.wahl.design) ?? 0) { app.wahl.set("design", Self.designs[$0]) } }
      Kasten(title: "Konten") {
        Zeile("Jellyfin", icon: "play", onTap: { seite(.konten) }) { Verbunden(ok: app.jf.loggedIn && app.jfOk != false) }
        Zeile("Seerr", icon: "plus", onTap: { seite(.konten) }) { Verbunden(ok: app.seerr.loggedIn && app.srOk != false) }
      }
      Kasten(title: "App") {
        Zeile("Wiedergabe", icon: "sliders", onTap: { seite(.wiedergabe) })
        Zeile("Downloads", value: Wahlen.laden[app.wahl.i("dlq")], icon: "install", onTap: { seite(.downloads) })
        Zeile("Mitteilungen", value: "\(an) an", icon: "bell", onTap: { seite(.mitteilungen) })
        if !app.hidden.isEmpty { Zeile("Ausgeblendete Titel", value: "\(app.hidden.count)", icon: "eyeoff", onTap: ausgeblendete) }
      }
      Kasten(title: "Fernseher") {
        if tv.paired { Zeile(tv.name, value: tv.connected ? (tv.on ? "An" : "Aus") : "Nicht erreichbar", icon: "tv", onTap: { seite(.tvEinstellungen) }) }
        Zeile(tv.paired ? "Anderen Fernseher verbinden" : "Fernseher hinzufügen", icon: "plus", onTap: { wege.zeige(.koppeln) })
      }
      Kasten(title: "Info") {
        Zeile("Version", value: appVersion)
        Zeile("Quellcode", onTap: { oeffne("https://github.com/eletzaa/jellydroidtv") })
        Zeile("Lizenzen", onTap: { seite(.lizenzen) })
      }
    }
  }

  private func ausgeblendete() {
    zeigeBlatt {
      Blattrahmen("Ausgeblendete Titel") {
        Knopf("Wieder anzeigen", icon: "reset", primary: true, wide: true) {
          app.unhideAll()
          wege.blatt = nil
        }
      }
    }
  }
}

struct Profile: View {
  @State private var alle: [(id: String, name: String)] = []
  @Environment(\.farben) private var f

  private var l: [(id: String, name: String)] {
    guard let id = app.jf.userId, app.jf.loggedIn, !alle.contains(where: { $0.id == id }) else { return alle }
    return [(id, app.jf.userName)] + alle
  }

  var body: some View {
    Blattrahmen("Profil") {
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 14, alignment: .top)], spacing: 16) {
        ForEach(l, id: \.id) { u in
          let hier = u.id == app.jf.userId
          Druck(label: u.name, gewaehlt: hier, onTap: { if hier { wege.blatt = nil } else { seite(.anmelden(u.name)) } }) {
            VStack(spacing: 8) {
              Avatar(u.name, 64, image: app.jf.profilbild(u.id)).padding(6).overlay { Circle().strokeBorder(hier ? Farben.ok : .clear, lineWidth: 3) }
              Text(u.name).txt(13, line: 18, f.ink).lineLimit(1)
            }
          }
        }
      }
      .padding(.vertical, 12)
      Knopf("Mit anderem Profil anmelden", icon: "plus", wide: true) { seite(.anmelden("")) }
    }
    .task { alle = (try? await app.jf.publicUsers()) ?? [] }
  }
}

struct KontenSeite: View {
  @State private var jf = app.jf.url
  @State private var sr = app.seerr.url
  @State private var prueft = false

  var body: some View {
    let j = jf.trimmingCharacters(in: .whitespaces), s = sr.trimmingCharacters(in: .whitespaces), rand = EdgeInsets(top: 0, leading: 20, bottom: 14, trailing: 20)
    Seite(schmal: true) {
      Unterkopf("Konten")
      Feld(label: "Jellyfin", text: $jf, hint: "https://", adresse: true, onDone: { Task { await speichern(true) } }).padding(rand)
      Kasten {
        Zeile("Angemeldet als", value: app.jf.loggedIn ? app.jf.userName : "Niemand", onTap: { if app.jf.loggedIn { zeigeBlatt { Profile() } } else { seite(.anmelden("")) } })
        Zeile("Verbindung", onTap: { Task { await app.home(force: true) } }) { Verbunden(ok: app.jf.loggedIn && app.jfOk != false) }
      }
      if j != app.jf.url { Knopf("Adresse speichern", icon: "check", primary: true, busy: prueft) { Task { await speichern(true) } }.frame(maxWidth: .infinity).padding(.bottom, 26) }
      Feld(label: "Seerr", text: $sr, hint: "https://", adresse: true, onDone: { Task { await speichern(false) } }).padding(rand)
      Kasten { Zeile("Verbindung", onTap: { Task { await app.discover(force: true) } }) { Verbunden(ok: app.seerr.loggedIn && app.srOk != false) } }
      if s != app.seerr.url || (!app.seerr.loggedIn && !s.isEmpty) {
        Knopf(s == app.seerr.url ? "Bei Seerr anmelden" : "Adresse speichern", icon: "check", primary: true, busy: prueft) { Task { await speichern(false) } }.frame(maxWidth: .infinity).padding(.bottom, 26)
      }
      Knopf("Abmelden", icon: "close") {
        zeigeBlatt {
          Blattrahmen("Abmelden") {
            VStack(spacing: 10) {
              Knopf("Abmelden", icon: "close", primary: true, wide: true) { abmelden(false) }
              if !downloads.list.isEmpty { Knopf("Abmelden und Downloads löschen", icon: "trash", wide: true) { abmelden(true) } }
            }
          }
        }
      }
      .frame(maxWidth: .infinity)
    }
  }

  private func abmelden(_ downloadsWeg: Bool) {
    wege.blatt = nil
    Task {
      if play.active { await play.stop() }
      if downloadsWeg { downloads.removeAll() }
      await app.logout()
    }
  }

  private func speichern(_ jellyfin: Bool) async {
    prueft = true
    defer {
      prueft = false
      Task { await app.refresh(force: true) }
    }
    do {
      if jellyfin {
        try await app.jf.probe(jf)
        jf = app.jf.url
        if !app.jf.loggedIn { return seite(.anmelden("")) }
      } else if sr.trimmingCharacters(in: .whitespaces).isEmpty {
        app.seerr.logout()
      } else {
        try await app.seerr.probe(sr)
        sr = app.seerr.url
        if !app.seerr.loggedIn { try await seerrAnmelden() }
      }
      meldung("Gespeichert")
    } catch is FalscherServer {
      meldung(jellyfin ? "Unter der Adresse antwortet kein Jellyfin" : "Unter der Adresse antwortet kein Seerr")
    } catch { meldung(AppModell.fehler(error)) }
  }
}

private func waehle(_ k: String, _ t: String, _ o: [String]) -> Auswahl { Auswahl(t, o, app.wahl.i(k)) { app.wahl.set(k, $0) } }
private func schalte(_ k: String, _ t: String) -> Schalter { Schalter(t, app.wahl.b(k)) { app.wahl.set(k, $0) } }

struct WiedergabeSeite: View {
  var body: some View {
    Seite(schmal: true) {
      Unterkopf("Wiedergabe")
      Kasten(title: "Qualität") {
        waehle("wifi", "Im WLAN", Wahlen.wege)
        waehle("cell", "Mobilfunk", Wahlen.wege)
        waehle("castq", "Beim Übertragen", Wahlen.wege)
      }
      Kasten(title: "Sprache") {
        waehle("lang", "Ton", Wahlen.ton)
        waehle("sub", "Untertitel", Wahlen.untertitel)
      }
      Kasten(title: "Ablauf") {
        schalte("next", "Nächste Folge automatisch")
        schalte("intro", "Intro automatisch überspringen")
        schalte("pip", "Bild in Bild")
      }
    }
  }
}

struct DownloadsEinstellen: View {
  @Environment(\.farben) private var f
  var body: some View {
    Seite(schmal: true) {
      Unterkopf("Downloads")
      Kasten {
        waehle("dlq", "Qualität", Wahlen.laden)
        schalte("dlw", "Nur im WLAN laden")
      }
      Kasten(title: "Serien") {
        schalte("auto", "Nächste 3 Folgen automatisch laden")
        schalte("del", "Gesehene Folgen löschen")
      }
      Text("Speicher").disp(17, line: 22, f.ink).padding(EdgeInsets(top: 0, leading: 20, bottom: 10, trailing: 20))
      Speicher().padding(EdgeInsets(top: 0, leading: 20, bottom: 26, trailing: 20))
    }
  }
}

/// Schalter für Mitteilungen. Beim Einschalten fragt das System nach der Erlaubnis.
struct MitteilungenListe: View {
  var alle = true

  var body: some View {
    Kasten(pad: EdgeInsets(top: 0, leading: alle ? Mass.rand : 0, bottom: 0, trailing: alle ? Mass.rand : 0)) {
      schalter("pReq", "Anfrage ist verfügbar", "check")
      schalter("pEp", "Neue Folge einer Serie", "play")
      if alle { schalter("pDl", "Download fertig", "install") }
    }
  }

  private func schalter(_ k: String, _ t: String, _ icon: String) -> some View {
    Schalter(t, app.wahl.b(k), icon: icon) { v in
      Task {
        if v, !(await Notify.ask()) { return meldung("Mitteilungen sind in den Einstellungen des Handys gesperrt") }
        app.wahl.set(k, v)
        Notify.plan()
      }
    }
  }
}

struct MitteilungenSeite: View {
  var body: some View {
    Seite(schmal: true) {
      Unterkopf("Mitteilungen")
      MitteilungenListe()
    }
  }
}

struct LizenzenSeite: View {
  @Environment(\.farben) private var f
  var body: some View {
    Seite(schmal: true) {
      Unterkopf("Lizenzen")
      Kasten { Zeile("Jellydroid", value: "GPL-3.0") }
      Kasten {
        Zeile("Inter", onTap: {
          let t = Bundle.main.url(forResource: "OFL", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
          zeigeBlatt { Blattrahmen("Inter") { Text(t).txt(13, line: 18, f.dim).frame(maxWidth: .infinity, alignment: .leading) } }
        })
      }
    }
  }
}
