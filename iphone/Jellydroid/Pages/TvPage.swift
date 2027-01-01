import SwiftUI

@Observable
final class TvApp: Identifiable {
  let pkg: String, label: String, fav: Bool
  var picture: UIImage?
  var banner = false
  var id: String { pkg }
  init(_ pkg: String, _ label: String, _ fav: Bool) {
    self.pkg = pkg
    self.label = label
    self.fav = fav
  }
}

let tvApps = TvApps()

/// Apps on the TV with their images, loaded once per connection.
@Observable
final class TvApps {
  @ObservationIgnored private var isLoaded = false
  private(set) var list: [TvApp] = []
  var favs: [TvApp] { list.contains(where: \.fav) ? list.filter(\.fav) : Array(list.prefix(6)) }

  func tvChanged() {
    if tv.connected, !isLoaded {
      isLoaded = true
      Task { await loadApps() }
    } else if !tv.connected {
      isLoaded = false
    }
  }

  func present(_ l: [TvApp]) { list = l }

  private func loadApps() async {
    do {
      let previousValue = Dictionary(list.map { ($0.pkg, $0) }) { a, _ in a }
      list = try await tv.call("apps")["apps"].list.map { a in
        let n = TvApp(a["pkg"].str ?? "", a["label"].str ?? "", a["fav"].bool), v = previousValue[n.pkg]
        n.picture = v?.picture
        n.banner = v?.banner ?? false
        return n
      }
      for a in list where a.picture == nil {
        if !tv.connected { return }
        guard let r = try? await tv.call("appimage", ["pkg": a.pkg]), let d = Data(base64Encoded: r["png"].str ?? "") else { continue }
        a.banner = r["banner"].bool
        a.picture = UIImage(data: d)
      }
    } catch { print("Apps: \(error)") }
  }
}

struct AppTile: View {
  let a: TvApp
  var w: Double? = 112
  var onTap: (() -> Void)?

  var body: some View {
    Pressing(label: a.label, onTap: {
      onTap?()
      transmit {
        _ = try await tv.call("launch", ["pkg": a.pkg])
        showToast("\(a.label) startet am Fernseher")
      }
    }) {
      Color.clear.aspectRatio(16 / 9, contentMode: .fit)
        .overlay {
          if let b = a.picture, a.banner {
            Image(uiImage: b).resizable().scaledToFill()
          } else {
            avatarColor(a.label).overlay {
              VStack(spacing: 3) {
                if let b = a.picture { Image(uiImage: b).resizable().scaledToFit().frame(height: 26).clipShape(RoundedRectangle(cornerRadius: 6)) }
                Text(a.label).disp(a.picture == nil ? 14 : 11, line: a.picture == nil ? 17 : 13, .white).lineLimit(a.picture == nil ? 2 : 1).multilineTextAlignment(.center).dynamicTypeSize(.large)
              }
              .padding(8)
            }
          }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
    .frame(width: w.map { CGFloat($0) })
  }
}

struct AppRow: View {
  var body: some View {
    if !tvApps.favs.isEmpty {
      MediaRow("Apps am Fernseher", onTap: { showSheet { AllApps() } }) { ForEach(tvApps.favs) { AppTile(a: $0) } }
    }
  }
}

private struct AllApps: View {
  var body: some View {
    SheetFrame("Apps am Fernseher") {
      LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) { ForEach(tvApps.list) { AppTile(a: $0, w: nil) { router.sheetItem = nil } } }
    }
  }
}

typealias KeyPressed = (_ key: String, _ isLong: Bool) -> Void

struct TvPage: View {
  @State private var volumeOverride: Double?
  @State private var throttle = Throttle()
  @State private var lastReported = Date.distantPast

  var body: some View {
    if !tv.paired {
      ScrollPage {
        PageHeader("Fernseher")
        EmptyState("tv", "Kein Fernseher verbunden") { PillButton("Fernseher verbinden", icon: "plus", primary: true) { router.present(.pairing) } }
      }
    } else if tv.link == .unknown {
      ScrollPage {
        PageHeader(tv.name)
        EmptyState("tv", "Der Fernseher kennt dieses Handy nicht mehr") { PillButton("Neu verbinden", icon: "plus", primary: true) { router.present(.pairing) } }
      }
    } else if !tv.connected {
      let isSearching = tv.link == .searching
      ScrollPage {
        PageHeader(tv.name) { RoundButton("gear", "Fernseher einstellen") { push(.tvSettings) } }
        EmptyState("tv", isSearching ? "Verbindung wird aufgebaut" : app.wifi ? "Der Fernseher ist nicht erreichbar" : "Nur im Heimnetz erreichbar") {
          if isSearching { Spinner() } else { PillButton("Erneut verbinden", icon: "reset", primary: true) { tv.networkChanged() } }
        }
      }
    } else if !tv.on {
      ScrollPage {
        head
        UpdateNotice()
        EmptyState("power", "Der Fernseher ist aus") { PillButton("Einschalten", icon: "power", primary: true) { setPower(true) } }
      }
    } else {
      ScrollPage {
        head
        UpdateNotice()
        transportControls.frame(maxWidth: Metrics.narrow).frame(maxWidth: .infinity).padding(.horizontal, 20).padding(.bottom, 14)
        MediaRow("", bottomInset: 0) {
          GlassButton(label: "Quelle", r: 16, onTap: {
            Haptics.selection()
            showSheet { SourceCache() }
          }) { TileKey(text: "Quelle", icon: "source") }
          ForEach(tvApps.favs) { AppTile(a: $0) }
        }
      }
    }
  }

