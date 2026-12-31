import SwiftUI

struct DownloadListe: View {
  var nurFertige = false
  @Environment(\.farben) private var f

  var body: some View {
    let l = downloads.list.filter { !nurFertige || $0.done }
    if !nurFertige { Speicher().padding(EdgeInsets(top: 0, leading: 20, bottom: 14, trailing: 20)) }
    if l.isEmpty { Leer("install", "Noch keine Downloads") { if !nurFertige { Knopf("Zur Mediathek", icon: "lib", primary: true) { wege.mediathekTeil = 0 } } } }
    ForEach(l) { d in zeile(d).padding(EdgeInsets(top: 0, leading: 20, bottom: 4, trailing: 16)) }
  }

  private func zeile(_ d: Download) -> some View {
    let steht = d.state == "pause" || d.state == "fehler"
    return Bildzeile(image: downloads.poster(d) ?? d.media.image, title: d.media.title, sub: [d.media.isEpisode ? d.media.subtitle : Wahlen.laden[d.quality], stand(d)].joined(separator: " · "), onTap: { if d.done { abspielen(d.media, auf: "phone") } else { tu(d) } }) {
      if d.media.played { Gesehen().ecke(.topTrailing, 6) }
      if d.done, d.media.progress > 0 { Balken(d.media.progress, farbe: .white, grund: .white.opacity(0.32)).ecke(.bottom, 8) }
    } unter: {
      if !d.done { Balken(d.progress, farbe: Farben.ok, grund: f.a(0.16)).padding(.top, 7) }
    } right: {
      if d.done {
        Rund("trash", "Löschen", size: 40) { loeschen(d) }
      } else {
        Rund(steht ? "install" : "pause", d.state == "pause" ? "Fortsetzen" : d.state == "fehler" ? "Erneut versuchen" : "Anhalten", size: 40, onTap: { tu(d) }, onLong: { loeschen(d) })
      }
    }
  }

  private func stand(_ d: Download) -> String {
    switch d.state {
    case "fertig": gigabytes(d.size)
    case "fehler": "Fehler, tippen für neuen Versuch"
    case "pause": "Angehalten"
    case "warten": app.wahl.b("dlw") && !app.wifi ? "Wartet auf WLAN" : "Wartet"
    default: "\(gigabytes(d.got)) von \(gigabytes(d.size))"
    }
  }

  private func tu(_ d: Download) { sende { try await downloads.toggle(d) } }

  private func loeschen(_ d: Download) {
    fragBlatt(d.media.title, "Download löschen", icon: "trash", nein: "Behalten") {
      downloads.remove(d)
      meldung("„\(d.media.title)“ gelöscht")
    }
  }
}

/// Belegter Speicher: Jellydroid, anderes, frei.
struct Speicher: View {
  @Environment(\.farben) private var f

  var body: some View {
    let t = max(1, downloads.total), u = downloads.used, frei = downloads.free, rest = min(t, max(0, t - frei - u))
    VStack(alignment: .leading, spacing: 10) {
      GeometryReader { g in
        let w = g.size.width, a = min(w, max(6, w * Double(u) / Double(t))), b = min(max(0, w - 9 - a), max(0, (w - 9) * Double(rest) / Double(t)))
        HStack(spacing: 3) {
          Farben.ok.frame(width: a)
          f.a(0.35).frame(width: b)
        }
      }
      .frame(height: 10).background(f.a(0.12)).clipShape(RoundedRectangle(cornerRadius: 5))
      HStack(spacing: 10) {
        punkt(Farben.ok, "Jellydroid \(gigabytes(u))")
        Spacer(minLength: 0)
        punkt(f.a(0.35), "Anderes \(gigabytes(rest))")
        Spacer(minLength: 0)
        punkt(nil, "Frei \(gigabytes(frei))")
      }
    }
    .padding(.horizontal, 18).padding(.vertical, 16).background(f.a(0.07), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
  }

  private func punkt(_ c: Color?, _ s: String) -> some View {
    HStack(spacing: 6) {
      if let c { Circle().fill(c).frame(width: 8, height: 8) }
      Text(s).txt(12, line: 16, f.dim, ziffern: true).lineLimit(1).minimumScaleFactor(0.8)
    }
  }
}
