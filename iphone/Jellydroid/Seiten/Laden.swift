import SwiftUI

func ladeBlatt(_ m: Media) { zeigeBlatt { Ladeblatt(m: m) } }
func serienLadeBlatt(_ s: Media, _ folgen: [Media], _ naechste: Media?) { zeigeBlatt { Serienladen(serie: s, folgen: folgen, naechste: naechste) } }
func anfrageBlatt(_ m: Media) {
  guard app.seerr.loggedIn else { return meldung("Seerr ist nicht verbunden") }
  zeigeBlatt { Anfrageblatt(m: m) }
}

/// Fehlertext in der Mitte eines Blatts.
struct Blattfehler: View {
  let text: String
  @Environment(\.farben) private var f
  var body: some View { Text(text).txt(15, line: 20, f.dim).multilineTextAlignment(.center).frame(maxWidth: .infinity) }
}

/// Blatt "Laden" mit Qualität und Größe.
private struct Ladeblatt: View {
  let m: Media
  @State private var titel: Media?
  @State private var datei: Source?
  @State private var fehler: String?
  @State private var q = app.wahl.i("dlq")

  var body: some View {
    Blattrahmen("Laden") {
      WahlKasten(unten: 0) {
        ForEach(Array(Wahlen.laden.enumerated()), id: \.offset) { i, l in
          Wahl(l, sel: q == i, value: datei.map { gigabytes(Downloads.estimate($0, titel?.runtime ?? 0, i)) } ?? (fehler == nil ? "…" : nil)) { q = i }
        }
      }
    } fuss: {
      Knopf(fehler ?? (titel?.isEpisode == true ? "\(titel?.label ?? "Folge") laden" : m.isSeries ? "Folge laden" : "Film laden"), icon: "install", primary: true, wide: true, an: datei != nil) {
        guard let t = titel else { return }
        wege.blatt = nil
        meldung(app.wahl.b("dlw") && !app.wifi ? "Lädt, sobald WLAN da ist" : "Wird geladen")
        sende { try await downloads.add(t, q) }
      }
    }
    .task {
      do {
        let x = try await app.jf.playable(m)
        titel = x
        datei = try await downloads.info(x)
      } catch { fehler = AppModell.fehler(error) }
    }
  }
}

func staffelName(_ n: Int) -> String { n == 0 ? "Extras" : "Staffel \(n)" }

/// Staffeln der Reihe nach, Extras am Ende.
func staffelnVon(_ l: [Media]) -> [Int] { Set(l.map { $0.season ?? 0 }).sorted { ($0 == 0 ? 999 : $0) < ($1 == 0 ? 999 : $1) } }

/// Die nächsten drei Folgen ab [ab], ohne Extras, geladene und gesehene.
func naechsteFolgen(_ l: [Media], _ ab: Media?, _ geladen: (Media) -> Bool) -> [Media] {
  let i = ab.flatMap { a in l.firstIndex { $0.id == a.id } } ?? 0
  return Array(l.dropFirst(i).filter { ($0.season ?? 0) > 0 && !geladen($0) && (!$0.played || $0.id == ab?.id) }.prefix(3))
}

/// Blatt "Laden" einer Serie: ganze Serie, nächste drei Folgen oder eigene Auswahl über alle Staffeln.
private struct Serienladen: View {
  let serie: Media
  @State var folgen: [Media]
  @State var naechste: Media?
  @State private var dateien: [String: Source] = [:]
  @State private var art = 1
  @State private var auswahl = false
  @State private var q = app.wahl.i("dlq")
  @State private var fehler: String?
  @State private var staffel: Int?
  @State private var sel = Set<String>()
  @Environment(\.farben) private var f