  private func setPower(_ enabled: Bool) { transmit { _ = try await tv.call("power", ["on": enabled]) } }

  private var head: some View {
    PageHeader(tv.name) {
      RoundButton("gear", "Fernseher einstellen") { push(.tvSettings) }
      RoundButton("power", tv.on ? "Ausschalten" : "Einschalten", on: !tv.on) { setPower(!tv.on) }
    }
  }

  private func pressKey(_ k: String, _ isLong: Bool = false) {
    Haptics.selection()
    Task {
      do { _ = try await tv.call("key", isLong ? ["k": k, "long": true] : ["k": k]) } catch {
        if (error as? TvError)?.code == "keys_blocked", -lastReported.timeIntervalSinceNow < 6 { return }
        lastReported = Date()
        showToast(AppModel.failureText(error))
      }
    }
  }

  private var transportControls: some View {
    let pad = app.prefs.i("pad")
    return VStack(spacing: 14) {
      SegmentSwitch(names: ["Wischfeld", "Tasten"], current: pad) { app.prefs.set("pad", $0) }
      ZStack { if pad == 0 { SwipePad(pressKey: pressKey).transition(.opacity) } else { DirectionPad(pressKey: pressKey).transition(.opacity) } }.animation(Motion.quickFade, value: pad)
      GlassGroup {
        HStack(spacing: 0) {
          RoundButton("ret", "Zurück", size: 52) { pressKey("back") }
          Spacer(minLength: 0)
          RoundButton("house", "Startseite", size: 52) { pressKey("home") }
          Spacer(minLength: 0)
          RoundButton("sidebar", "Sidebar", size: 52) { pressKey("menu") }
          Spacer(minLength: 0)
          RoundButton("keyb", "Tastatur", size: 52) { showSheet { WriteQueue() } }
        }
      }
      .padding(.horizontal, 6)
      GlassGroup {
        HStack(spacing: 12) {
          HoldRepeat(icon: "minus", label: "Leiser", ic: 22) { louder(-1) }
          if let v = tv.volume { TrackSlider(value: volumeOverride ?? (tv.muted ? 0 : Double(v) / 100), label: "Lautstärke", thick: true, onChange: { applyValue($0) }) { applyValue($0, isFinal: true) } } else { Spacer() }
          HoldRepeat(icon: "plus", label: "Lauter", ic: 22) { louder(1) }
          RoundButton(tv.muted ? "mute" : "speaker", "Stumm", size: 52, on: tv.muted) { transmit { _ = try await tv.call("mute") } }
        }
      }
      .padding(.horizontal, 6)
    }
  }

  private func louder(_ d: Int) {
    Haptics.selection()
    transmit { _ = try await tv.call("vol", ["d": d]) }
  }

  private func applyValue(_ v: Double, isFinal: Bool = false) {
    volumeOverride = isFinal ? nil : v
    if throttle.allows(isFinal: isFinal) { transmit { _ = try await tv.call("vol", ["set": Int((v * 100).rounded())]) } }
  }
}

/// Content of a tile key in the size of the app tiles.
struct TileKey: View {
  let text: String, icon: String
  @Environment(\.palette) private var f
  var body: some View {
    HStack(spacing: 8) {
      Ic(icon, size: 20)
      Text(text).disp(14, line: 17).lineLimit(1).dynamicTypeSize(.large)
    }
    .foregroundStyle(f.ink).frame(width: 112, height: 63)
  }
}

/// Swiping moves, tapping is OK, holding is long OK.
struct SwipePad: View {
  let pressKey: KeyPressed
  @State private var p = CGPoint.zero
  @State private var dragOrigin = CGPoint.zero
  @State private var enabled = false
  @State private var moved = false
  @State private var isLong = false
  @State private var timerTask: Task<Void, Never>?
  @Environment(\.palette) private var f
  private static let stepSize = 36.0

