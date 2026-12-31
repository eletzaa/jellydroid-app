import SwiftUI

/// Aufklappliste, die aus ihrem Auslöser wächst. Gezeichnet wird sie von der nächsten Listenebene darüber.
struct Liste<I: View>: View {
  let options: [String]
  let current: Int
  var links = false
  let onPick: (Int) -> Void
  @ViewBuilder let ausloeser: (_ offen: Bool, _ um: @escaping () -> Void) -> I
  @Environment(\.listenebene) private var ebene
  @State private var id = UUID()
  @State private var ort = CGRect.zero

  var body: some View {
    ausloeser(ebene?.offen?.id == id) {
      UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
      withAnimation(Zeit.ruhig ? nil : Zeit.kurz) { ebene?.offen = ebene?.offen == nil ? .init(id: id, options: options, current: current, links: links, ort: ort, onPick: onPick) : nil }
    }
    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { ort = $0 }
  }
}

@Observable
final class Listenebene {
  struct Offen: Identifiable {
    let id: UUID, options: [String], current: Int, links: Bool, ort: CGRect, onPick: (Int) -> Void
  }
  var offen: Offen?
  func zu() { withAnimation(Zeit.ruhig ? nil : Zeit.weich(0.15)) { offen = nil } }
}

private nonisolated struct EbenenSchluessel: EnvironmentKey { static let defaultValue: Listenebene? = nil }
extension EnvironmentValues {
  var listenebene: Listenebene? {
    get { self[EbenenSchluessel.self] }
    set { self[EbenenSchluessel.self] = newValue }
  }
}

extension View {
  /// Zeichnet Aufklapplisten über dem Inhalt dieser Ansicht.
  func listenebene() -> some View { modifier(Ebene()) }
}

private struct Ebene: ViewModifier {
  @State private var ebene = Listenebene()

  func body(content: Content) -> some View {
    content.environment(\.listenebene, ebene).overlay {
      GeometryReader { g in
        ZStack {
          if let o = ebene.offen {
            Color.clear.contentShape(Rectangle()).ignoresSafeArea().onTapGesture { ebene.zu() }.accessibilityHidden(true)
            Klappe(o: o, platz: g.size, rand: g.safeAreaInsets, null: g.frame(in: .global).origin) { i in
              ebene.zu()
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

private struct Klappe: View {
  let o: Listenebene.Offen
  let platz: CGSize, rand: EdgeInsets, null: CGPoint
  let zu: (Int?) -> Void
  @Environment(\.farben) private var f

  var body: some View {
    let r = o.ort.offsetBy(dx: -null.x, dy: -null.y), soll = Double(o.options.count) * Mass.tipp + 16
    let unten = platz.height - r.maxY - max(0, 12 - rand.bottom) - 4, oben = r.minY - max(0, 12 - rand.top) - 4
    let hoch = soll > unten && oben > unten, h = max(110, min(soll, hoch ? oben : unten))
    ScrollViewReader { p in
      ScrollView {
        VStack(spacing: 0) {
          ForEach(Array(o.options.enumerated()), id: \.offset) { i, t in
            Druck(label: t, scale: 0.98, gewaehlt: i == o.current, onTap: {
              Haptik.wahl()
              zu(i)
            }) {
              Text(t).txt(15, line: 20, i == o.current ? Farben.okInk : f.ink).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).frame(height: Mass.tipp)
                .background { RoundedRectangle(cornerRadius: 18, style: .continuous).fill(i == o.current ? Farben.ok : .clear) }
            }
            .id(i)
          }
        }
      }
      .scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize)
      .onAppear { if soll > h { p.scrollTo(o.current, anchor: .center) } }
    }
    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    .padding(8)
    .frame(width: breite, height: h)
    .glas(26, dunkel: f.dark, art: .leiste)
    .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: UnitPoint(x: o.links ? 0 : 1, y: hoch ? 1 : 0))))
    .accessibilityAction(.escape) { zu(nil) }
    .padding(o.links ? .leading : .trailing, o.links ? r.minX : platz.width - r.maxX + 8)
    .padding(hoch ? .bottom : .top, hoch ? platz.height - r.minY + 4 : r.maxY + 4)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: hoch ? (o.links ? .bottomLeading : .bottomTrailing) : (o.links ? .topLeading : .topTrailing))
  }

  private var breite: Double {
    let s = UIFontMetrics.default.scaledFont(for: UIFont(name: Schrift.text.rawValue, size: 15) ?? .systemFont(ofSize: 15), maximumPointSize: 19)
    let w = o.options.map { ($0 as NSString).size(withAttributes: [.font: s]).width }.max() ?? 0
    return min(320, max(210, w.rounded(.up) + 52))
  }
}
