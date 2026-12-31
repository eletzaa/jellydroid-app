import SwiftUI

/// Content of a bottom sheet. iOS keeps its corners concentric with those of the screen.
struct SheetFrame<F: View, I: View, U: View>: View {
  let title: String
  /// Back within the sheet.
  var goBack: (() -> Void)?
  /// When this changes, the content scrolls to the top.
  var scrollTarget: AnyHashable = 0
  /// Stays in place while scrolling.
  @ViewBuilder let pinned: F
  @ViewBuilder let contentView: I
  @ViewBuilder let footer: U
  @Environment(\.palette) private var f
  @State private var heightList = [0.0, 0.0, 0.0]

  init(_ title: String, goBack: (() -> Void)? = nil, scrollTarget: AnyHashable = 0, @ViewBuilder contentView: () -> I, @ViewBuilder footer: () -> U = { EmptyView() }, @ViewBuilder pinned: () -> F = { EmptyView() }) {
    self.title = title
    self.goBack = goBack
    self.scrollTarget = scrollTarget
    self.pinned = pinned()
    self.contentView = contentView()
    self.footer = footer()
  }

  private static var screenSize: CGSize { AppWindow.activeScene?.screen.bounds.size ?? CGSize(width: 390, height: 844) }

  var body: some View {
    let r = Metrics.cornerInset(Self.screenSize) - 8, heightValue = min(Self.screenSize.height * 0.8, max(120, heightList.reduce(0, +)))
    VStack(spacing: 0) {
      VStack(spacing: 0) {
        head
        pinned
      }
      .measureHeight($heightList, 0)
      ScrollView {
        contentView.padding(EdgeInsets(top: 4, leading: 16, bottom: U.self == EmptyView.self ? 16 : 6, trailing: 16)).frame(maxWidth: .infinity).measureHeight($heightList, 1)
      }
      .scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively)
      .id([AnyHashable(title), scrollTarget])
      if U.self != EmptyView.self { footer.padding(EdgeInsets(top: 8, leading: 16, bottom: 16, trailing: 16)).measureHeight($heightList, 2) }
    }
    .ignoresSafeArea(.container, edges: .bottom)
    .environment(\.onGlass, true)
    .environment(\.innerRadius, max(Metrics.boxRadius, r - 16))
    .foregroundStyle(f.ink)
    .dropdownLayer()
    .presentationDetents([.height(heightValue - AppWindow.bottomInset)])
    .presentationDragIndicator(.visible)
    .modifier(LegacySheet())
  }

  private var head: some View {
    HStack(spacing: 8) {
      if let goBack { RoundButton("back", "Zurück", size: 40, onTap: goBack) }
      Text(title).disp(22, .boldWeight, line: 28, spacing: -0.02, f.ink).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
      RoundButton("close", "Schließen", size: 40, ic: 16) { router.sheetItem = nil }
    }
    .padding(EdgeInsets(top: 17, leading: goBack == nil ? 24 : 12, bottom: 4, trailing: 12))
  }
}

private struct LegacySheet: ViewModifier {
  @Environment(\.palette) private var f
  func body(content: Content) -> some View {
    // From iOS 26 on the sheet is glass by itself
    if #available(iOS 26.0, *) { content } else { content.presentationBackground(f.sheetItem).presentationCornerRadius(28) }
  }
}

private extension View {
  func measureHeight(_ h: Binding<[Double]>, _ i: Int) -> some View { onGeometryChange(for: Double.self) { $0.size.height } action: { h.wrappedValue[i] = $0 } }
}

enum AppWindow {
  static var activeScene: UIWindowScene? { UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first }
  static var rootController: RootController? { activeScene?.windows.lazy.compactMap { $0.rootViewController as? RootController }.first }
  /// Height of the clock and Dynamic Island.
  static var topInset: Double { Double(activeScene?.windows.first?.safeAreaInsets.top ?? 0) }
  static var bottomInset: Double { Double(activeScene?.windows.first?.safeAreaInsets.bottom ?? 0) }
  static var availableWidth: Double { Double(activeScene?.screen.bounds.width ?? 390) }
}