  var body: some View {
    Canvas { c, s in
      let nx = Int(s.width / 22), ny = Int(s.height / 22), x0 = (s.width - Double(nx - 1) * 22) / 2, y0 = (s.height - Double(ny - 1) * 22) / 2
      for x in 0..<max(0, nx) { for y in 0..<max(0, ny) { c.fill(Path(ellipseIn: CGRect(x: x0 + Double(x) * 22 - 1.5, y: y0 + Double(y) * 22 - 1.5, width: 3, height: 3)), with: .color(f.a(0.2))) } }
    }
    .overlay(alignment: .topLeading) {
      Circle().fill(Palette.swipeOffset.opacity(isLong ? 0.6 : 0.35)).frame(width: 64, height: 64).scaleEffect(!enabled ? 0.6 : isLong ? 1.25 : 1).opacity(enabled ? 1 : 0)
        .animation(Motion.quickFade, value: enabled).animation(Motion.quickFade, value: isLong).offset(x: p.x - 32, y: p.y - 32)
    }
    .frame(height: 250).clipShape(RoundedRectangle(cornerRadius: 40, style: .continuous)).contentShape(Rectangle())
    .glassSurface(40, darkGlass: f.dark, movable: true)
    .gesture(TouchGesture(performAction: touched))
    .onDisappear { timerTask?.cancel() }
    .accessibilityElement().accessibilityLabel("Wischfeld: wischen bewegt, tippen ist OK, halten ist OK lang").accessibilityAddTraits(.isButton)
    .accessibilityAction { pressKey("ok", false) }
    .accessibilityScrollAction { e in pressKey(e == .leading ? "left" : e == .trailing ? "right" : e == .top ? "up" : "down", false) }
  }

  private func touched(_ gestureState: UIGestureRecognizer.State, _ touchPoint: CGPoint) {
    switch gestureState {
    case .began:
      p = touchPoint
      dragOrigin = touchPoint
      enabled = true
      moved = false
      isLong = false
      timerTask = Task {
        await pause(0.5)
        if Task.isCancelled || moved { return }
        isLong = true
        Haptics.impact(.medium)
        pressKey("ok", true)
      }
    case .changed:
      p = touchPoint
      let dx = touchPoint.x - dragOrigin.x, dy = touchPoint.y - dragOrigin.y
      if isLong || (abs(dx) < Self.stepSize && abs(dy) < Self.stepSize) { return }
      moved = true
      timerTask?.cancel()
      dragOrigin = touchPoint
      pressKey(abs(dx) > abs(dy) ? (dx > 0 ? "right" : "left") : (dy > 0 ? "down" : "up"), false)
    default:
      timerTask?.cancel()
      if gestureState == .ended, !moved, !isLong { pressKey("ok", false) }
      enabled = false
      isLong = false
    }
  }

  /// Takes over from the first touch, so the page does not scroll along.
  private struct TouchGesture: UIGestureRecognizerRepresentable {
    let performAction: (UIGestureRecognizer.State, CGPoint) -> Void
    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
      let g = UILongPressGestureRecognizer()
      g.minimumPressDuration = 0
      g.allowableMovement = .greatestFiniteMagnitude
      g.cancelsTouchesInView = false
      return g
    }
    func handleUIGestureRecognizerAction(_ g: UILongPressGestureRecognizer, context: Context) { performAction(g.state, context.converter.localLocation) }
  }
}

struct DirectionPad: View {
  let pressKey: KeyPressed
  @Environment(\.palette) private var f

  var body: some View {
    ZStack {
      chevron("up", "Hoch", 180).frame(width: 110, height: 74).frame(maxHeight: .infinity, alignment: .top)
      chevron("down", "Runter", 0).frame(width: 110, height: 74).frame(maxHeight: .infinity, alignment: .bottom)
      chevron("left", "Links", 90).frame(width: 74, height: 110).frame(maxWidth: .infinity, alignment: .leading)
      chevron("right", "Rechts", 270).frame(width: 74, height: 110).frame(maxWidth: .infinity, alignment: .trailing)
      GlassButton(label: "OK", onTap: { pressKey("ok", false) }, onLong: { pressKey("ok", true) }) { Text("OK").disp(20, line: 25, f.ink).dynamicTypeSize(.large).frame(width: 100, height: 100) }
    }
    .frame(width: 250, height: 250)
    .glassSurface(Circle(), darkGlass: f.dark)
    .frame(maxWidth: .infinity)
  }

  private func chevron(_ key: String, _ label: String, _ grad: Double) -> some View {
    RepeatKey(label: label, performAction: { pressKey(key, false) }) { Ic("chevD", size: 24).foregroundStyle(f.ink).rotationEffect(.degrees(grad)).frame(maxWidth: .infinity, maxHeight: .infinity) }
  }

