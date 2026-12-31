import SwiftUI

struct PlayerPage: View {
  private enum PanelKind: String { case set, eps, dev }

  @State private var ui = true
  @State private var isLocked = false
  /// Open panel on the right.
  @State private var panel: PanelKind?
  @State private var stays: String?
  @State private var dragValue: Double?
  @State private var alreadyThere: Task<Void, Never>?
  @State private var hudHideTask: Task<Void, Never>?
  @State private var jumpHideTask: Task<Void, Never>?
  @State private var jumpAmount = 0
  @State private var lastTap = Date.distantPast
  @State private var adjustsBrightness = false
  @State private var hud = false
  @State private var currentValue = 0.0
  @State private var lastValue: Double?
  @State private var closing = false
  private let f = Palette.night

  var body: some View {
    GeometryReader { g in
      let r = g.safeAreaInsets
      buildLayout(CGSize(width: g.size.width + r.leading + r.trailing, height: g.size.height + r.top + r.bottom), leftSide: min(80, max(56, r.leading)), rightSide: min(80, max(56, r.trailing)), edgeInset: r.trailing).ignoresSafeArea()
    }
    .background { Color.black.ignoresSafeArea() }
    .foregroundStyle(.white)
    .design(f)
    .dropdownLayer()
    .onAppear { present() }
    .onDisappear { [alreadyThere, hudHideTask, jumpHideTask].forEach { $0?.cancel() } }
    .onChange(of: play.airplay) { _, enabled in if enabled, router.fullScreen == .player { router.present(.nowPlaying) } }
    .onChange(of: play.active) { _, enabled in if !enabled { closePage(stopServer: false) } }
    .onChange(of: play.ended) { _, enabled in if enabled, play.neighbour(1) == nil { closePage() } }
    .accessibilityAction(.escape) { if panel != nil { openPanel(nil) } else { closePage() } }
  }

  // MARK: Flow

  private func closePage(stopServer: Bool = true) {
    guard !closing, router.fullScreen == .player else { return }
    closing = true
    if stopServer { Task { await play.stop() } }
    router.present(nil)
  }

  private func present(_ enabled: Bool = true) {
    alreadyThere?.cancel()
    withAnimation(enabled ? Motion.quickFade : Motion.fadeOut) { ui = enabled }
    guard enabled else { return }
    #if DEBUG
      if DemoMode.controlsStay { return }
    #endif
    alreadyThere = Task {
      await pause(5)
      if !Task.isCancelled, play.playing, panel == nil, dragValue == nil { withAnimation(Motion.fadeOut) { ui = false } }
    }
  }

  private func openPanel(_ n: PanelKind?) {
    withAnimation(Motion.reducedMotion ? nil : n == nil ? Motion.fadeOut : Motion.smooth(0.42)) { panel = n }
    if n == nil { present() }
  }

  private func tapped(_ x: Double) {
    if panel != nil { return openPanel(nil) }
    let isDouble = -lastTap.timeIntervalSinceNow < 0.3
    lastTap = Date()
    if !isLocked, isDouble, x < 0.38 || x > 0.62 {
      let s = x < 0.5 ? -10 : 10
      play.jump(Double(s))
      Haptics.impact(.light)
      jumpAmount = jumpAmount.signum() == s.signum() ? jumpAmount + s : s
      ui = false
      jumpHideTask?.cancel()
      jumpHideTask = Task {
        await pause(0.7)
        if !Task.isCancelled { jumpAmount = 0 }
      }
      return
    }
    present(!ui)
  }

  /// Dragging on the left controls brightness, on the right volume.
  private func adjustLevel(_ d: DragGesture.Value, _ g: CGSize) {
    if isLocked || panel != nil { return }
    if lastValue == nil {
      if abs(d.translation.width) > abs(d.translation.height) { return }
      adjustsBrightness = d.startLocation.x < g.width / 2
      currentValue = adjustsBrightness ? videoPlayer.screenBrightness : videoPlayer.outputVolumeLevel
      lastValue = d.translation.height
    }
    hudHideTask?.cancel()
    hud = true
    currentValue = min(1, max(0, currentValue - (d.translation.height - (lastValue ?? 0)) / (g.height * 0.8)))
    lastValue = d.translation.height
    if adjustsBrightness { videoPlayer.setBrightness(currentValue) } else { videoPlayer.setOutputVolume(currentValue) }
  }