  private func da(_ e: Media) -> Bool { downloads.of(e.id) != nil }
  private var ganze: [Media] { folgen.filter { ($0.season ?? 0) > 0 && !da($0) } }
  private var drei: [Media] { naechsteFolgen(folgen, naechste, da) }
  private var gewaehlt: [Media] { folgen.filter { sel.contains($0.id) && !da($0) } }
  private var menge: [Media] { auswahl || art == 2 ? gewaehlt : art == 0 ? ganze : drei }
  private func zahl(_ n: Int) -> String { n == 1 ? "1 Folge" : "\(n) Folgen" }
  private func bytes(_ l: [Media], _ q: Int) -> Int { l.reduce(0) { s, e in s + (dateien[e.id].map { Downloads.estimate($0, e.runtime, q) } ?? 0) } }
  private func groesse(_ l: [Media], _ q: Int) -> String { dateien.isEmpty ? (fehler == nil ? "…" : "") : gigabytes(bytes(l, q)) }

  var body: some View {
    let l = menge, nr = staffelnVon(folgen)
    Blattrahmen(auswahl ? "Folgen auswählen" : "Laden", zurueck: auswahl ? { zeigeAuswahl(false) } : nil, stelle: auswahl ? staffel ?? 0 : -1) {
      if folgen.isEmpty {
        if let fehler { Blattfehler(text: fehler) } else { Dreher().padding(30) }
      } else if auswahl {
        waehlen
      } else {
        arten
      }
    } fuss: {
      Knopf(
        l.isEmpty ? (auswahl ? "Folgen auswählen" : "Laden") : ["\(zahl(l.count)) laden", auswahl && !dateien.isEmpty ? groesse(l, q) : nil].compactMap { $0 }.joined(separator: " · "), icon: "install", primary: true, wide: true, an: !l.isEmpty
      ) {
        guard downloads.passt(bytes(l, q)) else { return meldung("Zu wenig Speicher auf dem Gerät") }
        wege.blatt = nil
        meldung(app.wahl.b("dlw") && !app.wifi ? "Lädt, sobald WLAN da ist" : l.count == 1 ? "1 Folge wird geladen" : "\(l.count) Folgen werden geladen")
        downloads.addAll(l, q, dateien)
      }
    } fest: {
      if auswahl {
        Chips(names: nr.map(chip), current: nr.firstIndex(of: staffel ?? 0) ?? 0, pad: EdgeInsets(top: 0, leading: 16, bottom: 4, trailing: 16)) { staffel = nr[$0] }
      }
    }
    .task { await lade() }
  }

  private func chip(_ n: Int) -> String {
    let k = gewaehlt.count { ($0.season ?? 0) == n }
    return k > 0 ? "\(staffelName(n)) · \(k)" : staffelName(n)
  }

  private func zeigeAuswahl(_ an: Bool) {
    auswahl = an
    if !an { art = !sel.isEmpty ? 2 : art == 2 ? 1 : art }
  }

  private func lade() async {
    do {
      if folgen.isEmpty { folgen = try await app.jf.episodes(serie.id) }
      if naechste == nil { naechste = folgen.first { ($0.season ?? 0) > 0 && !$0.played } }
      staffel = naechste?.season ?? staffelnVon(folgen).first
      if drei.isEmpty, art == 1 { art = 0 }
      dateien = try await app.jf.sources(serie.id)
    } catch { fehler = AppModell.fehler(error) }
  }

  private var arten: some View {
    let alle = ganze, n3 = drei, l = menge
    return VStack(spacing: 0) {
      WahlKasten {
        Wahl("Ganze Serie", sel: art == 0, value: alle.isEmpty ? "Geladen" : zahl(alle.count), onTap: alle.isEmpty ? nil : { art = 0 })
        Wahl(n3.count == 1 ? "Nächste Folge" : "Nächste \(n3.isEmpty ? 3 : n3.count) Folgen", sel: art == 1, value: n3.isEmpty ? nil : n3.count == 1 ? n3[0].label : "ab \(n3[0].label ?? "")", onTap: n3.isEmpty ? nil : { art = 1 })
        Wahl("Folgen auswählen", sel: art == 2, value: sel.isEmpty ? nil : "\(gewaehlt.count) gewählt", weiter: true) { zeigeAuswahl(true) }
      }
      WahlKasten(unten: 0) { ForEach(Array(Wahlen.laden.enumerated()), id: \.offset) { i, t in Wahl(t, sel: q == i, value: groesse(l, i)) { q = i } } }
    }
  }