  /// Repeats a key while it is held.
  private struct RepeatKey<I: View>: View {
    let label: String
    let performAction: () -> Void
    @ViewBuilder let contentView: I
    @State private var repeatTask: Task<Void, Never>?
    @State private var counted = false
    var body: some View {
      Pressing(label: label, glare: true, onTap: { if !counted { performAction() } }, longPressed: { enabled in
        repeatTask?.cancel()
        guard enabled else { return }
        counted = false
        repeatTask = Task {
          await pause(0.42)
          while !Task.isCancelled {
            counted = true
            performAction()
            await pause(0.13)
          }
        }
      }) { contentView }
      .onDisappear { repeatTask?.cancel() }
    }
  }
}

private struct WriteQueue: View {
  @State private var text = ""
  @State private var timerTask: Task<Void, Never>?
  var body: some View {
    SheetFrame("Am Fernseher schreiben") {
      PanelField(text: $text, hint: "Suchen", auto: true, onChange: {
        timerTask?.cancel()
        let t = text
        timerTask = Task {
          await pause(0.15)
          if !Task.isCancelled { transmit { _ = try await tv.call("text", ["t": t]) } }
        }
      }) {
        timerTask?.cancel()
        let t = text
        transmit { _ = try await tv.call("text", ["t": t, "done": true]) }
        router.sheetItem = nil
      }
    }
  }
}

private struct SourceCache: View {
  @State private var l: [(id: String, label: String)]?
  @State private var failureText: String?

  var body: some View {
    SheetFrame("Quelle") {
      if let failureText {
        SheetError(text: failureText)
      } else if let l {
        OptionBox(bottomInset: 0) {
          ForEach(l, id: \.id) { q in OptionRow(q.label, sel: false) { pick(q.id) } }
          OptionRow("Quellen-Menü am Fernseher", sel: false) { pick("menu") }
        }
      } else {
        Spinner().padding(30)
      }
    }
    .task { do { l = try await tv.call("sources")["sources"].list.map { ($0["id"].str ?? "", $0["label"].str ?? "") } } catch { failureText = AppModel.failureText(error) } }
  }

  private func pick(_ id: String) {
    router.sheetItem = nil
    transmit { _ = try await tv.call("source", ["id": id]) }
  }
}

struct TvSettings: View {
  @State private var c: J?
  private static let designs = ["AUTO", "DARK", "LIGHT"]

  var body: some View {
    ScrollPage(narrow: true) {
      SubpageHeader(tv.name)
      if tv.connected, let c {
        let players = c["players"].list
        RowBox(title: "Design am Fernseher") { ChipBox(names: ["Dynamisch", "Dunkel", "Hell"], cur: Self.designs.firstIndex(of: c["theme"].str ?? "AUTO") ?? 0) { applyValue("theme", Self.designs[$0]) } }
        RowBox(title: "Wiedergabe") {
          if !players.isEmpty { Dropdown("Abspielen mit", players.map { $0["label"].str ?? "" }, players.firstIndex { $0["id"].str == c["player"].str } ?? 0) { applyValue("player", players[$0]["id"].str ?? "") } }
          if c["airplay"].exists { ToggleRow("AirPlay-Empfang", c["airplay"].bool) { applyValue("airplay", $0) } }
        }
      } else {
        RowBox { ListRow("Verbindung") { ConnectionBadge(ok: tv.connected) } }
      }
      RowBox(title: "Jellydroid am Fernseher") {
        ListRow("Updates", value: update.version.map { "V\($0) verfügbar" } ?? update.installed.map { "V\($0)" }, icon: "install", onTap: { push(.update) })
        if update.openCount > 0 { ListRow("Noch nicht eingerichtet", value: "\(update.openCount)", icon: "sliders", onTap: { push(.features) }) }
      }
      PillButton("Fernseher entfernen", icon: "trash") {
        showConfirmSheet("\(tv.name) entfernen", "Entfernen", icon: "trash", cancelLabel: "Abbrechen") {
          if app.target == "tv" { app.target = "phone" }
          Task { await tv.forget() }
          selectTab(3)
        }
      }
      .frame(maxWidth: .infinity)
    }
    .task(id: tv.connected) { await loadContent() }
  }

  private func applyValue(_ k: String, _ v: Any) {
    if var m = c?.map {
      m[k] = v
      c = J(m)
    }
    Task { await loadContent([k: v]) }
  }

  private func loadContent(_ p: [String: Any]? = nil) async {
    guard tv.connected else { return }
    do { c = try await tv.call("config", p) } catch { showToast(AppModel.failureText(error)) }
  }
}
