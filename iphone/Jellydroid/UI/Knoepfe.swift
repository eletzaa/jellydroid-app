import SwiftUI

/// Textknopf: Kapsel mit eigenem Kreis fürs Symbol, überall 4 Abstand.
struct Knopf: View {
  let text: String
  var icon: String?
  var primary = false
  var wide = false
  var h = 48.0
  /// Auf Bildern: immer dunkles Glas mit weißer Schrift.
  var bild = false
  var busy = false
  var an = true
  let onTap: () -> Void
  @Environment(\.farben) private var f

  init(_ text: String, icon: String? = nil, primary: Bool = false, wide: Bool = false, h: Double = 48, bild: Bool = false, busy: Bool = false, an: Bool = true, onTap: @escaping () -> Void) {
    self.text = text
    self.icon = icon
    self.primary = primary
    self.wide = wide
    self.h = h
    self.bild = bild
    self.busy = busy
    self.an = an
    self.onTap = onTap
  }

  var body: some View {
    let fg = primary ? f.inv : bild ? .white : f.ink, slot = h - 8, klein = h <= 40, kreis = icon != nil || busy
    Glasknopf(label: text, farbe: primary ? f.ink : nil, dunkel: bild || f.dark, an: an || busy, onTap: tippe) {
      HStack(spacing: 10) {
        if kreis {
          ZStack {
            if busy {
              Dreher(size: klein ? 14 : 18, farbe: fg).transition(.opacity)
            } else if let icon {
              Ic(icon, size: klein ? 16 : 20).id(icon).transition(.opacity)
            }
          }
          .frame(width: slot, height: slot)
          .background(fg.opacity(0.13), in: Circle())
          .animation(Zeit.kurz, value: busy)
          .animation(Zeit.kurz, value: icon)
        }
        Text(text).disp(klein ? 14 : 16, line: 20).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.85)
          .frame(maxWidth: wide ? .infinity : nil)
          .padding(.trailing, wide && kreis ? slot * 0.7 : 0)
      }
      .foregroundStyle(fg)
      .padding(.leading, kreis ? 4 : klein ? 16 : 22)
      .padding(.trailing, klein ? 16 : 22)
      .frame(minHeight: h)
    }
    .padding(.vertical, max(0, (Mass.tipp - h) / 2))
  }

  private func tippe() {
    if busy { return }
    Haptik.wahl()
    onTap()
  }
}

/// Runder Symbolknopf.
struct Rund: View {
  let icon: String
  let label: String
  var size = 44.0
  var ic: Double?
  /// Aktiv = grün. [bild] auf Bildern, [leer] ohne Fläche, [hell] = großer weißer Abspielknopf.
  var on = false
  var bild = false
  var leer = false
  var hell = false
  var an = true
  let onTap: () -> Void
  var onLong: (() -> Void)?
  var gehalten: ((Bool) -> Void)?
  @Environment(\.farben) private var f

  init(
    _ icon: String, _ label: String, size: Double = 44, ic: Double? = nil, on: Bool = false, bild: Bool = false, leer: Bool = false, hell: Bool = false, an: Bool = true, onTap: @escaping () -> Void,
    onLong: (() -> Void)? = nil, gehalten: ((Bool) -> Void)? = nil
  ) {
    self.icon = icon
    self.label = label
    self.size = size
    self.ic = ic
    self.on = on
    self.bild = bild
    self.leer = leer
    self.hell = hell
    self.an = an
    self.onTap = onTap
    self.onLong = onLong
    self.gehalten = gehalten
  }

  var body: some View {
    Group {
      if leer {
        Druck(label: label, an: an, licht: true, onTap: tippe, onLong: onLong, gehalten: gehalten) { symbol }
      } else {
        Glasknopf(label: label, farbe: on ? Farben.ok : hell ? .white : nil, dunkel: bild || f.dark, an: an, gewaehlt: on, onTap: tippe, onLong: onLong, gehalten: gehalten) { symbol }
      }
    }
    .frame(width: max(size, Mass.tipp), height: max(size, Mass.tipp))
  }

  private var symbol: some View {
    let g = ic ?? (size <= 40 ? 18 : size >= 70 ? 34 : size >= 50 ? 24 : 21)
    return ZStack { Ic(icon, size: g).id(icon).transition(.opacity.combined(with: .scale(scale: 0.8))) }
      .foregroundStyle(on || hell ? Farben.okInk : bild ? .white : f.ink)
      .frame(width: size, height: size)
      .animation(Zeit.kurz, value: icon)
  }

