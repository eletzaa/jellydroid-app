import SwiftUI

struct DetailSeite: View {
  private let erst: Media
  @State private var m: Media
  /// Folge, mit der es weitergeht.
  @State private var folge: Media?
  @State private var serie: Media?
  @State private var datei: Source?
  @State private var folgen: [Media] = []
  @State private var aehnlich: [Media] = []
  @State private var staffel: Int?
  @State private var info = false

  /// Was noch lädt, hält seinen Platz mit einem Platzhalter frei.
  @State private var textDa = false
  @State private var folgenDa = false
  @State private var dateiDa = false
  @State private var geladen = false

  private struct Gemerkt {
    let voll: Media?, folgen: [Media], datei: Source?, aehnlich: [Media]
  }
  /// Zuletzt geöffnete Titel, damit sie beim nächsten Mal sofort vollständig sind.
  private static var gemerkt: [String: Gemerkt] = [:]
  private static var reihenfolge: [String] = []

  @Environment(\.farben) private var f
  @Environment(\.dismiss) private var zurueck

  init(_ m: Media) {
    erst = m
    _m = State(initialValue: m)
    if m.isEpisode {
      _folge = State(initialValue: m)
      _staffel = State(initialValue: m.season)
    }
    if let g = Self.gemerkt[m.id] {
      _serie = State(initialValue: g.voll)
      _folgen = State(initialValue: g.folgen)
      _datei = State(initialValue: g.datei)
      _aehnlich = State(initialValue: g.aehnlich)
      _textDa = State(initialValue: true)
      _folgenDa = State(initialValue: true)
      _dateiDa = State(initialValue: true)
    }
  }

  private var serieArt: Bool { m.type == "Series" || m.type == "Episode" }
  private var fehlt: Bool { m.isSeerr && !m.inLibrary }
  /// Der vollständige Titel, bei Folgen die Serie.
  private var voll: Media { serie ?? m }
  private var leute: [Person] { m.people.isEmpty ? voll.people : m.people }
  private var trailer: String? { m.trailer ?? voll.trailer }

  var body: some View {
    let bild = Fenster.breite >= 700 ? 440.0 : 330.0
    Seite(oben: false) {
      Titelbild(url: m.backdrop, ersatz: m.image).frame(height: bild).padding(.bottom, -54)
        .overlay(alignment: .top) {
          GlasGruppe(bild: true) {
            HStack {
              Rund("back", "Zurück", ic: 20, bild: true) { zurueck() }
              Spacer()
              if !fehlt { GeraeteKnopf(bild: true) }
            }
          }
          .padding(.horizontal, 14).padding(.top, Fenster.oben + 4)
        }
      VStack(alignment: .leading, spacing: 0) {
        kopf
        taten.padding(.top, 18)
        text.padding(.top, 20)
      }
      .frame(maxWidth: Mass.schmal, alignment: .leading).padding(EdgeInsets(top: 0, leading: 20, bottom: 26, trailing: 20))
      if serieArt, !fehlt { if !folgen.isEmpty { staffeln } else if !folgenDa { FolgenLaden() } }
      if fehlt, !m.seasons.isEmpty {
        Kasten(title: "Staffeln") { ForEach(m.seasons, id: \.number) { s in Zeile("Staffel \(s.number)", value: s.status >= 5 ? "Vorhanden" : s.status >= 2 ? "Angefragt" : "\(s.episodes) Folgen") } }.frame(maxWidth: Mass.schmal)
      }
      if !leute.isEmpty { besetzung }
      if let datei, m.type != "Series" { dateiinfo(datei).frame(maxWidth: Mass.schmal) }
      if !aehnlich.isEmpty { Reihe("Ähnliche Titel") { ForEach(aehnlich) { Kachel(m: $0, w: 200) } } }
    }
    .task {
      if geladen { return }
      geladen = true
      await lade()
    }
    .onDisappear(perform: merke)
  }

