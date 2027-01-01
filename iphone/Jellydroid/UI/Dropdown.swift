import SwiftUI

/// Dropdown that grows out of its trigger. The next dropdown layer above draws it.
struct DropdownList<I: View>: View {
  let options: [String]
  let current: Int
  var leftSide = false
  let onPick: (Int) -> Void
  @ViewBuilder let triggerView: (_ isOpen: Bool, _ toggleOpen: @escaping () -> Void) -> I
  @Environment(\.dropdownLayer) private var dropdownHost
  @State private var id = UUID()
  @State private var anchorFrame = CGRect.zero

  var body: some View {
    triggerView(dropdownHost?.openList?.id == id) {
      UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
      withAnimation(Motion.reducedMotion ? nil : Motion.quickFade) { dropdownHost?.openList = dropdownHost?.openList == nil ? .init(id: id, options: options, current: current, leftSide: leftSide, anchorFrame: anchorFrame, onPick: onPick) : nil }
    }
    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { anchorFrame = $0 }
  }
}

@Observable
final class DropdownLayer {
  struct OpenList: Identifiable {
    let id: UUID, options: [String], current: Int, leftSide: Bool, anchorFrame: CGRect, onPick: (Int) -> Void
  }
  var openList: OpenList?
  func dismissList() { withAnimation(Motion.reducedMotion ? nil : Motion.smooth(0.15)) { openList = nil } }
}

private nonisolated struct LayerKey: EnvironmentKey { static let defaultValue: DropdownLayer? = nil }
extension EnvironmentValues {
  var dropdownLayer: DropdownLayer? {
    get { self[LayerKey.self] }
    set { self[LayerKey.self] = newValue }
  }
}

extension View {
  /// Draws dropdowns above the content of this view.
  func dropdownLayer() -> some View { modifier(DropdownLayerModifier()) }
}

private struct DropdownLayerModifier: ViewModifier {
  @State private var dropdownHost = DropdownLayer()

  func body(content: Content) -> some View {
    content.environment(\.dropdownLayer, dropdownHost).overlay {
      GeometryReader { g in
        ZStack {
          if let o = dropdownHost.openList {
            Color.clear.contentShape(Rectangle()).ignoresSafeArea().onTapGesture { dropdownHost.dismissList() }.accessibilityHidden(true)
            DropdownPanel(o: o, availableSize: g.size, edgeInset: g.safeAreaInsets, containerOrigin: g.frame(in: .global).origin) { i in
              dropdownHost.dismissList()
              if let i { o.onPick(i) }
            }
            .id(o.id)
          }
        }
        .frame(width: g.size.width, height: g.size.height)
      }
    }
  }
}

private struct DropdownPanel: View {
  let o: DropdownLayer.OpenList
  let availableSize: CGSize, edgeInset: EdgeInsets, containerOrigin: CGPoint
  let dismissList: (Int?) -> Void
  @Environment(\.palette) private var f

  var body: some View {
    let r = o.anchorFrame.offsetBy(dx: -containerOrigin.x, dy: -containerOrigin.y), desiredHeight = Double(o.options.count) * Metrics.tapTarget + 16
    let bottomInset = availableSize.height - r.maxY - max(0, 12 - edgeInset.bottom) - 4, topInset = r.minY - max(0, 12 - edgeInset.top) - 4
    let reversedOrder = desiredHeight > bottomInset && topInset > bottomInset, h = max(110, min(desiredHeight, reversedOrder ? topInset : bottomInset))
    ScrollViewReader { p in
      ScrollView {
        VStack(spacing: 0) {
          ForEach(Array(o.options.enumerated()), id: \.offset) { i, t in
            Pressing(label: t, scale: 0.98, picked: i == o.current, onTap: {
              Haptics.selection()
              dismissList(i)
            }) {
              Text(t).txt(15, line: 20, i == o.current ? Palette.okInk : f.ink).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).frame(height: Metrics.tapTarget)
                .background { RoundedRectangle(cornerRadius: 18, style: .continuous).fill(i == o.current ? Palette.ok : .clear) }
            }
            .id(i)
          }
        }
      }
      .scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize)
      .onAppear { if desiredHeight > h { p.scrollTo(o.current, anchor: .center) } }
    }
    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    .padding(8)
    .frame(width: availableWidth, height: h)
    .glassSurface(26, darkGlass: f.dark, mediaKind: .bottomBar)
    .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: UnitPoint(x: o.leftSide ? 0 : 1, y: reversedOrder ? 1 : 0))))
    .accessibilityAction(.escape) { dismissList(nil) }
    .padding(o.leftSide ? .leading : .trailing, o.leftSide ? r.minX : availableSize.width - r.maxX + 8)
    .padding(reversedOrder ? .bottom : .top, reversedOrder ? availableSize.height - r.minY + 4 : r.maxY + 4)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: reversedOrder ? (o.leftSide ? .bottomLeading : .bottomTrailing) : (o.leftSide ? .topLeading : .topTrailing))
  }

  private var availableWidth: Double {
    let s = UIFontMetrics.default.scaledFont(for: UIFont(name: AppFont.text.rawValue, size: 15) ?? .systemFont(ofSize: 15), maximumPointSize: 19)
    let w = o.options.map { ($0 as NSString).size(withAttributes: [.font: s]).width }.max() ?? 0
    return min(320, max(210, w.rounded(.up) + 52))
  }
}
