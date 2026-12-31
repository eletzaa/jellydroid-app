import SwiftUI

struct PlayerSeite: View {
  private enum Feldart: String { case set, eps, dev }

  @State private var ui = true
  @State private var schloss = false
  /// Offenes Feld rechts.
  @State private var feld: Feldart?
  @State private var bleibt: String?
  @State private var zieht: Double?
  @State private var weg: Task<Void, Never>?
  @State private var hudWeg: Task<Void, Never>?
  @State private var sprungWeg: Task<Void, Never>?
  @State private var sprung = 0
  @State private var tipp = Date.distantPast
  @State private var hell = false
  @State private var hud = false
  @State private var wert = 0.0
  @State private var letzte: Double?
  @State private var zu = false
  private let f = Farben.nacht

  var body: some View {
    GeometryReader { g in
      let r = g.safeAreaInsets
      bau(CGSize(width: g.size.width + r.leading + r.trailing, height: g.size.height + r.top + r.bottom), links: min(80, max(56, r.leading)), rechts: min(80, max(56, r.trailing)), rand: r.trailing).ignoresSafeArea()
    }
    .background { Color.black.ignoresSafeArea() }
    .foregroundStyle(.white)
    .design(f)
    .listenebene()
    .onAppear { zeige() }
    .onDisappear { [weg, hudWeg, sprungWeg].forEach { $0?.cancel() } }
    .onChange(of: play.airplay) { _, an in if an, wege.vollbild == .player { wege.zeige(.laeuft) } }
    .onChange(of: play.active) { _, an in if !an { schliesse(stopp: false) } }
    .onChange(of: play.ended) { _, an in if an, play.neighbour(1) == nil { schliesse() } }
    .accessibilityAction(.escape) { if feld != nil { oeffne(nil) } else { schliesse() } }
  }

  // MARK: Ablauf

  private func schliesse(stopp: Bool = true) {
    guard !zu, wege.vollbild == .player else { return }
    zu = true
    if stopp { Task { await play.stop() } }
    wege.zeige(nil)
  }

  private func zeige(_ an: Bool = true) {
    weg?.cancel()
    withAnimation(an ? Zeit.kurz : Zeit.raus) { ui = an }
    guard an else { return }
    #if DEBUG
      if Vorfuehrung.bedienungBleibt { return }
    #endif
    weg = Task {
      await pause(5)
      if !Task.isCancelled, play.playing, feld == nil, zieht == nil { withAnimation(Zeit.raus) { ui = false } }
    }
  }

  private func oeffne(_ n: Feldart?) {
    withAnimation(Zeit.ruhig ? nil : n == nil ? Zeit.raus : Zeit.weich(0.42)) { feld = n }
    if n == nil { zeige() }
  }

  private func getippt(_ x: Double) {
    if feld != nil { return oeffne(nil) }
    let doppelt = -tipp.timeIntervalSinceNow < 0.3
    tipp = Date()
    if !schloss, doppelt, x < 0.38 || x > 0.62 {
      let s = x < 0.5 ? -10 : 10
      play.jump(Double(s))
      Haptik.stoss(.light)
      sprung = sprung.signum() == s.signum() ? sprung + s : s
      ui = false
      sprungWeg?.cancel()
      sprungWeg = Task {
        await pause(0.7)
        if !Task.isCancelled { sprung = 0 }
      }
      return
    }
    zeige(!ui)
  }

  /// Links ziehen regelt die Helligkeit, rechts die Lautstärke.
  private func regler(_ d: DragGesture.Value, _ g: CGSize) {
    if schloss || feld != nil { return }
    if letzte == nil {
      if abs(d.translation.width) > abs(d.translation.height) { return }
      hell = d.startLocation.x < g.width / 2
      wert = hell ? spieler.helligkeit : spieler.lautstaerke
      letzte = d.translation.height
    }
    hudWeg?.cancel()
    hud = true
    wert = min(1, max(0, wert - (d.translation.height - (letzte ?? 0)) / (g.height * 0.8)))
    letzte = d.translation.height
    if hell { spieler.setzeHelligkeit(wert) } else { spieler.setzeLautstaerke(wert) }
  }

  private func reglerEnde() {
    guard letzte != nil else { return }
    letzte = nil
    hudWeg = Task {
      await pause(0.7)
      if !Task.isCancelled { hud = false }
    }
  }

  private func bildInBild() {
    guard spieler.startePip() else { return meldung("Bild in Bild ist auf diesem Gerät aus") }
    zu = true
    wege.zeige(nil)
  }

  // MARK: Aufbau

