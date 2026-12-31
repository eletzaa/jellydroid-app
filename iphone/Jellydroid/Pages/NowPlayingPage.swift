import SwiftUI

/// Common view of the Jellydroid TV, Chromecast and AirPlay.
struct RemotePlayback {
  let tv: Bool
  private var p: TvPlayer? { Jellydroid.tv.player }
  private var tvLink: Tv { Jellydroid.tv }

  static func rightNow() -> RemotePlayback? { play.active && play.far ? RemotePlayback(tv: false) : Jellydroid.tv.player != nil ? RemotePlayback(tv: true) : nil }

  var deviceName: String { tv ? tvLink.name : play.airplay ? play.airplayName : play.chromecast.map(Cast.nameOf) ?? "" }
  var connectionLabel: String { tv ? "" : play.airplay ? "AirPlay" : "Chromecast" }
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
  var showsEpisode: Bool { tv ? p?.episode ?? false : play.item?.isEpisode ?? false }
  var failureText: String? { tv ? p?.error : nil }

  private func sendCommand(_ was: String, _ v: Int? = nil) { transmit { try await tvLink.cmd(was, v) } }
  func toggle() { if tv { sendCommand("toggle") } else { play.toggle() } }
  func seek(_ s: Double) { if tv { sendCommand("seek", Int(s * 1000)) } else { play.seek(s) } }
  func jump(_ s: Int) { if tv { sendCommand("jump", s * 1000) } else { play.jump(Double(s)) } }
  func go(_ d: Int) { if tv { sendCommand(d > 0 ? "next" : "prev") } else { play.go(d) } }

  var audios: [(Int, String)] { tv ? p?.audios ?? [] : play.audios.map { ($0.index, $0.label) } }
  var subs: [(Int, String)] { tv ? p?.subs ?? [] : play.subs.map { ($0.index, $0.label) } }
  var qualities: [String] { tv ? p?.qualities ?? [] : play.qualities }
  var audio: Int { tv ? p?.audio ?? -1 : play.audio }
  var sub: Int { tv ? p?.sub ?? -1 : play.sub }
  var quality: Int { tv ? p?.quality ?? 0 : play.quality }
  func setAudio(_ i: Int) { if tv { sendCommand("audio", i) } else { play.setAudio(i) } }
  func setSub(_ i: Int) { if tv { sendCommand("sub", i) } else { play.setSub(i) } }
  func setQuality(_ i: Int) { if tv { sendCommand("quality", i) } else { play.setQuality(i) } }

  /// nil if the device reports no volume.
  var volume: Double? { tv ? (tvLink.muted ? 0 : tvLink.volume.map { Double($0) / 100 }) : play.chromecast != nil ? cast.volume : nil }
  func setVolume(_ v: Double) { if tv { transmit { _ = try await tvLink.call("vol", ["set": Int((v * 100).rounded())]) } } else { transmit { try await cast.setVolume(v) } } }

  func stop() async {
    if tv { return sendCommand("stop") }
    let airplay = play.airplay
    await play.stop()
    if !airplay { app.target = "phone" }
  }
}

/// Lets a value through every 120 ms at most, the final one always.
final class Throttle {
  private var lastUsed = Date.distantPast
  func allows(isFinal: Bool) -> Bool {
    if !isFinal, -lastUsed.timeIntervalSinceNow < 0.12 { return false }
    lastUsed = Date()
    return true
  }
}

struct NowPlayingPage: View {
  @State private var dragValue: Double?
  @State private var throttle = Throttle()
  @State private var volumeLevel: Double?
  private let f = Palette.night

  var body: some View {
    GeometryReader { g in
      ZStack(alignment: .top) {
        Color.black.ignoresSafeArea()
        if let s = RemotePlayback.rightNow() { contentView(s, g.size) } else { emptyView }
      }
    }
    .design(f)
    .foregroundStyle(.white)
    .dropdownLayer()
    // AirPlay ended: the film continues on the iPhone, so back to the player
    .onChange(of: play.far) { wasFar, isFar in if wasFar, !isFar, play.active, router.fullScreen == .nowPlaying { router.present(.player) } }
  }

  private var emptyView: some View {
    VStack(spacing: 0) {
      FullScreenHeader(tv.paired ? tv.name : "Fernseher")
      EmptyState("tv", play.loading ? "Startet" : "Hier läuft nichts") { PillButton("Etwas aussuchen", icon: "compass", primary: true) { selectTab(1) } }
    }
    .padding(.horizontal, 24)
  }