  // MARK: Teile

  @ViewBuilder
  private var kopf: some View {
    let x = serieArt ? folge ?? m : m, marken = marken
    Text(m.title).disp(34, .fett, line: 38, spacing: -0.03, f.ink).accessibilityAddTraits(.isHeader)
    if m.isEpisode { Text(m.subtitle).txt(15, line: 20, f.dim).padding(.top, 2) }
    if !marken.isEmpty || !(dateiDa || fehlt) {
      Umbruch(abstand: 6) {
        ForEach(marken, id: \.text) { Marke(text: $0.text, stern: $0.stern) }
        if !dateiDa, !fehlt {
          Schimmer { Block(w: 54, h: 24, r: 12) }
          Schimmer { Block(w: 58, h: 24, r: 12) }
        }
      }
      .padding(.top, 10)
    }
    Text([serieArt ? "Serie" : "Film", m.year.map(String.init), x.minuten > 0 ? "\(x.minuten) Min" : nil, m.genres.first ?? voll.genres.first].compactMap { $0 }.joined(separator: " · ")).txt(14, line: 19, f.dim, ziffern: true).padding(.top, 8)
    if !fehlt, x.progress > 0 { Restzeit(m: x).padding(.top, 14) }
  }

  private var taten: some View {
    let x = serieArt ? folge ?? m : m, z = ziel, dl = downloads.of(x.id), gemerkt = app.isMarked(voll), gesehen = voll.played
    let alleGeladen = !folgen.isEmpty && folgen.allSatisfy { ($0.season ?? 0) == 0 || downloads.of($0.id) != nil }
    return GlasGruppe {
      VStack(spacing: 0) {
        if fehlt {
          if let s = m.statusLabel, m.seerr != 4, m.requestStatus != 3 {
            Knopf(s, icon: "clock", wide: true) { seite(.anfragen) }
          } else {
            Knopf("Anfragen", icon: "plus", primary: true, wide: true) { anfrageBlatt(m) }
          }
          if let d = services.first(where: { $0.key == m.service }) { Knopf("Bei \(d.name) suchen", icon: "search", wide: true) { dienst(d) }.padding(.top, 10) }
        } else {
          Knopf([x.progress > 0 ? "Weiterschauen" : "Abspielen", z != "phone" ? zielName(z) : serieArt && !m.isEpisode ? x.label : nil].compactMap { $0 }.joined(separator: " · "), icon: "play", primary: true, wide: true, an: !serieArt || folge != nil) { abspielen(x) }
        }
        HStack(alignment: .top, spacing: 0) {
          if !fehlt {
            if m.type == "Series" {
              Tat(icon: "install", text: alleGeladen ? "Geladen" : "Laden", on: alleGeladen) { if alleGeladen { zuDownloads() } else { serienLadeBlatt(m, folgen, folge) } }
            } else {
              Tat(icon: "install", text: dl.map { $0.done ? "Geladen" : $0.state == "fehler" ? "Fehler" : "\(Int(($0.progress * 100).rounded())) %" } ?? "Laden", on: dl != nil) { if dl == nil { ladeBlatt(x) } else { zuDownloads() } }
            }
          }
          Tat(icon: gemerkt ? "markon" : "mark", text: "Merken", on: gemerkt) { sende { try await app.mark(voll, !gemerkt) } }
          if !fehlt { Tat(icon: "check", text: "Gesehen", on: gesehen) { sende { try await setzeGesehen(!gesehen) } } }
          if let t = trailer {
            Tat(icon: "youtube", text: "Trailer", on: false) { oeffne(t) { if !$0 { meldung("Der Trailer lässt sich nicht öffnen") } } }
          } else if !textDa, !fehlt {
            Schimmer {
              VStack(spacing: 9) {
                Block(w: 48, h: 48, r: 24)
                Block(w: 40, h: 10, r: 5)
              }
              .padding(.bottom, 2)
            }
            .frame(maxWidth: .infinity)
          }
          if m.isEpisode, let s = m.seriesId { Tat(icon: "tv", text: "Serie", on: false) { zeigeDetail(serie ?? leereSerie(s)) } }
        }
        .padding(.top, 18)
      }
    }
  }