  private func bau(_ g: CGSize, links: Double, rechts: Double, rand: Double) -> some View {
    let frei = !schloss && feld == nil && !play.pip, an = ui && frei, next = play.neighbour(1)
    return ZStack {
      Videobild().scaleEffect(Double(Play.zooms[play.zoom]) / 100)
      Color.clear.contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 12).onChanged { regler($0, g) }.onEnded { _ in reglerEnde() })
        .onTapGesture { getippt($0.x / max(1, g.width)) }
        .accessibilityLabel(an ? "Bedienung ausblenden" : "Bedienung einblenden").accessibilityAddTraits(.isButton)
      if zieht == nil, let z = play.line, !play.pip {
        Untertitelbild(text: z, size: [16.0, 20, 26][app.wahl.i("subsize")])
          .padding(.leading, links).padding(.trailing, feld != nil ? 390 : rechts).padding(.bottom, an ? 96 : 26).frame(maxHeight: .infinity, alignment: .bottom).allowsHitTesting(false)
      }
      if sprung != 0 { sprungbild(g) }
      bedienung(g, links, rechts, next).opacity(an ? 1 : 0).allowsHitTesting(an).accessibilityHidden(!an)
      if play.loading, !an, play.error == nil, !play.pip { Dreher(size: 40).allowsHitTesting(false) }
      if let e = play.error, feld == nil {
        VStack(spacing: 16) {
          Text(e).disp(18, line: 24, .white).multilineTextAlignment(.center)
          Knopf("Erneut versuchen", icon: "reset", bild: true) { if let m = play.item { abspielen(m, from: play.pos, auf: "phone") } }
        }
        .padding(.top, 40)
      }
      if schloss {
        Knopf("Entsperren", icon: "lock", bild: true) {
          schloss = false
          zeige()
        }
        .opacity(ui ? 1 : 0).allowsHitTesting(ui).padding(.bottom, 40).frame(maxHeight: .infinity, alignment: .bottom)
      }
      if play.inIntro, !play.introDone, frei { Auftritt { Knopf("Intro überspringen", icon: "next", bild: true) { play.skipIntro() } }.padding(.trailing, rechts).padding(.bottom, 92).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing) }
      if let next, play.inOutro || play.ended, bleibt != play.item?.id, frei { naechste(next).id(next.id).padding(.trailing, rechts).padding(.bottom, 26).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing) }
      hudbild.opacity(hud ? 1 : 0).animation(Zeit.druck, value: hud).allowsHitTesting(false).padding(.leading, links).padding(.trailing, rechts).frame(maxWidth: .infinity, alignment: hell ? .leading : .trailing)
      if let feld {
        feldbild(feld).frame(width: 370).padding(.vertical, 12).padding(.trailing, 12 + max(0, rand - 20)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
          .transition(.opacity.combined(with: .offset(x: 44))).id(feld)
      }
    }
    .frame(width: g.width, height: g.height).clipped()
  }

  private func sprungbild(_ g: CGSize) -> some View {
    let l = sprung < 0
    return Text("\(l ? "−" : "+")\(abs(sprung)) s").disp(24, .fett, line: 30, .white)
      .frame(width: g.width * 0.38, height: g.height)
      .background { RadialGradient(colors: [.white.opacity(0.22), .white.opacity(0)], center: l ? .leading : .trailing, startRadius: 0, endRadius: min(g.width * 0.38, g.height) * 1.1) }
      .frame(maxWidth: .infinity, alignment: l ? .leading : .trailing).allowsHitTesting(false)
  }

  private func bedienung(_ g: CGSize, _ links: Double, _ rechts: Double, _ next: Media?) -> some View {
    ZStack {
      LinearGradient(stops: [.init(color: .black.opacity(0.6), location: 0), .init(color: .black.opacity(0.18), location: 0.3), .init(color: .black.opacity(0.18), location: 0.62), .init(color: .black.opacity(0.72), location: 1)], startPoint: .top, endPoint: .bottom).allowsHitTesting(false)
      kopf.padding(.leading, links - 2).padding(.trailing, rechts - 2).padding(.top, 18).frame(maxHeight: .infinity, alignment: .top)
      if play.error == nil { mitte(next) }
      leiste(g.width - links - rechts).padding(.leading, links).padding(.trailing, rechts).padding(.bottom, 22).frame(maxHeight: .infinity, alignment: .bottom)
    }
  }

  private var kopf: some View {
    let m = play.item
    return GlasGruppe(abstand: 6) {
      HStack(spacing: 12) {
        Rund("back", "Zurück", ic: 20, bild: true) { schliesse() }
        VStack(alignment: .leading, spacing: 0) {
          Text(m?.title ?? "").disp(18, line: 23, .white).lineLimit(1)
          if !play.subtitle.isEmpty { Text(play.subtitle).txt(13, line: 18, .white.opacity(0.85)).lineLimit(1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        HStack(spacing: 2) {
          if !app.offline { Rund("cast", "Abspielen auf", bild: true) { oeffne(.dev) } }
          Rund("pip", "Bild in Bild", bild: true) { bildInBild() }
          Rund("lock", "Sperren", bild: true) {
            schloss = true
            zeige()
          }
          if play.episodes.count > 1, m?.isEpisode == true { Rund("list", "Folgen", bild: true) { oeffne(.eps) } }
          Rund("gear", "Einstellungen", bild: true) { oeffne(.set) }
        }
      }
    }
  }

  private func mitte(_ next: Media?) -> some View {
    let folge = play.item?.isEpisode == true
    return GlasGruppe {
      HStack(spacing: 22) {
        if folge { Rund("prev", "Vorige Folge", bild: true, an: play.neighbour(-1) != nil) { drueck { play.go(-1) } } }
        Rund("rw", "10 Sekunden zurück", size: 56, ic: 28, bild: true) { drueck { play.jump(-10) } }
        if play.loading, zieht == nil {
          Dreher(size: 34, farbe: .white).frame(width: 76, height: 76).glas(Circle(), dunkel: true, art: .bild)
        } else {
          Rund(play.playing ? "pause" : "play", play.playing ? "Pause" : "Abspielen", size: 76, ic: 36, bild: true) { drueck { play.toggle() } }
        }
        Rund("ff", "10 Sekunden vor", size: 56, ic: 28, bild: true) { drueck { play.jump(10) } }
        if folge { Rund("next", "Nächste Folge", bild: true, an: next != nil) { drueck { play.go(1) } } }
      }
    }
  }

  /// Jeder Druck hält die Bedienung weitere fünf Sekunden offen.
  private func drueck(_ tu: () -> Void) {
    tu()
    zeige()
  }

  private func leiste(_ w: Double) -> some View {
    let d = play.dur, pos = zieht ?? play.pos, v = d > 0 ? min(1, max(0, pos / d)) : 0, rest = max(0, d - pos)
    let ende = Date(timeIntervalSinceNow: rest / Play.speeds[play.tempo])
    return VStack(spacing: 0) {
      Schieber(value: v, marks: d > 0 ? [play.intro?.end, play.outro?.start].compactMap { $0.map { $0 / d } } : [], buffer: d > 0 ? play.buf / d : 0, onChange: {
        weg?.cancel()
        zieht = d * $0
      }) {
        play.seek(d * $0)
        zieht = nil
        zeige()
      }
      HStack {
        Text(clock(pos))
        Spacer()
        if d > 0 { Text("Endet um \(ende.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(Locale(identifier: "de")))) · −\(clock(rest))") }
      }
      .txt(13, line: 18, .white.opacity(0.9), ziffern: true)
    }
    .overlay(alignment: .bottomLeading) { if zieht != nil { Vorschaubild(pos: pos).offset(x: min(max(0, w - 168), max(0, w * v - 84)), y: -62).allowsHitTesting(false) } }
  }

  private var hudbild: some View {
    VStack(spacing: 10) {
      GeometryReader { g in
        Capsule().fill(.white.opacity(0.25)).overlay(alignment: .bottom) { Capsule().fill(.white).frame(height: g.size.height * wert) }
      }
      .frame(width: 6)
      Ic(hell ? "sun" : "speaker", size: 20).foregroundStyle(.white)
    }
    .padding(.vertical, 14).frame(width: 48, height: 170).glas(24, dunkel: true, art: .bild)
  }

  private func naechste(_ n: Media) -> some View {
    Auftritt {
      VStack(spacing: 8) {
        HStack(spacing: 12) {
          Bildkachel(n.image, r: 20).frame(width: 112)
          VStack(alignment: .leading, spacing: 0) {
            Text("Nächste Folge").txt(13, line: 18, f.dim)
            Text("\(n.episode.map { "\($0). " } ?? "")\(n.name)").disp(16, line: 21, .white).lineLimit(2)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        HStack(spacing: 8) {
          Knopf(play.ended ? "Schließen" : "Abspann", wide: true, h: 40) { if play.ended { schliesse() } else { bleibt = play.item?.id } }
          Knopf("Abspielen", icon: "play", primary: true, wide: true, h: 40) { play.go(1) }
        }
      }
      .padding(EdgeInsets(top: 12, leading: 12, bottom: 8, trailing: 12)).frame(width: 330).glas(32, dunkel: true, art: .bild)
    }
  }

  private func feldbild(_ k: Feldart) -> some View {
    let form = RoundedRectangle(cornerRadius: 42, style: .continuous)
    return VStack(spacing: 0) {
      HStack {
        Text(k == .dev ? "Abspielen auf" : k == .eps ? ((play.item?.season ?? 0) == 0 ? "Extras" : "Staffel \(play.item?.season ?? 0)") : "Einstellungen").disp(20, line: 26, .white).frame(maxWidth: .infinity, alignment: .leading)
        Rund("close", "Schließen", size: 40, ic: 16) { oeffne(nil) }
      }
      .padding(EdgeInsets(top: 10, leading: 24, bottom: 6, trailing: 10))
      switch k {
      case .eps:
        Folgen { e in
          oeffne(nil)
          abspielen(e, from: e.played ? 0 : nil, auf: "phone")
        }
      case .dev:
        ScrollView {
          GeraeteListe { z in
            oeffne(nil)
            if z != "phone" { Task { await wechsle(z) } }
          }
          .padding(EdgeInsets(top: 0, leading: 16, bottom: 20, trailing: 16))
        }
      case .set: ScrollView { einstellungen.padding(EdgeInsets(top: 0, leading: 16, bottom: 20, trailing: 16)) }
      }
    }
    .scrollIndicators(.hidden).clipShape(form).contentShape(form).glas(form, dunkel: true, art: .bild)
  }

  private var einstellungen: some View {
    let ton = play.audios, unter = play.subs, groesse = app.wahl.i("subsize"), zoom = Play.zooms[play.zoom]
    return Kasten(pad: .null) {
      if play.local == nil { Auswahl("Qualität", play.qualities, play.quality) { play.setQuality($0) } }
      if !ton.isEmpty { Auswahl("Tonspur", ton.map(\.label), ton.firstIndex { $0.index == play.audio } ?? 0) { play.setAudio(ton[$0].index) } }
      Auswahl("Untertitel", ["Aus"] + unter.map(\.label), (unter.firstIndex { $0.index == play.sub } ?? -1) + 1) { play.setSub($0 == 0 ? -1 : unter[$0 - 1].index) }
      Stufen("Untertitelgröße", ["Klein", "Mittel", "Groß"][groesse]) { app.wahl.set("subsize", min(2, max(0, groesse + $0))) }
      Stufen("Tempo", "\(Play.speeds[play.tempo].formatted(.number.locale(Locale(identifier: "de"))))×") { play.setTempo($0) }
      Stufen("Zoom", zoom == 100 ? "Original" : "\(zoom) %") { play.setZoom($0) }
      Auswahl("Sleeptimer", Play.sleeps, play.sleep) { play.setSleep($0) }
    }
  }
}

/// Weiße Schrift mit dunkler Kontur.
private struct Untertitelbild: View {
  let text: String, size: Double
  var body: some View {
    let t = Text(text).txt(size, .mittel, line: size * 1.3).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
    ZStack {
      ZStack { ForEach(0..<12, id: \.self) { i in t.foregroundStyle(.black).offset(x: cos(Double(i) * .pi / 6) * size * 0.08, y: sin(Double(i) * .pi / 6) * size * 0.08) } }.compositingGroup().opacity(0.85).accessibilityHidden(true)
      t.foregroundStyle(.white)
    }
    .dynamicTypeSize(.large).frame(maxWidth: .infinity)
  }
}

/// Bild an der gezogenen Stelle, sofern der Server Vorschaubilder hat, sonst nur die Zeit.
private struct Vorschaubild: View {
  let pos: Double
  var body: some View {
    let zeit = Text(clock(pos)).disp(14, line: 18, .white, ziffern: true)
    if let v = play.vorschau(pos) {
      let h = 168 * Double(v.t.height) / Double(max(1, v.t.width))
      Bild(v.url, leer: Farben.nacht.ph, kopf: app.jf.headers).frame(width: 168 * Double(v.t.cols), height: h * Double(v.t.rows)).offset(x: -168 * Double(v.x), y: -h * Double(v.y))
        .frame(width: 168, height: h, alignment: .topLeading).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white, lineWidth: 2) }
        .overlay(alignment: .bottom) { zeit.padding(.horizontal, 8).padding(.vertical, 1).background(Farben.bildglas, in: Capsule()).padding(.bottom, 6) }
    } else {
      zeit.padding(.horizontal, 14).padding(.vertical, 6).background(Farben.feld, in: Capsule()).frame(width: 168)
    }
  }
}

private struct Folgen: View {
  let onPick: (Media) -> Void
  var body: some View {
    let l = play.episodes.filter { $0.season == play.item?.season }
    ScrollViewReader { p in
      ScrollView {
        LazyVStack(spacing: 4) {
          ForEach(l) { e in
            Bildzeile(image: e.image, title: "\(e.episode.map { "\($0). " } ?? "")\(e.name)", sub: e.minuten > 0 ? "\(e.minuten) Min" : "", jetzt: e.id == play.item?.id, onTap: { onPick(e) }, auf: { if e.played { Gesehen().ecke(.topTrailing, 6) } })
          }
        }
        .padding(EdgeInsets(top: 0, leading: 16, bottom: 20, trailing: 16))
      }
      .onAppear { if let id = play.item?.id { p.scrollTo(id, anchor: .center) } }
    }
  }
}
