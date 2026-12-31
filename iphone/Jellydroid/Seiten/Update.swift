import SwiftUI

/// Hinweis auf eine neue Version oder auf ein laufendes Update.
struct UpdateHinweis: View {
  var body: some View {
    if update.version != nil || update.ziel != nil {
      Knopf(update.ziel.map { "V\($0) wird installiert" } ?? "V\(update.version ?? "") für \(tv.name) ist da", icon: "install", wide: true) { seite(.update) }
        .frame(maxWidth: Mass.schmal).frame(maxWidth: .infinity).padding(EdgeInsets(top: 0, leading: Mass.rand, bottom: 22, trailing: Mass.rand))
    }
  }
}

struct UpdateSeite: View {
  @State private var sucht = false
  @Environment(\.farben) private var f

  var body: some View {
    let v = update.version, neu = update.neu, laeuft = update.ziel != nil
    Seite(schmal: true) {
      Unterkopf("Updates")
      Kasten(title: tv.name) {
        Zeile("Installiert", value: update.installed.map { "V\($0)" } ?? "Unbekannt")
        if let v { Zeile("Verfügbar", value: "V\(v)") }
      }
      if !neu.isEmpty { Kasten(title: "Neu in V\(v ?? "")") { ForEach(neu, id: \.self) { Zeile($0) } } }
      if laeuft { fortschritt } else { auswahl(v) }
      if !laeuft, update.offen > 0 {
        Kasten(title: update.fertig.map { "V\($0) ist installiert" } ?? "Einrichtung") { Zeile("Noch nicht eingerichtet", value: update.offen == 1 ? "1 Funktion" : "\(update.offen) Funktionen", onTap: { seite(.funktionen) }) }.padding(.top, 26)
      }
    }
    .task { _ = await update.suche() }
  }

  private func text(_ t: String) -> some View { Text(t).txt(15, line: 21, f.dim).multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(EdgeInsets(top: 0, leading: 28, bottom: 18, trailing: 28)) }

  @ViewBuilder
  private var fortschritt: some View {
    let p = update.phase
    if p == "loading" { Balken(Double(update.prozent) / 100).padding(EdgeInsets(top: 0, leading: 40, bottom: 14, trailing: 40)) }
    text(p == "loading" ? "Wird geladen · \(update.prozent) %" : p == "confirm" ? "Bestätige die Installation am Fernseher" : p == "checking" ? "Wird vorbereitet" : "Wird installiert")
    if p != "loading", p != "confirm" { Dreher().frame(maxWidth: .infinity) }
  }

  @ViewBuilder
  private func auswahl(_ v: String?) -> some View {
    if let e = update.fehler { text(e) }
    if let v {
      if !update.kann {
        text("Installiere V\(v) einmal über den Installer am PC. Weitere Updates startest du dann hier.")
      } else if !tv.connected {
        text("Der Fernseher ist nicht erreichbar")
      } else {
        Knopf("Jetzt aktualisieren", icon: "install", primary: true) { sende { try await update.starte() } }.frame(maxWidth: .infinity)
      }
    } else {
      Knopf("Nach Updates suchen", icon: "reset", busy: sucht) { Task { await suchen() } }.frame(maxWidth: .infinity)
    }
  }

  private func suchen() async {
    sucht = true
    let ok = await update.suche(sofort: true)
    sucht = false
    if !ok { meldung("GitHub ist nicht erreichbar") } else if update.version == nil { meldung("\(tv.name) ist aktuell") }
  }
}

/// Funktionen des Fernsehers einrichten. Welche Felder es gibt, bestimmt der Fernseher.
struct FunktionenSeite: View {
  @State private var alle: [J] = []
  /// Bleibt fest, solange die Seite offen ist: fertig Eingerichtetes verschwindet nicht unter dem Finger.
  @State private var zeigen: Set<String>?
  @State private var fehler: String?
  /// Eben Geändertes, bis der Fernseher antwortet.
  @State private var werte: [String: Any] = [:]

