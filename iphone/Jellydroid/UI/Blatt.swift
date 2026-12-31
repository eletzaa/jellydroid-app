import SwiftUI

/// Inhalt eines Blatts von unten. iOS legt die Ecken gleichmäßig neben die des Bildschirms.
struct Blattrahmen<F: View, I: View, U: View>: View {
  let title: String
  /// Zurück innerhalb des Blatts.
  var zurueck: (() -> Void)?
  /// Bei einem Wechsel rollt der Inhalt nach oben.
  var stelle: AnyHashable = 0
  /// Bleibt beim Rollen stehen.
  @ViewBuilder let fest: F
  @ViewBuilder let inhalt: I
  @ViewBuilder let fuss: U
  @Environment(\.farben) private var f
  @State private var hoehen = [0.0, 0.0, 0.0]

  init(_ title: String, zurueck: (() -> Void)? = nil, stelle: AnyHashable = 0, @ViewBuilder inhalt: () -> I, @ViewBuilder fuss: () -> U = { EmptyView() }, @ViewBuilder fest: () -> F = { EmptyView() }) {
    self.title = title
    self.zurueck = zurueck
    self.stelle = stelle
    self.fest = fest()
    self.inhalt = inhalt()
    self.fuss = fuss()
  }

  private static var schirm: CGSize { Fenster.szene?.screen.bounds.size ?? CGSize(width: 390, height: 844) }

  var body: some View {
    let r = Mass.ecke(Self.schirm) - 8, hoehe = min(Self.schirm.height * 0.8, max(120, hoehen.reduce(0, +)))
    VStack(spacing: 0) {
      VStack(spacing: 0) {
        kopf
        fest
      }
      .misst($hoehen, 0)
      ScrollView {
        inhalt.padding(EdgeInsets(top: 4, leading: 16, bottom: U.self == EmptyView.self ? 16 : 6, trailing: 16)).frame(maxWidth: .infinity).misst($hoehen, 1)
      }
      .scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively)
      .id([AnyHashable(title), stelle])
      if U.self != EmptyView.self { fuss.padding(EdgeInsets(top: 8, leading: 16, bottom: 16, trailing: 16)).misst($hoehen, 2) }
    }
    .ignoresSafeArea(.container, edges: .bottom)
    .environment(\.aufGlas, true)
    .environment(\.innen, max(Mass.kasten, r - 16))
    .foregroundStyle(f.ink)
    .listenebene()
    .presentationDetents([.height(hoehe - Fenster.unten)])
    .presentationDragIndicator(.visible)
    .modifier(AltesBlatt())
  }

  private var kopf: some View {
    HStack(spacing: 8) {
      if let zurueck { Rund("back", "Zurück", size: 40, onTap: zurueck) }
      Text(title).disp(22, .fett, line: 28, spacing: -0.02, f.ink).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
      Rund("close", "Schließen", size: 40, ic: 16) { wege.blatt = nil }
    }
    .padding(EdgeInsets(top: 17, leading: zurueck == nil ? 24 : 12, bottom: 4, trailing: 12))
  }
}

private struct AltesBlatt: ViewModifier {
  @Environment(\.farben) private var f
  func body(content: Content) -> some View {
    // Ab iOS 26 ist das Blatt von selbst aus Glas
    if #available(iOS 26.0, *) { content } else { content.presentationBackground(f.blatt).presentationCornerRadius(28) }
  }
}

private extension View {
  func misst(_ h: Binding<[Double]>, _ i: Int) -> some View { onGeometryChange(for: Double.self) { $0.size.height } action: { h.wrappedValue[i] = $0 } }
}

enum Fenster {
  static var szene: UIWindowScene? { UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first }
  static var wurzel: Wurzelrahmen? { szene?.windows.lazy.compactMap { $0.rootViewController as? Wurzelrahmen }.first }
  /// Höhe von Uhr und Dynamic Island.
  static var oben: Double { Double(szene?.windows.first?.safeAreaInsets.top ?? 0) }
  static var unten: Double { Double(szene?.windows.first?.safeAreaInsets.bottom ?? 0) }
  static var breite: Double { Double(szene?.screen.bounds.width ?? 390) }
}
