import SwiftUI

/// Gemeinsame Sicht auf den Jellydroid-Fernseher, Chromecast und AirPlay.
struct Fern {
  let tv: Bool
  private var p: TvPlayer? { Jellydroid.tv.player }
  private var ferner: Tv { Jellydroid.tv }

  static func jetzt() -> Fern? { play.active && play.far ? Fern(tv: false) : Jellydroid.tv.player != nil ? Fern(tv: true) : nil }

  var geraet: String { tv ? ferner.name : play.airplay ? play.airplayName : play.chromecast.map(Cast.nameOf) ?? "" }
  var art: String { tv ? "" : play.airplay ? "AirPlay" : "Chromecast" }
  var title: String { tv ? p?.title ?? "" : play.item?.title ?? "" }
  var line: String { tv ? p?.line ?? "" : play.subtitle }
  var image: String? {
    guard tv else { return play.item?.backdrop ?? play.item?.image }
    guard let p, !p.itemId.isEmpty, app.jf.loggedIn else { return nil }
    return app.jf.image(p.episode ? p.seriesId ?? p.itemId : p.itemId, "Backdrop", 1280)
  }
  var pos: Double { tv ? p?.position ?? 0 : play.chromecast != nil ? cast.position : play.pos }
  var dur: Double { tv ? p?.duration ?? 0 : play.dur }
  var playing: Bool { tv ? p?.playing ?? false : play.playing }
  var loading: Bool { tv ? p?.loading ?? false : play.loading }
  var prev: Bool { tv ? p?.prev ?? false : play.neighbour(-1) != nil }
  var next: Bool { tv ? p?.next ?? false : play.neighbour(1) != nil }
  var folge: Bool { tv ? p?.episode ?? false : play.item?.isEpisode ?? false }
  var fehler: String? { tv ? p?.error : nil }

  private func befehl(_ was: String, _ v: Int? = nil) { sende { try await ferner.cmd(was, v) } }
  func toggle() { if tv { befehl("toggle") } else { play.toggle() } }
  func seek(_ s: Double) { if tv { befehl("seek", Int(s * 1000)) } else { play.seek(s) } }
  func jump(_ s: Int) { if tv { befehl("jump", s * 1000) } else { play.jump(Double(s)) } }
  func go(_ d: Int) { if tv { befehl(d > 0 ? "next" : "prev") } else { play.go(d) } }

  var audios: [(Int, String)] { tv ? p?.audios ?? [] : play.audios.map { ($0.index, $0.label) } }
  var subs: [(Int, String)] { tv ? p?.subs ?? [] : play.subs.map { ($0.index, $0.label) } }
  var qualities: [String] { tv ? p?.qualities ?? [] : play.qualities }
  var audio: Int { tv ? p?.audio ?? -1 : play.audio }
  var sub: Int { tv ? p?.sub ?? -1 : play.sub }
  var quality: Int { tv ? p?.quality ?? 0 : play.quality }
  func setAudio(_ i: Int) { if tv { befehl("audio", i) } else { play.setAudio(i) } }
  func setSub(_ i: Int) { if tv { befehl("sub", i) } else { play.setSub(i) } }
  func setQuality(_ i: Int) { if tv { befehl("quality", i) } else { play.setQuality(i) } }

  /// nil, wenn das Gerät keine Lautstärke meldet.
  var volume: Double? { tv ? (ferner.muted ? 0 : ferner.volume.map { Double($0) / 100 }) : play.chromecast != nil ? cast.volume : nil }
  func setVolume(_ v: Double) { if tv { sende { _ = try await ferner.call("vol", ["set": Int((v * 100).rounded())]) } } else { sende { try await cast.setVolume(v) } } }

  func stop() async {
    if tv { return befehl("stop") }
    let airplay = play.airplay
    await play.stop()
    if !airplay { app.target = "phone" }
  }
}

/// Lässt höchstens alle 120 ms einen Wert durch, das Ende immer.
final class Drossel {
  private var zuletzt = Date.distantPast
  func darf(ende: Bool) -> Bool {
    if !ende, -zuletzt.timeIntervalSinceNow < 0.12 { return false }
    zuletzt = Date()
    return true
  }
}

struct LaeuftSeite: View {
  @State private var zieht: Double?
  @State private var drossel = Drossel()
  @State private var laut: Double?
  private let f = Farben.nacht

  var body: some View {
    GeometryReader { g in
      ZStack(alignment: .top) {
        Color.black.ignoresSafeArea()
        if let s = Fern.jetzt() { inhalt(s, g.size) } else { nichts }
      }
    }
    .design(f)
    .foregroundStyle(.white)
    .listenebene()
    // AirPlay beendet: Der Film läuft auf dem iPhone weiter, also zurück zum Player
    .onChange(of: play.far) { alt, neu in if alt, !neu, play.active, wege.vollbild == .laeuft { wege.zeige(.player) } }
  }

  private var nichts: some View {
    VStack(spacing: 0) {
      Fensterkopf(tv.paired ? tv.name : "Fernseher")
      Leer("tv", play.loading ? "Startet" : "Hier läuft nichts") { Knopf("Etwas aussuchen", icon: "compass", primary: true) { zuReiter(1) } }
    }
    .padding(.horizontal, 24)
  }

