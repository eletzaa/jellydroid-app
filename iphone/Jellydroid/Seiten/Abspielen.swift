import SwiftUI

/// Wo gerade abgespielt würde: phone, tv oder ein Chromecast in Reichweite.
var ziel: String {
  let t = app.target
  if t == "tv" { return tv.connected ? "tv" : "phone" }
  if t == "phone" { return t }
  return chromecast(t) != nil ? t : "phone"
}

func chromecast(_ name: String) -> Found? { play.chromecast?.name == name ? play.chromecast : cast.devices.first { $0.name == name } }
let diesesGeraet = "Dieses iPhone"
func zielName(_ z: String) -> String { z == "phone" ? diesesGeraet : z == "tv" ? tv.name : chromecast(z).map(Cast.nameOf) ?? z }

/// Startet einen Titel auf dem gewählten Gerät.
func abspielen(_ m: Media, from: Double? = nil, auf: String? = nil) {
  let z = auf ?? ziel
  Haptik.stoss(.light)
  Task {
    do { try await starte(m, from: from, auf: z) } catch {
      meldung(AppModell.fehler(error))
      if wege.vollbild == .laeuft, !play.active, tv.player == nil { wege.zeige(nil) }
    }
  }
}

private func starte(_ m: Media, from: Double?, auf z: String) async throws {
  if z == "tv" {
    if play.active { await play.stop() }
    try await tv.play(m.isSeerr ? m.jellyfinId ?? m.id : m.id, pos: from)
    wege.zeige(.laeuft)
  } else if z != "phone" {
    wege.zeige(.laeuft)
    try await play.start(m, from: from, on: chromecast(z))
  } else {
    wege.zeige(play.airplay ? .laeuft : .player)
    try await play.start(m, from: from)
  }
}

/// Wechselt das Gerät. Läuft gerade etwas, geht es dort an derselben Stelle weiter.
func wechsle(_ z: String) async {
  let von = tv.player != nil && !play.active ? "tv" : play.chromecast?.name ?? "phone", lief = play.active || (von == "tv" && app.target == "tv")
  app.target = z
  if !lief || z == von { return }
  do {
    if von == "tv" {
      let (id, pos) = try await tv.take()
      try await starte(try await app.jf.item(id), from: pos, auf: z)
    } else {
      guard let alt = await play.stop() else { return }
      if z == "tv" {
        try await tv.play(alt.titel.id, pos: alt.pos, audio: alt.audio < 0 ? nil : alt.audio, sub: alt.sub)
        wege.zeige(.laeuft)
      } else {
        wege.zeige(z == "phone" ? .player : .laeuft)
        try await play.start(alt.titel, from: alt.pos, on: z == "phone" ? nil : chromecast(z), audio: alt.audio, sub: alt.sub)
      }
    }
  } catch { meldung(AppModell.fehler(error)) }
}

/// AirPlay hängt an gleiche Namen im Netz eine Zahl an: "Wohnzimmer (2)".
func gleicherFernseher(_ a: String, _ b: String) -> Bool {
  func n(_ s: String) -> String { s.replacingOccurrences(of: #"\s*\(\d+\)\s*$"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces).lowercased() }
  return !n(a).isEmpty && n(a) == n(b)
}

private var uebergabe = false

/// In der AirPlay-Auswahl von iOS steht auch der Jellydroid-Fernseher. Je nach Version nimmt er darüber nur
/// die Bildschirmspiegelung an, deshalb spielt er den Titel selbst ab.
func airplayGewaehlt(_ name: String) async {
  if uebergabe || play.chromecast != nil { return }
  uebergabe = true
  defer { uebergabe = false }
  if !tv.paired {
    tv.finder.start()
    await pause(2)
    if !tv.paired, !play.airplay, tv.finder.found.contains(where: { gleicherFernseher($0.name, name) }) { meldung("\(name) zuerst unter „Fernseher“ verbinden") }
    return
  }
  guard gleicherFernseher(tv.name, name) else { return }
  for _ in 0..<20 where tv.link == .searching { await pause(0.25) }
  if !tv.connected {
    if !play.airplay { meldung("\(tv.name) ist gerade nicht erreichbar") }
    return
  }
  spieler.hierbleiben()
  await wechsle("tv")
}

/// Holt die Wiedergabe vom Fernseher oder Chromecast auf dieses Gerät.
func hierWeiter() {
  if play.airplay { return spieler.waehleAusgang() }
  if !play.active { app.target = "tv" }
  Task { await wechsle("phone") }
}

/// Knopf "Abspielen auf" in den Kopfzeilen, grün bei einem anderen Gerät.
struct GeraeteKnopf: View {
  var bild = false
  var body: some View {
    if !app.offline {
      let z = ziel
      Rund(z == "tv" ? "tv" : "cast", "Abspielen auf", on: z != "phone", bild: bild) {
        zeigeBlatt {
          Blattrahmen("Abspielen auf") {
            GeraeteListe { z in
              wege.blatt = nil
              Task { await wechsle(z) }
            }
          }
        }
      }
    }
  }
}

/// Geräteliste, im Blatt und im Player gleich. AirPlay öffnet die Auswahl von iOS.
struct GeraeteListe: View {
  let onPick: (String) -> Void

  var body: some View {
    let z = play.chromecast?.name ?? (tv.player != nil && !play.active ? "tv" : ziel)
    VStack(spacing: 0) {
      WahlKasten {
        Wahl(diesesGeraet, sel: z == "phone" && !play.airplay, icon: "phone") { onPick("phone") }
        if tv.paired {
          Wahl(tv.name, sel: z == "tv", icon: "tv", value: tv.connected ? (tv.on ? "Jellydroid" : "Schaltet ein") : tv.link == .searching ? "Sucht" : "Nur im Heimnetz", onTap: tv.connected ? { onPick("tv") } : nil)
        }
      }
      if !cast.devices.isEmpty {
        WahlKasten { ForEach(cast.devices, id: \.self) { d in Wahl(Cast.nameOf(d), sel: z == d.name, icon: "cast", value: "Chromecast") { onPick(d.name) } } }
      }
      if play.airplay {
        WahlKasten(unten: 0) { Wahl(play.airplayName, sel: true, icon: "airplay", value: "AirPlay") { spieler.waehleAusgang() } }
      } else {
        Kasten(pad: .null) { Zeile("AirPlay", icon: "airplay", onTap: { spieler.waehleAusgang() }) }
      }
      if !tv.paired {
        Knopf("Fernseher verbinden", icon: "plus") {
          wege.blatt = nil
          wege.zeige(.koppeln)
        }
        .padding(.top, 18)
      }
    }
    .onAppear { cast.finder.start() }
  }
}