  private func tippe() {
    Haptik.wahl()
    onTap()
  }
}

struct Chip: View {
  let text: String
  let sel: Bool
  let onTap: () -> Void
  @Environment(\.farben) private var f

  var body: some View {
    Glasknopf(label: text, farbe: sel ? Farben.ok : nil, gewaehlt: sel, onTap: {
      Haptik.wahl()
      onTap()
    }) {
      Text(text).disp(15, .mittel, line: 20, sel ? Farben.okInk : f.ink).lineLimit(1).padding(.horizontal, 16).frame(height: 36)
    }
    .padding(.vertical, 6)
  }
}

/// Waagerechte Auswahl. Der gewählte Chip rückt ins Bild.
struct Chips: View {
  let names: [String]
  let current: Int
  var pad = EdgeInsets(top: 0, leading: Mass.rand, bottom: 12, trailing: Mass.rand)
  let onPick: (Int) -> Void

  var body: some View {
    ScrollViewReader { p in
      ScrollView(.horizontal) {
        GlasGruppe(abstand: 8) {
          HStack(spacing: 8) {
            ForEach(Array(names.enumerated()), id: \.offset) { i, n in Chip(text: n, sel: i == current) { onPick(i) }.id(i) }
          }
        }
        .padding(pad)
      }
      .scrollIndicators(.hidden)
      .scrollClipDisabled()
      .onChange(of: current) { _, i in withAnimation(Zeit.ruhig ? nil : Zeit.kurz) { p.scrollTo(i, anchor: .center) } }
      .onAppear { if current > 0 { p.scrollTo(current, anchor: .center) } }
    }
  }
}

/// Taste einer Zeichentastatur: ein Zeichen oder ein Symbol.
struct Zeichentaste: View {
  var text: String?
  let label: String
  var icon = "back"
  var h = 58.0
  let onTap: () -> Void
  @Environment(\.farben) private var f

  var body: some View {
    Glasknopf(label: label, onTap: onTap) {
      Group { if let text { Text(text).disp(22, line: 28).dynamicTypeSize(.large) } else { Ic(icon, size: 18) } }.foregroundStyle(f.ink).frame(maxWidth: .infinity).frame(height: h)
    }
  }
}

/// Zwei Hälften mit gleitender Markierung, der Umschalter von iOS.
struct Umschalter: View {
  let names: [String]
  let current: Int
  let onPick: (Int) -> Void

  var body: some View { Wahlleiste(names: names, current: current, onPick: onPick).frame(height: 44).padding(.vertical, 2) }

  private struct Wahlleiste: UIViewRepresentable {
    let names: [String], current: Int, onPick: (Int) -> Void

    final class Merker {
      var onPick: ((Int) -> Void)?
    }
    func makeCoordinator() -> Merker { Merker() }

    func makeUIView(context: Context) -> UISegmentedControl {
      let c = UISegmentedControl(items: names), m = context.coordinator
      c.setTitleTextAttributes([.font: UIFont(name: Schrift.displayMittel.rawValue, size: 15) ?? .systemFont(ofSize: 15, weight: .medium)], for: .normal)
      c.addAction(UIAction { [weak c] _ in m.onPick?(c?.selectedSegmentIndex ?? 0) }, for: .valueChanged)
      return c
    }
    func updateUIView(_ c: UISegmentedControl, context: Context) {
      context.coordinator.onPick = onPick
      if c.selectedSegmentIndex != current { c.selectedSegmentIndex = current }
    }
    func sizeThatFits(_ p: ProposedViewSize, uiView: UISegmentedControl, context: Context) -> CGSize? { p.replacingUnspecifiedDimensions(by: CGSize(width: 300, height: 44)) }
  }
}

/// Sieht aus wie ein Suchfeld und öffnet die Suche.
struct Suchknopf: View {
  let text: String
  let onTap: () -> Void
  @Environment(\.farben) private var f

  var body: some View {
    Glasknopf(label: "Suchen", onTap: {
      Haptik.wahl()
      onTap()
    }) {
      HStack(spacing: 12) {
        Ic("search", size: 20)
        Text(text).disp(16, .mittel, line: 21)
        Spacer(minLength: 0)
      }
      .foregroundStyle(f.ink).padding(.horizontal, 18).frame(height: 48)
    }
  }
}