  private func inhalt(_ s: Fern, _ platz: CGSize) -> some View {
    ZStack(alignment: .top) {
      // Schein in den Farben des Bildes
      Bild(s.image).frame(width: platz.width + 120, height: platz.height * 0.68).blur(radius: 44)
        .mask { EllipticalGradient(colors: [.black.opacity(0.5), .clear], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5) }
        .frame(width: platz.width).offset(y: -100).allowsHitTesting(false)
      ScrollView {
        VStack(spacing: 0) {
          oben(s)
          Spacer(minLength: 16)
          unten(s)
        }
        .frame(maxWidth: Mass.schmal).frame(maxWidth: .infinity).frame(minHeight: max(0, platz.height - 24))
        .padding(EdgeInsets(top: 0, leading: 24, bottom: 24, trailing: 24))
      }
      .scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize)
    }
  }

  private func oben(_ s: Fern) -> some View {
    VStack(spacing: 0) {
      Fensterkopf(s.geraet, unter: s.art)
      Bildkachel(s.image, r: 24).padding(.top, 14)
      Text(s.title).disp(26, .fett, line: 31, spacing: -0.02, .white).multilineTextAlignment(.center).lineLimit(2).padding(.top, 20)
      if !s.line.isEmpty { Text(s.line).txt(15, line: 21, f.dim).lineLimit(1) }
      Zeitgeber {
        let p = zieht ?? s.pos, d = s.dur
        VStack(spacing: 0) {
          Schieber(value: d > 0 ? p / d : 0, onChange: { zieht = d * $0 }) {
            s.seek(d * $0)
            zieht = nil
          }
          HStack {
            Text(clock(p))
            Spacer()
            Text("−\(clock(max(0, d - p)))")
          }
          .txt(13, line: 18, f.dim, ziffern: true)
        }
      }
      .padding(.top, 14)
      GlasGruppe {
        HStack(spacing: 0) {
          if s.folge { Rund("prev", "Vorige Folge", an: s.prev) { s.go(-1) } } else { Color.clear.frame(width: Mass.tipp, height: 1) }
          Spacer(minLength: 0)
          Rund("rw", "10 Sekunden zurück", size: 52, ic: 27) { s.jump(-10) }
          Spacer(minLength: 0)
          Rund(s.playing ? "pause" : "play", s.playing ? "Pause" : "Abspielen", size: 76, hell: true) { s.toggle() }
          Spacer(minLength: 0)
          Rund("ff", "10 Sekunden vor", size: 52, ic: 27) { s.jump(10) }
          Spacer(minLength: 0)
          if s.folge { Rund("next", "Nächste Folge", an: s.next) { s.go(1) } } else { Color.clear.frame(width: Mass.tipp, height: 1) }
        }
      }
      .padding(.top, 10)
    }
  }

  private func unten(_ s: Fern) -> some View {
    VStack(spacing: 0) {
      if let v = s.volume {
        HStack(spacing: 14) {
          Ic("speaker", size: 20).foregroundStyle(f.dim)
          Schieber(value: laut ?? v, label: "Lautstärke", dick: true, onChange: {
            laut = $0
            if drossel.darf(ende: false) { s.setVolume($0) }
          }) {
            laut = nil
            s.setVolume($0)
          }
        }
      }
      if let e = s.fehler { Text(e).txt(14, line: 19, f.erText).multilineTextAlignment(.center).padding(.bottom, 10) }
      let ton = s.audios, unter = s.subs
      Kasten(pad: .null) {
        if !ton.isEmpty { Auswahl("Tonspur", ton.map { spur($0.1) }, ton.firstIndex { $0.0 == s.audio } ?? 0) { s.setAudio(ton[$0].0) } }
        Auswahl("Untertitel", ["Aus"] + unter.map { spur($0.1) }, (unter.firstIndex { $0.0 == s.sub } ?? -1) + 1) { s.setSub($0 == 0 ? -1 : unter[$0 - 1].0) }
        if !s.qualities.isEmpty { Auswahl("Qualität", s.qualities, s.quality) { s.setQuality($0) } }
      }
      .padding(.top, 8)
      GlasGruppe {
        HStack(spacing: 10) {
          Knopf("Auf dem iPhone weiterschauen", icon: "phone", wide: true, onTap: hierWeiter)
          Rund("close", "Beenden", size: 48, ic: 20) {
            Task {
              await s.stop()
              if wege.vollbild == .laeuft { wege.zeige(nil) }
            }
          }
        }
      }
      .padding(.top, 16)
    }
  }

  /// „German - Dolby Digital+ - 5.1 - Default“ wird „German · Dolby Digital+ · 5.1“.
  private func spur(_ s: String) -> String { s.components(separatedBy: " - ").filter { $0 != "Default" }.joined(separator: " · ") }
}

/// Kopf eines Vollbilds mit Pfeil nach unten.
struct Fensterkopf: View {
  let title: String
  var unter = ""
  var onClose: (() -> Void)?
  @Environment(\.farben) private var f

  init(_ title: String, unter: String = "", onClose: (() -> Void)? = nil) {
    self.title = title
    self.unter = unter
    self.onClose = onClose
  }

  var body: some View {
    HStack(spacing: 0) {
      Rund("chevD", "Schließen", ic: 20) { if let onClose { onClose() } else { wege.zeige(nil) } }
      VStack(spacing: 0) {
        Text(title).disp(16, line: 21, f.ink).lineLimit(1)
        if !unter.isEmpty { Text(unter).txt(12, line: 14, f.dim) }
      }
      .frame(maxWidth: .infinity)
      if play.airplay { Rund("airplay", "AirPlay", on: true) { spieler.waehleAusgang() } } else { Color.clear.frame(width: Mass.tipp, height: 1) }
    }
    .frame(height: 60)
  }
}