  private var waehlen: some View {
    let l = folgen.filter { ($0.season ?? 0) == staffel }, frei = l.filter { !da($0) }, voll = !frei.isEmpty && frei.allSatisfy { sel.contains($0.id) }
    return VStack(spacing: 0) {
      Druck(scale: 0.985, an: !frei.isEmpty, gewaehlt: voll, onTap: { for e in frei { if voll { sel.remove(e.id) } else { sel.insert(e.id) } } }) {
        HStack {
          Text("Ganze Staffel").txt(16, line: 21, f.a(frei.isEmpty ? 0.45 : 1))
          Spacer()
          Haken(on: voll || frei.isEmpty)
        }
        .padding(.horizontal, 8).padding(.vertical, 10)
      }
      LazyVStack(spacing: 0) {
        ForEach(l) { e in
          let weg = da(e)
          let sub = weg
            ? (downloads.has(e.id) ? "Geladen" : "Wird geladen")
            : [e.minuten > 0 ? "\(e.minuten) Min" : nil, dateien[e.id] != nil ? groesse([e], q) : nil, e.played ? "Gesehen" : nil].compactMap { $0 }.joined(separator: " · ")
          Bildzeile(image: e.image, title: "\(e.episode ?? 0). \(e.name)", sub: sub, ersatz: serie.image, wahl: weg ? nil : sel.contains(e.id), an: !weg, onTap: { if sel.remove(e.id) == nil { sel.insert(e.id) } }).opacity(weg ? 0.45 : 1).padding(.horizontal, 8)
        }
      }
    }
  }
}

/// Blatt zum Anfragen: Staffeln bei Serien, Qualität bei Filmen.
private struct Anfrageblatt: View {
  let m: Media
  @State private var staffeln: [SeerrSeason]?
  @State private var sel = Set<Int>()
  @State private var uhd = 0
  @State private var sendet = false
  @State private var fehler: String?
  private var serie: Bool { m.type == "Series" }

  var body: some View {
    Blattrahmen(m.name) {
      if !serie {
        Kasten(pad: .null) { Auswahl("Qualität", ["1080p", "4K"], uhd) { uhd = $0 } }
      } else if let fehler {
        Blattfehler(text: fehler)
      } else if let staffeln {
        WahlKasten(unten: 0) {
          ForEach(staffeln, id: \.number) { x in
            Wahl(
              "Staffel \(x.number)", sel: sel.contains(x.number), value: x.status >= 5 ? "Vorhanden" : x.status == 4 ? "Teilweise" : x.status >= 2 ? "Angefragt" : "\(x.episodes) Folgen",
              onTap: x.status > 1 ? nil : { if sel.remove(x.number) == nil { sel.insert(x.number) } })
          }
        }
      } else {
        Dreher().padding(30)
      }
    } fuss: {
      Knopf(!serie ? "Anfragen" : sel.isEmpty ? "Staffel wählen" : sel.count == 1 ? "1 Staffel anfragen" : "\(sel.count) Staffeln anfragen", icon: "plus", primary: true, wide: true, busy: sendet, an: !serie || !sel.isEmpty) {
        Task { await anfragen() }
      }
    }
    .task {
      guard serie, staffeln == nil else { return }
      do {
        let l = m.seasons.isEmpty ? try await app.seerr.detail(m)?.seasons ?? [] : m.seasons
        if let n = l.first(where: { $0.status <= 1 })?.number { sel = [n] }
        staffeln = l
      } catch { fehler = AppModell.fehler(error) }
    }
  }

  private func anfragen() async {
    sendet = true
    defer { sendet = false }
    do {
      try await app.seerr.request(m, seasons: serie ? sel.sorted() : nil, uhd: uhd == 1)
      m.seerr = m.seerr == 4 ? 4 : 2
      m.requestStatus = 1
      Task { await app.loadRequests() }
      wege.blatt = nil
      meldung("„\(m.name)“ angefragt")
    } catch { meldung(AppModell.fehler(error)) }
  }
}