  private struct Stand: Equatable { let verbunden: Bool, offen: Int? }

  var body: some View {
    let l = alle.filter { zeigen?.contains($0["key"].str ?? "") ?? false }
    Seite(schmal: true) {
      Unterkopf("Funktionen einrichten")
      if !tv.connected {
        Leer("tv", "Der Fernseher ist nicht erreichbar")
      } else if let fehler {
        Leer("tv", fehler) { Knopf("Erneut versuchen", icon: "reset", primary: true) { Task { await lade() } } }
      } else if zeigen == nil {
        Lade(oben: 120)
      } else if l.isEmpty {
        Leer("check", "Alles ist eingerichtet")
      } else {
        ForEach(l, id: \.schluessel) { fn in Kasten(title: fn["name"].str) { ForEach(fn["fields"].list, id: \.nummer) { feld(fn, $0) } } }
      }
    }
    // Neu laden nach dem Verbinden und wenn am Fernseher etwas eingerichtet wurde
    .onChange(of: Stand(verbunden: tv.connected, offen: tv.state["todo"].int), initial: true) { _, n in if n.verbunden { Task { await lade() } } }
  }

  private func lade(_ p: [String: Any]? = nil) async {
    do {
      let r = try await tv.call("setup", p)["features"].list
      alle = r
      werte = [:]
      fehler = nil
      if zeigen == nil { zeigen = Set(r.filter { !$0["done"].bool }.compactMap { $0["key"].str }) }
    } catch {
      if zeigen == nil { return fehler = AppModell.fehler(error) }
      meldung(AppModell.fehler(error))
      if p != nil { await lade() }
    }
  }

  private func setze(_ fn: J, _ x: J, _ wert: Any) {
    let k = fn["key"].str ?? "", i = x["id"].str ?? ""
    werte["\(k).\(i)"] = wert
    Task { await lade(["key": k, "field": i, "value": wert]) }
  }

  private func anmelden() async throws {
    if let u = try await tv.call("setup", ["open": "homeassistant"])["url"].str { oeffne(u) } else { await lade() }
  }

  @ViewBuilder
  private func feld(_ fn: J, _ x: J) -> some View {
    let label = x["label"].str ?? "", wert = werte["\(fn["key"].str ?? "").\(x["id"].str ?? "")"].map { J($0) } ?? x["value"]
    switch x["type"].str {
    case "toggle":
      Schalter(label, wert.bool) { setze(fn, x, $0) }
    case "choice":
      let o = x["options"].list
      Auswahl(label, o.map { $0["label"].str ?? "" }, o.firstIndex { $0["id"].str == wert.str } ?? 0) { setze(fn, x, o[$0]["id"].str ?? "") }
    case "text":
      Textfeld(label: label, alt: wert.str ?? "") { setze(fn, x, $0) }
    case "login":
      Zeile(label, onTap: { sende { try await anmelden() } })
    case "tv":
      Zeile(label, value: "Am Fernseher öffnen", onTap: { sende { _ = try await tv.call("setup", ["open": "tv"]) } })
    default:  // neuere Fernseher kennen vielleicht mehr
      EmptyView()
    }
  }

  private struct Textfeld: View {
    let label: String, alt: String
    let onDone: (String) -> Void
    @State private var text: String
    init(label: String, alt: String, onDone: @escaping (String) -> Void) {
      self.label = label
      self.alt = alt
      self.onDone = onDone
      _text = State(initialValue: alt)
    }
    var body: some View {
      let t = text.trimmingCharacters(in: .whitespaces)
      VStack(spacing: 12) {
        Feld(label: label, text: $text, onDone: { onDone(t) })
        if t != alt, !t.isEmpty { Knopf("Übernehmen", icon: "check", primary: true) { onDone(t) } }
      }
      .padding(EdgeInsets(top: 14, leading: 16, bottom: 16, trailing: 16))
    }
  }
}

private extension J {
  var schluessel: String { self["key"].str ?? "" }
  var nummer: String { self["id"].str ?? "" }
}