  private func contentView(_ s: RemotePlayback, _ availableSize: CGSize) -> some View {
    ZStack(alignment: .top) {
      // Glow in the colors of the artwork
      RemoteImage(s.image).frame(width: availableSize.width + 120, height: availableSize.height * 0.68).blur(radius: 44)
        .mask { EllipticalGradient(colors: [.black.opacity(0.5), .clear], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5) }
        .frame(width: availableSize.width).offset(y: -100).allowsHitTesting(false)
      ScrollView {
        VStack(spacing: 0) {
          upperPart(s)
          Spacer(minLength: 16)
          lowerPart(s)
        }
        .frame(maxWidth: Metrics.narrow).frame(maxWidth: .infinity).frame(minHeight: max(0, availableSize.height - 24))
        .padding(EdgeInsets(top: 0, leading: 24, bottom: 24, trailing: 24))
      }
      .scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize)
    }
  }

  private func upperPart(_ s: RemotePlayback) -> some View {
    VStack(spacing: 0) {
      FullScreenHeader(s.deviceName, belowContent: s.connectionLabel)
      ImageTile(s.image, r: 24).padding(.top, 14)
      Text(s.title).disp(26, .boldWeight, line: 31, spacing: -0.02, .white).multilineTextAlignment(.center).lineLimit(2).padding(.top, 20)
      if !s.line.isEmpty { Text(s.line).txt(15, line: 21, f.dim).lineLimit(1) }
      SecondsTicker {
        let p = dragValue ?? s.pos, d = s.dur
        VStack(spacing: 0) {
          TrackSlider(value: d > 0 ? p / d : 0, onChange: { dragValue = d * $0 }) {
            s.seek(d * $0)
            dragValue = nil
          }
          HStack {
            Text(clock(p))
            Spacer()
            Text("−\(clock(max(0, d - p)))")
          }
          .txt(13, line: 18, f.dim, monospacedDigits: true)
        }
      }
      .padding(.top, 14)
      GlassGroup {
        HStack(spacing: 0) {
          if s.showsEpisode { RoundButton("prev", "Vorige Folge", enabled: s.prev) { s.go(-1) } } else { Color.clear.frame(width: Metrics.tapTarget, height: 1) }
          Spacer(minLength: 0)
          RoundButton("rw", "10 Sekunden zurück", size: 52, ic: 27) { s.jump(-10) }
          Spacer(minLength: 0)
          RoundButton(s.playing ? "pause" : "play", s.playing ? "Pause" : "Abspielen", size: 76, lightMode: true) { s.toggle() }
          Spacer(minLength: 0)
          RoundButton("ff", "10 Sekunden vor", size: 52, ic: 27) { s.jump(10) }
          Spacer(minLength: 0)
          if s.showsEpisode { RoundButton("next", "Nächste Folge", enabled: s.next) { s.go(1) } } else { Color.clear.frame(width: Metrics.tapTarget, height: 1) }
        }
      }
      .padding(.top, 10)
    }
  }

  private func lowerPart(_ s: RemotePlayback) -> some View {
    VStack(spacing: 0) {
      if let v = s.volume {
        HStack(spacing: 14) {
          Ic("speaker", size: 20).foregroundStyle(f.dim)
          TrackSlider(value: volumeLevel ?? v, label: "Lautstärke", thick: true, onChange: {
            volumeLevel = $0
            if throttle.allows(isFinal: false) { s.setVolume($0) }
          }) {
            volumeLevel = nil
            s.setVolume($0)
          }
        }
      }
      if let e = s.failureText { Text(e).txt(14, line: 19, f.errorText).multilineTextAlignment(.center).padding(.bottom, 10) }
      let audioTrack = s.audios, belowContent = s.subs
      RowBox(pad: .noInsets) {
        if !audioTrack.isEmpty { Dropdown("Tonspur", audioTrack.map { trackLabel($0.1) }, audioTrack.firstIndex { $0.0 == s.audio } ?? 0) { s.setAudio(audioTrack[$0].0) } }
        Dropdown("Untertitel", ["Aus"] + belowContent.map { trackLabel($0.1) }, (belowContent.firstIndex { $0.0 == s.sub } ?? -1) + 1) { s.setSub($0 == 0 ? -1 : belowContent[$0 - 1].0) }
        if !s.qualities.isEmpty { Dropdown("Qualität", s.qualities, s.quality) { s.setQuality($0) } }
      }
      .padding(.top, 8)
      GlassGroup {
        HStack(spacing: 10) {
          PillButton("Auf dem iPhone weiterschauen", icon: "phone", wide: true, onTap: continueHere)
          RoundButton("close", "Beenden", size: 48, ic: 20) {
            Task {
              await s.stop()
              if router.fullScreen == .nowPlaying { router.present(nil) }
            }
          }
        }
      }
      .padding(.top, 16)
    }
  }

  /// "German - Dolby Digital+ - 5.1 - Default" becomes "German · Dolby Digital+ · 5.1".
  private func trackLabel(_ s: String) -> String { s.components(separatedBy: " - ").filter { $0 != "Default" }.joined(separator: " · ") }
}

/// Header of a full screen page with a down arrow.
struct FullScreenHeader: View {
  let title: String
  var belowContent = ""
  var onClose: (() -> Void)?
  @Environment(\.palette) private var f

  init(_ title: String, belowContent: String = "", onClose: (() -> Void)? = nil) {
    self.title = title
    self.belowContent = belowContent
    self.onClose = onClose
  }

  var body: some View {
    HStack(spacing: 0) {
      RoundButton("chevD", "Schließen", ic: 20) { if let onClose { onClose() } else { router.present(nil) } }
      VStack(spacing: 0) {
        Text(title).disp(16, line: 21, f.ink).lineLimit(1)
        if !belowContent.isEmpty { Text(belowContent).txt(12, line: 14, f.dim) }
      }
      .frame(maxWidth: .infinity)
      if play.airplay { RoundButton("airplay", "AirPlay", on: true) { videoPlayer.pickAudioOutput() } } else { Color.clear.frame(width: Metrics.tapTarget, height: 1) }
    }
    .frame(height: 60)
  }
}
