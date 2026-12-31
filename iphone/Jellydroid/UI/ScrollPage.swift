import SwiftUI

/// Base of every page: background color with a warm glow on the left.
struct PageBackground: View {
  @Environment(\.palette) private var f
  var body: some View {
    GeometryReader { g in
      let w = g.size.width, h = g.size.height, r = min(w, h) * 0.9
      f.bg.overlay {
        RadialGradient(stops: [.init(color: f.glow, location: 0), .init(color: f.glow.opacity(0), location: 0.8)], center: .center, startRadius: 0, endRadius: r)
          .frame(width: r * 2, height: r * 2).scaleEffect(x: 1, y: h * 0.46 / max(1, r)).position(x: 0, y: h * 0.22)
      }
      .clipped()
    }
    .ignoresSafeArea()
  }
}

/// Scrolling page with room for the bar at the bottom and a soft edge at the top.
struct ScrollPage<I: View>: View {
  /// Without [topInset] the content starts at the edge of the screen, below the clock.
  var topInset = true
  var narrow = false
  var onRefresh: (() async -> Void)?
  /// Shortly before the end of the page.
  var onReachEnd: (() -> Void)?
  @ViewBuilder let contentView: I
  @Environment(\.palette) private var f
  @Environment(\.tabNumber) private var serial
  @State private var t = 0.0
  @State private var scrollTarget = ScrollPosition(edge: .top)

  init(topInset: Bool = true, narrow: Bool = false, onRefresh: (() async -> Void)? = nil, onReachEnd: (() -> Void)? = nil, @ViewBuilder contentView: () -> I) {
    self.topInset = topInset
    self.narrow = narrow
    self.onRefresh = onRefresh
    self.onReachEnd = onReachEnd
    self.contentView = contentView()
  }

  var body: some View {
    rollRequest
      .overlay(alignment: .top) { Color.clear.frame(height: 44).background { EdgeBlur(t: t, tone: f.bg).ignoresSafeArea(edges: .top) }.allowsHitTesting(false) }
      .background { PageBackground() }
      .dropdownLayer()
      .foregroundStyle(f.ink)
      .toolbar(.hidden, for: .navigationBar)
  }

  private var rollRequest: some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 0) {
        contentView
        Color.clear.frame(height: 88)
      }
      .frame(maxWidth: narrow ? Metrics.narrow : .infinity).frame(maxWidth: .infinity)
    }
    .scrollPosition($scrollTarget)
    .scrollIndicators(.hidden)
    .scrollDismissesKeyboard(.interactively)
    .ignoresSafeArea(.container, edges: topInset ? [] : .top)
    .modifier(DragScale(performAction: onRefresh))
    .onScrollGeometryChange(for: Double.self) { g in let y = Double(g.contentOffset.y + g.contentInsets.top); return (min(1.0, max(0.0, y / 24)) * 20).rounded() / 20 } action: { _, n in t = n }
    .onScrollGeometryChange(for: Bool.self) { g in g.contentSize.height - g.visibleRect.maxY < 900 } action: { _, nearEnd in if nearEnd { onReachEnd?() } }
    .onChange(of: router.scrollToTop) { _, n in if n?.tabIndex == serial { withAnimation(Motion.smooth(0.4)) { scrollTarget.scrollTo(edge: .top) } } }
  }
}

private struct DragScale: ViewModifier {
  let performAction: (() async -> Void)?
  func body(content: Content) -> some View { if let performAction { content.refreshable { await performAction() } } else { content } }
}

private nonisolated struct TabKey: EnvironmentKey { static let defaultValue = 0 }
extension EnvironmentValues {
  var tabNumber: Int {
    get { self[TabKey.self] }
    set { self[TabKey.self] = newValue }
  }
}

/// Header of the four main pages.
struct PageHeader<A: View>: View {
  let title: String
  @ViewBuilder let actions: A
  @Environment(\.palette) private var f
  init(_ title: String, @ViewBuilder actions: () -> A = { EmptyView() }) {
    self.title = title
    self.actions = actions()
  }
  var body: some View {
    GlassGroup(gapWidth: 12) {
      HStack(spacing: 8) {
        Text(title).disp(32, .boldWeight, line: 38, spacing: -0.028, f.ink).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
        actions
      }
      .frame(height: 48)
    }
    .padding(EdgeInsets(top: 8, leading: 20, bottom: 12, trailing: 14))
  }
}

/// Header of a subpage with a back button.
struct SubpageHeader<R: View>: View {
  let title: String
  @ViewBuilder let right: R
  @Environment(\.palette) private var f
  @Environment(\.dismiss) private var goBack
  init(_ title: String, @ViewBuilder right: () -> R = { EmptyView() }) {
    self.title = title
    self.right = right()
  }
  var body: some View {
    GlassGroup(gapWidth: 14) {
      HStack(spacing: 10) {
        RoundButton("back", "Zurück", ic: 20) { goBack() }
        Text(title).disp(22, .boldWeight, line: 28, spacing: -0.02, f.ink).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
        right
      }
    }
    .padding(EdgeInsets(top: 6, leading: 14, bottom: 18, trailing: 14))
  }
}

struct TitleRow: View {
  let title: String
  var onTap: (() -> Void)?
  @Environment(\.palette) private var f
  var body: some View {
    if let onTap { Pressing(scale: 0.98, onTap: onTap) { rowView } } else { rowView.accessibilityAddTraits(.isHeader) }
  }
  private var rowView: some View {
    HStack(spacing: 6) {
      Text(title).disp(20, .boldWeight, line: 26, spacing: -0.015, f.ink).lineLimit(1)
      if onTap != nil { Ic("chevR", size: 14).foregroundStyle(f.a(0.5)) }
      Spacer(minLength: 0)
    }
    .padding(EdgeInsets(top: 0, leading: Metrics.edgeInset, bottom: 10, trailing: Metrics.edgeInset))
  }
}

/// Horizontal row with a heading. The last tile is cut off.
struct MediaRow<I: View>: View {
  var title = ""
  var onTap: (() -> Void)?
  var gap = Metrics.gapSize
  var bottomInset = 26.0
  @ViewBuilder let contentView: I

  init(_ title: String = "", onTap: (() -> Void)? = nil, gap: Double = Metrics.gapSize, bottomInset: Double = 26, @ViewBuilder contentView: () -> I) {
    self.title = title
    self.onTap = onTap
    self.gap = gap
    self.bottomInset = bottomInset
    self.contentView = contentView()
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if !title.isEmpty { TitleRow(title: title, onTap: onTap) }
      ScrollView(.horizontal) { LazyHStack(alignment: .top, spacing: gap) { contentView }.padding(.horizontal, Metrics.edgeInset) }.scrollIndicators(.hidden).scrollClipDisabled()
    }
    .padding(.bottom, bottomInset)
  }
}