  @ViewBuilder
  private var text: some View {
    if let t = m.overview ?? voll.overview {
      Text(t).txt(16, line: 24, f.a(0.88)).frame(maxWidth: .infinity, alignment: .leading)
    } else if !textDa {
      Schimmer {
        VStack(alignment: .leading, spacing: 10) {
          Block(h: 14)
          Block(h: 14).padding(.trailing, 20)
          Block(h: 14).padding(.trailing, 100)
        }
        .padding(.vertical, 5)
      }
    }
  }

  private var besetzung: some View {
    Reihe("Besetzung") {
      ForEach(leute, id: \.self) { p in
        Druck(label: p.name, onTap: { seite(.suche(p.name)) }) {
          VStack(spacing: 8) {
            Avatar(p.name, 64, image: p.image, zwei: true)
            Text(p.name).txt(13, line: 17, f.dim).lineLimit(2).multilineTextAlignment(.center)
          }
          .frame(width: 84)
        }
      }
    }
  }

  /// Jede Folge ist ein eigenes Kind der Seite, so entstehen nur die sichtbaren.
  @ViewBuilder
  private var staffeln: some View {
    let nr = staffelnVon(folgen), s = staffel.flatMap { nr.contains($0) ? $0 : nil } ?? nr[0], l = folgen.filter { ($0.season ?? 0) == s }
    Liste(options: nr.map(staffelName), current: nr.firstIndex(of: s) ?? 0, links: true, onPick: { staffel = nr[$0] }) { offen, um in
      Klappknopf(text: staffelName(s), offen: offen, pfeil: nr.count > 1, onTap: { if nr.count > 1 { um() } })
    }
    .padding(EdgeInsets(top: 0, leading: 20, bottom: 10, trailing: 16))
    ForEach(Array(l.enumerated()), id: \.element.id) { i, e in
      let da = downloads.of(e.id)
      Bildzeile(
        image: e.image, title: "\(e.episode ?? i + 1). \(e.name)", sub: [e.minuten > 0 ? "\(e.minuten) Min" : nil, e.progress > 0 ? "noch \(e.restMin) Min" : nil].compactMap { $0 }.joined(separator: " · "), ersatz: m.image, jetzt: e.id == folge?.id,
        onTap: { abspielen(e) }
      ) {
        if e.progress > 0 { Balken(e.progress, farbe: .white, grund: .white.opacity(0.32)).ecke(.bottom, 8) }
        if e.played { Gesehen().ecke(.topTrailing, 6) }
      } right: {
        Rund(da?.done == true ? "check" : "install", da == nil ? "Folge \(e.episode ?? i + 1) laden" : "Geladen", size: 40, on: da != nil) { if da == nil { ladeBlatt(e) } else { zuDownloads() } }
      }
      .padding(EdgeInsets(top: 0, leading: 20, bottom: i == l.count - 1 ? 26 : 0, trailing: 16))
    }
  }