  private func endAdjusting() {
    guard lastValue != nil else { return }
    lastValue = nil
    hudHideTask = Task {
      await pause(0.7)
      if !Task.isCancelled { hud = false }
    }
  }

  private func pictureInPicture() {
    guard videoPlayer.beginPip() else { return showToast("Bild in Bild ist auf diesem Gerät aus") }
    closing = true
    router.present(nil)
  }

  // MARK: Layout

  private func buildLayout(_ g: CGSize, leftSide: Double, rightSide: Double, edgeInset: Double) -> some View {
    let unobstructed = !isLocked && panel == nil && !play.pip, enabled = ui && unobstructed, next = play.neighbour(1)
    return ZStack {
      VideoSurface().scaleEffect(Double(Play.zooms[play.zoom]) / 100)
      Color.clear.contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 12).onChanged { adjustLevel($0, g) }.onEnded { _ in endAdjusting() })
        .onTapGesture { tapped($0.x / max(1, g.width)) }
        .accessibilityLabel(enabled ? "Bedienung ausblenden" : "Bedienung einblenden").accessibilityAddTraits(.isButton)
      if dragValue == nil, let z = play.line, !play.pip {
        SubtitleText(text: z, size: [16.0, 20, 26][app.prefs.i("subsize")])
          .padding(.leading, leftSide).padding(.trailing, panel != nil ? 390 : rightSide).padding(.bottom, enabled ? 96 : 26).frame(maxHeight: .infinity, alignment: .bottom).allowsHitTesting(false)
      }
      if jumpAmount != 0 { jumpIndicator(g) }
      controls(g, leftSide, rightSide, next).opacity(enabled ? 1 : 0).allowsHitTesting(enabled).accessibilityHidden(!enabled)
      if play.loading, !enabled, play.error == nil, !play.pip { Spinner(size: 40).allowsHitTesting(false) }
      if let e = play.error, panel == nil {
        VStack(spacing: 16) {
          Text(e).disp(18, line: 24, .white).multilineTextAlignment(.center)
          PillButton("Erneut versuchen", icon: "reset", picture: true) { if let m = play.item { startPlayback(m, from: play.pos, destinationId: "phone") } }
        }
        .padding(.top, 40)
      }
      if isLocked {
        PillButton("Entsperren", icon: "lock", picture: true) {
          isLocked = false
          present()
        }
        .opacity(ui ? 1 : 0).allowsHitTesting(ui).padding(.bottom, 40).frame(maxHeight: .infinity, alignment: .bottom)
      }
      if play.inIntro, !play.introDone, unobstructed { Entrance { PillButton("Intro überspringen", icon: "next", picture: true) { play.skipIntro() } }.padding(.trailing, rightSide).padding(.bottom, 92).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing) }
      if let next, play.inOutro || play.ended, stays != play.item?.id, unobstructed { upNext(next).id(next.id).padding(.trailing, rightSide).padding(.bottom, 26).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing) }
      hudView.opacity(hud ? 1 : 0).animation(Motion.pressSpring, value: hud).allowsHitTesting(false).padding(.leading, leftSide).padding(.trailing, rightSide).frame(maxWidth: .infinity, alignment: adjustsBrightness ? .leading : .trailing)
      if let panel {
        panelView(panel).frame(width: 370).padding(.vertical, 12).padding(.trailing, 12 + max(0, edgeInset - 20)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
          .transition(.opacity.combined(with: .offset(x: 44))).id(panel)
      }
    }
    .frame(width: g.width, height: g.height).clipped()
  }

  private func jumpIndicator(_ g: CGSize) -> some View {
    let l = jumpAmount < 0
    return Text("\(l ? "−" : "+")\(abs(jumpAmount)) s").disp(24, .boldWeight, line: 30, .white)
      .frame(width: g.width * 0.38, height: g.height)
      .background { RadialGradient(colors: [.white.opacity(0.22), .white.opacity(0)], center: l ? .leading : .trailing, startRadius: 0, endRadius: min(g.width * 0.38, g.height) * 1.1) }
      .frame(maxWidth: .infinity, alignment: l ? .leading : .trailing).allowsHitTesting(false)
  }

  private func controls(_ g: CGSize, _ leftSide: Double, _ rightSide: Double, _ next: Media?) -> some View {
    ZStack {
      LinearGradient(stops: [.init(color: .black.opacity(0.6), location: 0), .init(color: .black.opacity(0.18), location: 0.3), .init(color: .black.opacity(0.18), location: 0.62), .init(color: .black.opacity(0.72), location: 1)], startPoint: .top, endPoint: .bottom).allowsHitTesting(false)
      head.padding(.leading, leftSide - 2).padding(.trailing, rightSide - 2).padding(.top, 18).frame(maxHeight: .infinity, alignment: .top)
      if play.error == nil { centerControls(next) }
      bottomBar(g.width - leftSide - rightSide).padding(.leading, leftSide).padding(.trailing, rightSide).padding(.bottom, 22).frame(maxHeight: .infinity, alignment: .bottom)
    }
  }

  private var head: some View {
    let m = play.item
    return GlassGroup(gapWidth: 6) {
      HStack(spacing: 12) {
        RoundButton("back", "Zurück", ic: 20, picture: true) { closePage() }
        VStack(alignment: .leading, spacing: 0) {
          Text(m?.title ?? "").disp(18, line: 23, .white).lineLimit(1)
          if !play.subtitle.isEmpty { Text(play.subtitle).txt(13, line: 18, .white.opacity(0.85)).lineLimit(1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        HStack(spacing: 2) {
          if !app.offline { RoundButton("cast", "Abspielen auf", picture: true) { openPanel(.dev) } }
          RoundButton("pip", "Bild in Bild", picture: true) { pictureInPicture() }
          RoundButton("lock", "Sperren", picture: true) {
            isLocked = true
            present()
          }
          if play.episodes.count > 1, m?.isEpisode == true { RoundButton("list", "Folgen", picture: true) { openPanel(.eps) } }
          RoundButton("gear", "Einstellungen", picture: true) { openPanel(.set) }
        }
      }
    }
  }

  private func centerControls(_ next: Media?) -> some View {
    let showsEpisode = play.item?.isEpisode == true
    return GlassGroup {
      HStack(spacing: 22) {
        if showsEpisode { RoundButton("prev", "Vorige Folge", picture: true, enabled: play.neighbour(-1) != nil) { pressed { play.go(-1) } } }
        RoundButton("rw", "10 Sekunden zurück", size: 56, ic: 28, picture: true) { pressed { play.jump(-10) } }
        if play.loading, dragValue == nil {
          Spinner(size: 34, tone: .white).frame(width: 76, height: 76).glassSurface(Circle(), darkGlass: true, mediaKind: .picture)
        } else {
          RoundButton(play.playing ? "pause" : "play", play.playing ? "Pause" : "Abspielen", size: 76, ic: 36, picture: true) { pressed { play.toggle() } }
        }
        RoundButton("ff", "10 Sekunden vor", size: 56, ic: 28, picture: true) { pressed { play.jump(10) } }
        if showsEpisode { RoundButton("next", "Nächste Folge", picture: true, enabled: next != nil) { pressed { play.go(1) } } }
      }
    }
  }

  /// Every press keeps the controls open for another five seconds.
  private func pressed(_ performAction: () -> Void) {
    performAction()
    present()
  }

  private func bottomBar(_ w: Double) -> some View {
    let d = play.dur, pos = dragValue ?? play.pos, v = d > 0 ? min(1, max(0, pos / d)) : 0, remaining = max(0, d - pos)
    let endTime = Date(timeIntervalSinceNow: remaining / Play.speeds[play.tempo])
    return VStack(spacing: 0) {
      TrackSlider(value: v, marks: d > 0 ? [play.intro?.end, play.outro?.start].compactMap { $0.map { $0 / d } } : [], buffer: d > 0 ? play.buf / d : 0, onChange: {
        alreadyThere?.cancel()
        dragValue = d * $0
      }) {
        play.seek(d * $0)
        dragValue = nil
        present()
      }
      HStack {
        Text(clock(pos))
        Spacer()
        if d > 0 { Text("Endet um \(endTime.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(Locale(identifier: "de")))) · −\(clock(remaining))") }
      }
      .txt(13, line: 18, .white.opacity(0.9), monospacedDigits: true)
    }
    .overlay(alignment: .bottomLeading) { if dragValue != nil { SeekPreview(pos: pos).offset(x: min(max(0, w - 168), max(0, w * v - 84)), y: -62).allowsHitTesting(false) } }
  }

  private var hudView: some View {
    VStack(spacing: 10) {
      GeometryReader { g in
        Capsule().fill(.white.opacity(0.25)).overlay(alignment: .bottom) { Capsule().fill(.white).frame(height: g.size.height * currentValue) }
      }
      .frame(width: 6)
      Ic(adjustsBrightness ? "sun" : "speaker", size: 20).foregroundStyle(.white)
    }
    .padding(.vertical, 14).frame(width: 48, height: 170).glassSurface(24, darkGlass: true, mediaKind: .picture)
  }

  private func upNext(_ n: Media) -> some View {
    Entrance {
      VStack(spacing: 8) {
        HStack(spacing: 12) {
          ImageTile(n.image, r: 20).frame(width: 112)
          VStack(alignment: .leading, spacing: 0) {
            Text("Nächste Folge").txt(13, line: 18, f.dim)
            Text("\(n.episode.map { "\($0). " } ?? "")\(n.name)").disp(16, line: 21, .white).lineLimit(2)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        HStack(spacing: 8) {
          PillButton(play.ended ? "Schließen" : "Abspann", wide: true, h: 40) { if play.ended { closePage() } else { stays = play.item?.id } }
          PillButton("Abspielen", icon: "play", primary: true, wide: true, h: 40) { play.go(1) }
        }
      }
      .padding(EdgeInsets(top: 12, leading: 12, bottom: 8, trailing: 12)).frame(width: 330).glassSurface(32, darkGlass: true, mediaKind: .picture)
    }
  }

  private func panelView(_ k: PanelKind) -> some View {
    let form = RoundedRectangle(cornerRadius: 42, style: .continuous)
    return VStack(spacing: 0) {
      HStack {
        Text(k == .dev ? "Abspielen auf" : k == .eps ? ((play.item?.season ?? 0) == 0 ? "Extras" : "Staffel \(play.item?.season ?? 0)") : "Einstellungen").disp(20, line: 26, .white).frame(maxWidth: .infinity, alignment: .leading)
        RoundButton("close", "Schließen", size: 40, ic: 16) { openPanel(nil) }
      }
      .padding(EdgeInsets(top: 10, leading: 24, bottom: 6, trailing: 10))
      switch k {
      case .eps:
        EpisodeList { e in
          openPanel(nil)
          startPlayback(e, from: e.played ? 0 : nil, destinationId: "phone")
        }
      case .dev:
        ScrollView {
          DeviceList { z in
            openPanel(nil)
            if z != "phone" { Task { await switchDevice(z) } }
          }
          .padding(EdgeInsets(top: 0, leading: 16, bottom: 20, trailing: 16))
        }
      case .set: ScrollView { settingsList.padding(EdgeInsets(top: 0, leading: 16, bottom: 20, trailing: 16)) }
      }
    }
    .scrollIndicators(.hidden).clipShape(form).contentShape(form).glassSurface(form, darkGlass: true, mediaKind: .picture)
  }

  private var settingsList: some View {
    let audioTracks = play.audios, subTracks = play.subs, pointSize = app.prefs.i("subsize"), zoom = Play.zooms[play.zoom]
    return RowBox(pad: .noInsets) {
      if play.local == nil { Dropdown("Qualität", play.qualities, play.quality) { play.setQuality($0) } }
      if !audioTracks.isEmpty { Dropdown("Tonspur", audioTracks.map(\.label), audioTracks.firstIndex { $0.index == play.audio } ?? 0) { play.setAudio(audioTracks[$0].index) } }
      Dropdown("Untertitel", ["Aus"] + subTracks.map(\.label), (subTracks.firstIndex { $0.index == play.sub } ?? -1) + 1) { play.setSub($0 == 0 ? -1 : subTracks[$0 - 1].index) }
      StepperRow("Untertitelgröße", ["Klein", "Mittel", "Groß"][pointSize]) { app.prefs.set("subsize", min(2, max(0, pointSize + $0))) }
      StepperRow("Tempo", "\(Play.speeds[play.tempo].formatted(.number.locale(Locale(identifier: "de"))))×") { play.setTempo($0) }
      StepperRow("Zoom", zoom == 100 ? "Original" : "\(zoom) %") { play.setZoom($0) }
      Dropdown("Sleeptimer", Play.sleeps, play.sleep) { play.setSleep($0) }
    }
  }
}

/// White text with a dark outline.
private struct SubtitleText: View {
  let text: String, size: Double
  var body: some View {
    let t = Text(text).txt(size, .mediumWeight, line: size * 1.3).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
    ZStack {
      ZStack { ForEach(0..<12, id: \.self) { i in t.foregroundStyle(.black).offset(x: cos(Double(i) * .pi / 6) * size * 0.08, y: sin(Double(i) * .pi / 6) * size * 0.08) } }.compositingGroup().opacity(0.85).accessibilityHidden(true)
      t.foregroundStyle(.white)
    }
    .dynamicTypeSize(.large).frame(maxWidth: .infinity)
  }
}

/// Image at the dragged position if the server has preview images, otherwise only the time.
private struct SeekPreview: View {
  let pos: Double
  var body: some View {
    let timeText = Text(clock(pos)).disp(14, line: 18, .white, monospacedDigits: true)
    if let v = play.previewTile(pos) {
      let h = 168 * Double(v.t.height) / Double(max(1, v.t.width))
      RemoteImage(v.url, plain: Palette.night.ph, head: app.jf.headers).frame(width: 168 * Double(v.t.cols), height: h * Double(v.t.rows)).offset(x: -168 * Double(v.x), y: -h * Double(v.y))
        .frame(width: 168, height: h, alignment: .topLeading).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white, lineWidth: 2) }
        .overlay(alignment: .bottom) { timeText.padding(.horizontal, 8).padding(.vertical, 1).background(Palette.imageGlass, in: Capsule()).padding(.bottom, 6) }
    } else {
      timeText.padding(.horizontal, 14).padding(.vertical, 6).background(Palette.panel, in: Capsule()).frame(width: 168)
    }
  }
}

private struct EpisodeList: View {
  let onPick: (Media) -> Void
  var body: some View {
    let l = play.episodes.filter { $0.season == play.item?.season }
    ScrollViewReader { p in
      ScrollView {
        LazyVStack(spacing: 4) {
          ForEach(l) { e in
            ImageRow(image: e.image, title: "\(e.episode.map { "\($0). " } ?? "")\(e.name)", sub: e.minutes > 0 ? "\(e.minutes) Min" : "", rightNow: e.id == play.item?.id, onTap: { onPick(e) }, destinationId: { if e.played { WatchedMark().cornerInset(.topTrailing, 6) } })
          }
        }
        .padding(EdgeInsets(top: 0, leading: 16, bottom: 20, trailing: 16))
      }
      .onAppear { if let id = play.item?.id { p.scrollTo(id, anchor: .center) } }
    }
  }
}
