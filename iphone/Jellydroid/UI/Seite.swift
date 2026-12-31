import SwiftUI

/// Grund jeder Seite: Hintergrundfarbe mit warmem Schein links.
struct Grund: View {
  @Environment(\.farben) private var f
  var body: some View {
    GeometryReader { g in
      let w = g.size.width, h = g.size.height, r = min(w, h) * 0.9
      f.bg.overlay {
        RadialGradient(stops: [.init(color: f.schein, location: 0), .init(color: f.schein.opacity(0), location: 0.8)], center: .center, startRadius: 0, endRadius: r)
          .frame(width: r * 2, height: r * 2).scaleEffect(x: 1, y: h * 0.46 / max(1, r)).position(x: 0, y: h * 0.22)
      }
      .clipped()
    }
    .ignoresSafeArea()
  }
}

/// Rollende Seite mit Platz für die Leiste unten und weichem Rand oben.
struct Seite<I: View>: View {
  /// Ohne [oben] beginnt der Inhalt am Bildschirmrand, unter der Uhr.
  var oben = true
  var schmal = false
  var onRefresh: (() async -> Void)?
  /// Kurz vor dem Ende der Seite.
  var onEnde: (() -> Void)?
  @ViewBuilder let inhalt: I
  @Environment(\.farben) private var f
  @Environment(\.reiterNr) private var nr
  @State private var t = 0.0
  @State private var stelle = ScrollPosition(edge: .top)

  init(oben: Bool = true, schmal: Bool = false, onRefresh: (() async -> Void)? = nil, onEnde: (() -> Void)? = nil, @ViewBuilder inhalt: () -> I) {
    self.oben = oben
    self.schmal = schmal
    self.onRefresh = onRefresh
    self.onEnde = onEnde
    self.inhalt = inhalt()
  }

  var body: some View {
    rolle
      .overlay(alignment: .top) { Color.clear.frame(height: 44).background { Randblur(t: t, farbe: f.bg).ignoresSafeArea(edges: .top) }.allowsHitTesting(false) }
      .background { Grund() }
      .listenebene()
      .foregroundStyle(f.ink)
      .toolbar(.hidden, for: .navigationBar)
  }

  private var rolle: some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 0) {
        inhalt
        Color.clear.frame(height: 88)
      }
      .frame(maxWidth: schmal ? Mass.schmal : .infinity).frame(maxWidth: .infinity)
    }
    .scrollPosition($stelle)
    .scrollIndicators(.hidden)
    .scrollDismissesKeyboard(.interactively)
    .ignoresSafeArea(.container, edges: oben ? [] : .top)
    .modifier(Zug(tu: onRefresh))
    .onScrollGeometryChange(for: Double.self) { g in let y = Double(g.contentOffset.y + g.contentInsets.top); return (min(1.0, max(0.0, y / 24)) * 20).rounded() / 20 } action: { _, n in t = n }
    .onScrollGeometryChange(for: Bool.self) { g in g.contentSize.height - g.visibleRect.maxY < 900 } action: { _, nah in if nah { onEnde?() } }
    .onChange(of: wege.nachOben) { _, n in if n?.reiter == nr { withAnimation(Zeit.weich(0.4)) { stelle.scrollTo(edge: .top) } } }
  }
}

private struct Zug: ViewModifier {
  let tu: (() async -> Void)?
  func body(content: Content) -> some View { if let tu { content.refreshable { await tu() } } else { content } }
}

private nonisolated struct ReiterSchluessel: EnvironmentKey { static let defaultValue = 0 }
extension EnvironmentValues {
  var reiterNr: Int {
    get { self[ReiterSchluessel.self] }
    set { self[ReiterSchluessel.self] = newValue }
  }
}

/// Kopf der vier Hauptseiten.
struct Kopf<A: View>: View {
  let title: String
  @ViewBuilder let actions: A
  @Environment(\.farben) private var f
  init(_ title: String, @ViewBuilder actions: () -> A = { EmptyView() }) {
    self.title = title
    self.actions = actions()
  }
  var body: some View {
    GlasGruppe(abstand: 12) {
      HStack(spacing: 8) {
        Text(title).disp(32, .fett, line: 38, spacing: -0.028, f.ink).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
        actions
      }
      .frame(height: 48)
    }
    .padding(EdgeInsets(top: 8, leading: 20, bottom: 12, trailing: 14))
  }
}

/// Kopf einer Unterseite mit Zurück.
struct Unterkopf<R: View>: View {
  let title: String
  @ViewBuilder let right: R
  @Environment(\.farben) private var f
  @Environment(\.dismiss) private var zurueck
  init(_ title: String, @ViewBuilder right: () -> R = { EmptyView() }) {
    self.title = title
    self.right = right()
  }
  var body: some View {
    GlasGruppe(abstand: 14) {
      HStack(spacing: 10) {
        Rund("back", "Zurück", ic: 20) { zurueck() }
        Text(title).disp(22, .fett, line: 28, spacing: -0.02, f.ink).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
        right
      }
    }
    .padding(EdgeInsets(top: 6, leading: 14, bottom: 18, trailing: 14))
  }
}

struct Titelzeile: View {
  let title: String
  var onTap: (() -> Void)?
  @Environment(\.farben) private var f
  var body: some View {
    if let onTap { Druck(scale: 0.98, onTap: onTap) { zeile } } else { zeile.accessibilityAddTraits(.isHeader) }
  }
  private var zeile: some View {
    HStack(spacing: 6) {
      Text(title).disp(20, .fett, line: 26, spacing: -0.015, f.ink).lineLimit(1)
      if onTap != nil { Ic("chevR", size: 14).foregroundStyle(f.a(0.5)) }
      Spacer(minLength: 0)
    }
    .padding(EdgeInsets(top: 0, leading: Mass.rand, bottom: 10, trailing: Mass.rand))
  }
}

/// Waagerechte Reihe mit Überschrift. Die letzte Kachel ist angeschnitten.
struct Reihe<I: View>: View {
  var title = ""
  var onTap: (() -> Void)?
  var gap = Mass.luecke
  var unten = 26.0
  @ViewBuilder let inhalt: I

  init(_ title: String = "", onTap: (() -> Void)? = nil, gap: Double = Mass.luecke, unten: Double = 26, @ViewBuilder inhalt: () -> I) {
    self.title = title
    self.onTap = onTap
    self.gap = gap
    self.unten = unten
    self.inhalt = inhalt()
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if !title.isEmpty { Titelzeile(title: title, onTap: onTap) }
      ScrollView(.horizontal) { LazyHStack(alignment: .top, spacing: gap) { inhalt }.padding(.horizontal, Mass.rand) }.scrollIndicators(.hidden).scrollClipDisabled()
    }
    .padding(.bottom, unten)
  }
}