  private func dateiinfo(_ s: Source) -> some View {
    var z = [("Video", [s.video, s.width > 0 ? "\(s.width) × \(s.height)" : nil, s.range].compactMap { $0 }.joined(separator: " · "))]
    for (i, t) in s.audio.enumerated() { z.append((i == 0 ? "Ton" : "", t.label)) }
    var schon = Set<String>()
    if !s.subs.isEmpty { z.append(("Untertitel", s.subs.map(\.label).filter { schon.insert($0).inserted }.joined(separator: ", "))) }
    if s.size > 0 { z.append(("Größe", gigabytes(s.size))) }
    if s.bitrate > 0 { z.append(("Bitrate", String(format: s.bitrate < 10_000_000 ? "%.1f" : "%.0f", Double(s.bitrate) / 1e6).replacingOccurrences(of: ".", with: ",") + " Mbit/s")) }
    if !s.container.isEmpty { z.append(("Container", s.container)) }
    return Kasten {
      VStack(spacing: 0) {
        Zeile("Dateiinfo", onTap: { withAnimation(Zeit.weich(0.42)) { info.toggle() } }) { Ic("chevR", size: 14).foregroundStyle(f.a(0.5)).rotationEffect(.degrees(info ? 90 : 0)) }
        if info {
          VStack(spacing: 0) {
            ForEach(Array(z.enumerated()), id: \.offset) { _, p in
              HStack(alignment: .top, spacing: 16) {
                Text(p.0).txt(14, line: 19, f.dim)
                Text(p.1).txt(14, .mittel, line: 19, f.ink, ziffern: true).multilineTextAlignment(.trailing).frame(maxWidth: .infinity, alignment: .trailing)
              }
              .padding(.horizontal, 18).padding(.vertical, 8)
            }
          }
          .padding(.bottom, 10).transition(.opacity)
        }
      }
      .clipped()
    }
  }

  private var marken: [(text: String, stern: Bool)] {
    var l: [(text: String, stern: Bool)] = []
    if let r = m.rating, r > 0 { l.append((String(format: "%.1f", r).replacingOccurrences(of: ".", with: ","), true)) }
    if let x = m.fsk { l.append((x, false)) }
    guard let d = datei else { return l }
    if !d.resolution.isEmpty { l.append((d.resolution, false)) }
    if let r = d.range { l.append((r, false)) }
    let i = Downloads.prefAudio(d.audio, d.defaultAudio)
    if let t = d.audio.first(where: { $0.index == i }) ?? d.audio.first {
      if t.label.contains("Atmos") { l.append(("Atmos", false)) } else if t.channels >= 8 { l.append(("7.1", false)) } else if t.channels >= 6 { l.append(("5.1", false)) } else if t.channels == 2 { l.append(("Stereo", false)) }
    }
    return l
  }

  // MARK: Daten

  private func leereSerie(_ id: String) -> Media {
    let s = Media(id: id, type: "Series", name: m.title)
    s.image = m.image
    s.backdrop = m.backdrop
    return s
  }

  private func dienst(_ s: StreamService) {
    let q = enc(m.name)
    oeffne(s.key == "netflix" ? "https://www.netflix.com/search?q=\(q)" : s.key == "prime" ? "https://www.primevideo.com/search?phrase=\(q)" : "https://www.disneyplus.com/de-de/browse/search?q=\(q)")
  }

  private func setzeGesehen(_ an: Bool) async throws {
    let t = voll
    t.played = an
    do { try await app.jf.setPlayed(t.id, an) } catch {
      t.played = !an
      throw error
    }
    folgen.forEach { $0.played = an }
    app.watched()
  }

  private func merke() {
    guard !m.isSeerr, textDa, folgenDa, dateiDa else { return }
    if Self.gemerkt.updateValue(Gemerkt(voll: serie ?? m, folgen: folgen, datei: datei, aehnlich: aehnlich), forKey: erst.id) == nil { Self.reihenfolge.append(erst.id) }
    if Self.reihenfolge.count > 30 { Self.gemerkt[Self.reihenfolge.removeFirst()] = nil }
  }

