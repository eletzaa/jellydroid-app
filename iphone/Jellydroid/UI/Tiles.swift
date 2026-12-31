import SwiftUI

/// Tile with a 16:9 image, a title and one line below. In a grid (without [w]) the title may take two lines.
struct MediaTile: View {
  let m: Media
  var w: Double?
  var sub: String?
  /// [playsOnTap]: tapping plays right away, holding opens the details.
  var progressValue = false
  var playsOnTap = false
  var onTap: (() -> Void)?
  @Environment(\.palette) private var f

  var body: some View {
    let isMissing = m.isSeerr && !m.inLibrary, captionText = sub ?? m.subtitle
    Pressing(label: [m.title, captionText].joined(separator: ", "), onTap: { if let onTap { onTap() } else if playsOnTap { startPlayback(m) } else { showDetail(m) } }, onLong: { showDetail(m) }) {
      VStack(alignment: .leading, spacing: 0) {
        ImageTile(m.image, fallback: m.backdrop) {
          if playsOnTap { Ic("play", size: 18).foregroundStyle(.white).frame(width: 36, height: 36).glassSurface(18, darkGlass: true, mediaKind: .picture).environment(\.colorScheme, .dark).cornerInset(.topTrailing, 10) }
          if isMissing, let s = m.statusLabel { StatusBadge(text: s, isOnScreen: m.seerr == 5).cornerInset(.topLeading, 8) }
          if !isMissing, m.played { WatchedMark().cornerInset(.topTrailing, 8) }
          if progressValue, m.progress > 0 { ProgressLine(m.progress, tone: .white, baseQuery: .white.opacity(0.32)).cornerInset(.bottom, 10) }
        }
        Text(m.title).disp(15, line: 19, f.ink).lineLimit(w == nil ? 2 : 1).multilineTextAlignment(.leading).padding(.top, 9)
        Text(captionText.isEmpty ? " " : captionText).txt(13, line: 18, f.dim, monospacedDigits: true).lineLimit(1)
      }
      .frame(width: w.map { CGFloat($0) }).frame(maxWidth: w == nil ? .infinity : nil, alignment: .leading)
    }
  }
}

struct WatchedMark: View {
  var body: some View { Ic("check", size: 13).foregroundStyle(Palette.okInk).frame(width: 24, height: 24).background(Palette.ok, in: Circle()) }
}

struct StatusBadge: View {
  let text: String
  var isOnScreen = false
  var body: some View {
    HStack(spacing: 4) {
      Ic(isOnScreen ? "check" : "clock", size: 12)
      Text(text).txt(12, .mediumWeight, line: 16)
    }
    .foregroundStyle(isOnScreen ? Palette.night.okText : Palette.night.warmAccent).padding(.leading, 6).padding(.trailing, 9).frame(height: 24).background(Color(argb: 0xC714_1821), in: Capsule())
  }
}

/// List with a small image on the left: search, downloads, episodes.
struct ImageRow<A: View, U: View, R: View>: View {
  let image: String?
  let title: String
  let sub: String
  var fallback: String?
  /// Row with a check mark, which then belongs to the tap area.
  var prefs: Bool?
  var rightNow = false
  var enabled = true
  let onTap: () -> Void
  @ViewBuilder let destinationId: A
  @ViewBuilder let belowContent: U
  @ViewBuilder let right: R
  @Environment(\.palette) private var f

  init(
    image: String?, title: String, sub: String, fallback: String? = nil, prefs: Bool? = nil, rightNow: Bool = false, enabled: Bool = true, onTap: @escaping () -> Void, @ViewBuilder destinationId: () -> A = { EmptyView() },
    @ViewBuilder belowContent: () -> U = { EmptyView() }, @ViewBuilder right: () -> R = { EmptyView() }
  ) {
    self.image = image
    self.title = title
    self.sub = sub
    self.fallback = fallback
    self.prefs = prefs
    self.rightNow = rightNow
    self.enabled = enabled
    self.onTap = onTap
    self.destinationId = destinationId()
    self.belowContent = belowContent()
    self.right = right()
  }

  var body: some View {
    HStack(spacing: 6) {
      Pressing(scale: 0.98, enabled: enabled, picked: prefs == true, onTap: onTap) {
        HStack(spacing: 14) {
          ImageTile(image, r: 12, fallback: fallback) { destinationId }.frame(width: 112)
          VStack(alignment: .leading, spacing: 0) {
            Text(title).disp(16, line: 21, rightNow ? (f.dark ? Palette.ok : f.okText) : f.ink).lineLimit(2)
            if !sub.isEmpty { Text(sub).txt(13, line: 18, f.dim, monospacedDigits: true).lineLimit(2) }
            belowContent
          }
          .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
          if let prefs { CheckMark(on: prefs) }
        }
        .padding(.vertical, 6)
      }
      right
    }
    .frame(minHeight: 76)
  }
}

/// Large hero image that fades into the background at the bottom.
struct HeroImage: View {
  let url: String?
  var fallback: String?
  @Environment(\.palette) private var f
  var body: some View {
    let s: [Gradient.Stop] = f.dark ? [.init(color: .black, location: 0.42), .init(color: .clear, location: 0.97)] : [.init(color: .black, location: 0.34), .init(color: .clear, location: 0.78)]
    RemoteImage(url, fallback: fallback)
      .mask { LinearGradient(stops: s, startPoint: .top, endPoint: .bottom) }
      .overlay { LinearGradient(stops: [.init(color: Color(argb: 0x8008_0C14), location: 0), .init(color: Color(argb: 0x0008_0C14), location: 0.26)], startPoint: .top, endPoint: .bottom).allowsHitTesting(false) }
      .modifier(LightStatusBar())
  }
}

/// While the view sits below the clock and battery, both are light.
struct LightStatusBar: ViewModifier {
  @State private var id = UUID()
  @State private var isAtTop = false
  @State private var isOnScreen = false
  func body(content: Content) -> some View {
    content
      .onGeometryChange(for: Bool.self) { g in
        let r = g.frame(in: .global)
        return r.maxY > 36 && r.minY < 36
      } action: {
        isAtTop = $0
        router.setClockStyle(id, lightMode: isOnScreen && isAtTop)
      }
      .onAppear {
        isOnScreen = true
        router.setClockStyle(id, lightMode: isAtTop)
      }
      .onDisappear {
        isOnScreen = false
        router.setClockStyle(id, lightMode: false)
      }
  }
}

struct RemainingTime: View {
  let m: Media
  @Environment(\.palette) private var f
  var body: some View {
    HStack(spacing: 12) {
      ProgressLine(m.progress)
      Text("noch \(m.restMin) Min").txt(13, line: 18, f.dim, monospacedDigits: true)
    }
  }
}

/// Two columns, more on wide devices.
struct TileGrid<K: View>: View {
  let l: [Media]
  @ViewBuilder let tileView: (Media) -> K
  var body: some View {
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140, maximum: 260), spacing: 12, alignment: .top)], spacing: 20) { ForEach(l) { tileView($0) } }.padding(.horizontal, Metrics.edgeInset).padding(.bottom, 20)
  }
}