  private func lade() async {
    // Vor dem Ende des Seitenwechsels eingesetzte Daten lassen ihn ruckeln
    let da = Task { await pause(textDa ? 0 : 0.4) }
    defer {
      Task {
        await da.value
        folgenDa = true
        dateiDa = true
        textDa = true
      }
    }
    do {
      if m.isSeerr {
        let s = m
        Task {
          let l = (try? await app.seerr.similar(s)) ?? []
          await da.value
          aehnlich = app.visible(l)
        }
        if let d = try await app.seerr.detail(m) {
          if d.requestStatus == nil { d.requestStatus = m.requestStatus }
          await da.value
          m = d
        }
        textDa = true
        guard !fehlt, let id = m.jellyfinId else { return }
        m = try await app.jf.item(id)
      } else {
        let id = m.isEpisode ? m.seriesId ?? m.id : m.id, istFolge = m.isEpisode
        Task {
          let l = (try? await app.jf.similar(id)) ?? []
          await da.value
          if !l.isEmpty { aehnlich = l }
        }
        Task {
          let x = try? await app.jf.item(id)
          await da.value
          if let x { if istFolge { serie = x } else { m = x; serie = nil } }
          textDa = true
        }
      }
      var x: Media? = m
      if serieArt {
        let start = m
        async let weiter = start.isEpisode ? start : app.jf.playable(start)
        let l = try await app.jf.episodes(m.isEpisode ? m.seriesId ?? "" : m.id)
        await da.value
        folgen = l
        folgenDa = true
        let n = try await weiter
        folge = l.first { $0.id == n.id } ?? n
        if staffel == nil { staffel = folge?.season }
        x = folge
      }
      if let x {
        let s = try await downloads.info(x)
        await da.value
        datei = s
      }
    } catch { print("Detail: \(error)") }
  }
}

/// Runder Knopf mit Text darunter.
private struct Tat: View {
  let icon: String, text: String, on: Bool
  let onTap: () -> Void
  @Environment(\.farben) private var f
  var body: some View {
    VStack(spacing: 6) {
      Rund(icon, text, size: 48, ic: 21, on: on, onTap: onTap)
      Text(text).txt(12, line: 15, f.dim, ziffern: true).lineLimit(1).fixedSize().accessibilityHidden(true).onTapGesture(perform: onTap)
    }
    .frame(maxWidth: .infinity)
  }
}

/// Staffelknopf und drei Folgen, solange die Folgen laden.
private struct FolgenLaden: View {
  var body: some View {
    Schimmer {
      VStack(alignment: .leading, spacing: 0) {
        Block(w: 128, h: 48, r: 24).padding(.bottom, 10)
        ForEach([150.0, 120, 170], id: \.self) { b in
          HStack(spacing: 14) {
            Block(w: 112, h: 63, r: 12)
            VStack(alignment: .leading, spacing: 9) {
              Block(w: b, h: 14)
              Block(w: 60, h: 11, r: 5)
            }
            Spacer(minLength: 0)
            Block(w: 40, h: 40, r: 20).padding(.trailing, 4)
          }
          .frame(height: 76)
        }
      }
    }
    .padding(EdgeInsets(top: 0, leading: 20, bottom: 26, trailing: 16))
  }
}

/// Setzt Teile nebeneinander und bricht in die nächste Zeile um.
nonisolated struct Umbruch: Layout {
  var abstand = 6.0
  private func orte(_ breite: Double, _ s: Subviews) -> (orte: [CGPoint], groesse: CGSize) {
    var x = 0.0, y = 0.0, h = 0.0, w = 0.0, l: [CGPoint] = []
    for v in s {
      let g = v.sizeThatFits(.unspecified)
      if x > 0, x + g.width > breite {
        x = 0
        y += h + abstand
        h = 0
      }
      l.append(CGPoint(x: x, y: y))
      x += g.width + abstand
      h = max(h, g.height)
      w = max(w, x - abstand)
    }
    return (l, CGSize(width: w, height: y + h))
  }
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { orte(proposal.width ?? .infinity, subviews).groesse }
  func placeSubviews(in r: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    for (v, o) in zip(subviews, orte(r.width, subviews).orte) { v.place(at: CGPoint(x: r.minX + o.x, y: r.minY + o.y), proposal: .unspecified) }
  }
}
