import SwiftUI

/// Kasten mit Zeilen, Radius 26. In einem Blatt folgt er dessen Ecken.
struct Kasten<I: View>: View {
  var title: String?
  var pad = EdgeInsets(top: 0, leading: Mass.rand, bottom: 26, trailing: Mass.rand)
  @ViewBuilder let inhalt: I
  @Environment(\.farben) private var f
  @Environment(\.innen) private var r

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      if let title { Text(title).disp(17, line: 22, f.ink).accessibilityAddTraits(.isHeader) }
      VStack(spacing: 0) { Getrennt { inhalt } }
        .background { RoundedRectangle(cornerRadius: r, style: .continuous).fill(f.a(0.07)).strokeBorder(f.a(0.08), lineWidth: 1) }
    }
    .padding(pad)
  }
}

/// Setzt eine Linie zwischen die Zeilen.
private struct Getrennt<I: View>: View {
  @ViewBuilder let inhalt: I
  @Environment(\.farben) private var f
  var body: some View {
    Group(subviews: inhalt) { l in
      ForEach(l) { z in
        if z.id != l.first?.id { Rectangle().fill(f.a(0.08)).frame(height: 1).padding(.horizontal, 18) }
        z
      }
    }
  }
}

extension EdgeInsets {
  static let null = EdgeInsets()
  static func unten(_ n: Double) -> EdgeInsets { EdgeInsets(top: 0, leading: 0, bottom: n, trailing: 0) }
}

struct Zeile<R: View>: View {
  let text: String
  var value: String?
  var icon: String?
  var pfeil = true
  var onTap: (() -> Void)?
  @ViewBuilder let right: R
  @Environment(\.farben) private var f

  init(_ text: String, value: String? = nil, icon: String? = nil, pfeil: Bool = true, onTap: (() -> Void)? = nil, @ViewBuilder right: () -> R) {
    self.text = text
    self.value = value
    self.icon = icon
    self.pfeil = pfeil
    self.onTap = onTap
    self.right = right()
  }

  var body: some View {
    if let onTap { Druck(scale: 0.985, onTap: onTap) { zeile } } else { zeile.accessibilityElement(children: .combine) }
  }

  private var zeile: some View {
    HStack(spacing: 12) {
      if let icon { Ic(icon).foregroundStyle(f.dim) }
      Text(text).txt(16, line: 21, f.ink).frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
      if let value { Hoechstens(w: 190) { Text(value).txt(15, line: 20, f.dim, ziffern: true).lineLimit(1) }.layoutPriority(1) }
      right
      if R.self == EmptyView.self, pfeil, onTap != nil { Ic("chevR", size: 14).foregroundStyle(f.a(0.5)) }
    }
    .padding(.horizontal, 18).padding(.vertical, 3).frame(minHeight: Mass.zeile)
  }
}

extension Zeile where R == EmptyView {
  init(_ text: String, value: String? = nil, icon: String? = nil, pfeil: Bool = true, onTap: (() -> Void)? = nil) { self.init(text, value: value, icon: icon, pfeil: pfeil, onTap: onTap) { EmptyView() } }
}

struct Schalter: View {
  let text: String
  let on: Bool
  var icon: String?
  let onChange: (Bool) -> Void
  @Environment(\.farben) private var f

  init(_ text: String, _ on: Bool, icon: String? = nil, onChange: @escaping (Bool) -> Void) {
    self.text = text
    self.on = on
    self.icon = icon
    self.onChange = onChange
  }

  var body: some View {
    Zeile(text, icon: icon, onTap: { setze(!on) }) {
      Toggle("", isOn: Binding { on } set: { setze($0) }).labelsHidden().tint(Farben.schalter)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(text)
    .accessibilityValue(on ? "Ein" : "Aus")
    .accessibilityAddTraits(.isToggle)
    .accessibilityAction { setze(!on) }
  }

  private func setze(_ v: Bool) {
    Haptik.wahl()
    onChange(v)
  }
}

/// Zeile mit Wertpille. Die Liste legt sich über den Inhalt, die Auswahl ist grün.
struct Auswahl: View {
  let text: String
  let options: [String]
  let current: Int
  let onPick: (Int) -> Void

  init(_ text: String, _ options: [String], _ current: Int, onPick: @escaping (Int) -> Void) {
    self.text = text
    self.options = options
    self.current = current
    self.onPick = onPick
  }

  var body: some View {
    let i = min(max(0, current), max(0, options.count - 1))
    Liste(options: options, current: i, onPick: onPick) { offen, um in
      Zeile(text, onTap: options.isEmpty ? nil : um) {
        Hoechstens(w: 220) { Klappknopf(text: options.isEmpty ? "Keine" : options[i], offen: offen, h: 36, groesse: 14, dicke: .mittel, links: 14, abstand: 8, an: !options.isEmpty, onTap: um) }
          .layoutPriority(1)
      }
    }
  }
}

/// So breit wie der Inhalt, aber nie breiter als [w].
struct Hoechstens: Layout {
  let w: Double
  private func platz(_ p: ProposedViewSize) -> ProposedViewSize { ProposedViewSize(width: min(p.width ?? w, w), height: p.height) }
  func sizeThatFits(proposal p: ProposedViewSize, subviews s: Subviews, cache: inout ()) -> CGSize { s.first?.sizeThatFits(platz(p)) ?? .zero }
  func placeSubviews(in r: CGRect, proposal p: ProposedViewSize, subviews s: Subviews, cache: inout ()) { s.first?.place(at: r.origin, proposal: ProposedViewSize(r.size)) }
}

/// Kapsel mit Text und Pfeil, öffnet eine Liste.
struct Klappknopf: View {
  let text: String
  let offen: Bool
  var h = 48.0
  var groesse = 18.0
  var dicke = Dicke.halb
  var links = 20.0
  var abstand = 16.0
  var pfeil = true
  var an = true
  let onTap: () -> Void
  @Environment(\.farben) private var f

  var body: some View {
    let k = h - (h > 40 ? 16 : 8)
    Glasknopf(label: text, an: an, onTap: {
      Haptik.wahl()
      onTap()
    }) {
      HStack(spacing: abstand) {
        Text(text).disp(groesse, dicke, line: groesse + 4).lineLimit(1)
        if pfeil { Winkel(offen: offen, size: k) }
      }
      .foregroundStyle(f.ink).padding(.leading, links).padding(.trailing, pfeil ? (h - k) / 2 : links).frame(height: h)
    }
  }
}

/// Pfeil im Kreis, dreht sich beim Öffnen.
struct Winkel: View {
  let offen: Bool
  var size = 28.0
  @Environment(\.farben) private var f
  var body: some View { Ic("chevD", size: size * 0.44).frame(width: size, height: size).background(f.a(0.12), in: Circle()).rotationEffect(.degrees(offen ? 180 : 0)).animation(Zeit.kurz, value: offen) }
}

/// Zeile mit Minus und Plus.
struct Stufen: View {
  let text: String
  let value: String
  let onStep: (Int) -> Void
  @Environment(\.farben) private var f

  init(_ text: String, _ value: String, onStep: @escaping (Int) -> Void) {
    self.text = text
    self.value = value
    self.onStep = onStep
  }

  var body: some View {
    Zeile(text) {
      GlasGruppe(abstand: 8) {
        HStack(spacing: 0) {
          Halten(icon: "minus", label: "\(text) weniger", size: 36, ic: 14, start: 0.5, takt: 0.09) { onStep(-1) }
          Text(value).disp(14, .mittel, line: 18, f.ink, ziffern: true).frame(minWidth: 54)
          Halten(icon: "plus", label: "\(text) mehr", size: 36, ic: 14, start: 0.5, takt: 0.09) { onStep(1) }
        }
      }
      .background { Capsule().fill(f.a(0.10)).padding(2) }
    }
  }
}

/// Runder Knopf, der beim Halten weiterzählt.
struct Halten: View {
  let icon: String
  let label: String
  var size = 52.0
  var ic: Double?
  var start = 0.5
  var takt = 0.18
  let tu: () -> Void
  @State private var lauf: Task<Void, Never>?
  @State private var gezaehlt = false

  var body: some View {
    Rund(icon, label, size: size, ic: ic, onTap: { if !gezaehlt { tu() } }, gehalten: { an in
      lauf?.cancel()
      guard an else { return }
      gezaehlt = false
      lauf = Task {
        await pause(start)
        while !Task.isCancelled {
          gezaehlt = true
          tu()
          await pause(takt)
        }
      }
    })
    .onDisappear { lauf?.cancel() }
  }
}

/// Zeile, die als Ganzes ausgewählt wird (Geräte, Staffeln, Sortierung).
struct Wahl: View {
  let text: String
  let sel: Bool
  var icon: String?
  var value: String?
  /// Führt in eine weitere Ansicht.
  var weiter = false
  var onTap: (() -> Void)?
  @Environment(\.farben) private var f
  @Environment(\.innen) private var innen

  init(_ text: String, sel: Bool, icon: String? = nil, value: String? = nil, weiter: Bool = false, onTap: (() -> Void)?) {
    self.text = text
    self.sel = sel
    self.icon = icon
    self.value = value
    self.weiter = weiter
    self.onTap = onTap
  }

  var body: some View {
    let d = sel ? Farben.okInk.opacity(0.7) : f.dim, r = min(innen - 6, 25)
    Druck(scale: 0.985, an: onTap != nil, gewaehlt: sel, onTap: {
      Haptik.wahl()
      onTap?()
    }) {
      HStack(spacing: 12) {
        if let icon { Ic(icon, size: 22).foregroundStyle(d) }
        Text(text).txt(16, line: 21, sel ? Farben.okInk : f.ink).frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
        if let value { Text(value).txt(15, line: 20, d, ziffern: true).lineLimit(1) }
        if weiter { Ic("chevR", size: 14).foregroundStyle(d) }
      }
      .padding(.horizontal, 14).padding(.vertical, 5).frame(minHeight: 50)
      .background { RoundedRectangle(cornerRadius: r, style: .continuous).fill(sel ? Farben.ok : .clear) }
      .opacity(onTap == nil ? 0.45 : 1)
      .animation(Zeit.kurz, value: sel)
    }
    .padding(.horizontal, 6)
  }
}

/// Kasten um Wahl-Zeilen, 6 Abstand zur Markierung.
struct WahlKasten<I: View>: View {
  var unten = 14.0
  @ViewBuilder let inhalt: I
  var body: some View { Kasten(pad: .unten(unten)) { VStack(spacing: 0) { inhalt }.padding(.vertical, 6) } }
}

/// Runder Haken für Mehrfachauswahl.
struct Haken: View {
  let on: Bool
  @Environment(\.farben) private var f
  var body: some View {
    Circle().fill(on ? Farben.ok : .clear).strokeBorder(on ? Farben.ok : f.a(0.28), lineWidth: 2)
      .overlay { if on { Ic("check", size: 16).foregroundStyle(Farben.okInk) } }
      .frame(width: 28, height: 28).animation(Zeit.kurz, value: on)
  }
}

struct ChipKasten: View {
  let names: [String]
  let cur: Int
  let onPick: (Int) -> Void
  var body: some View {
    GlasGruppe(abstand: 8) { HStack(spacing: 8) { ForEach(Array(names.enumerated()), id: \.offset) { i, n in Chip(text: n, sel: i == cur) { onPick(i) } } } }
      .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.vertical, 10)
  }
}

struct Feld: View {
  var label: String?
  @Binding var text: String
  var hint = ""
  var passwort = false
  var auto = false
  var adresse = false
  var suche = false
  var h = 52.0
  var taste = SubmitLabel.done
  var inhalt: UITextContentType?
  var onChange: (() -> Void)?
  var onDone: (() -> Void)?
  @FocusState private var fokus: Bool
  @Environment(\.farben) private var f

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      if let label { Text(label).txt(14, line: 20, f.dim).padding(.leading, 20).accessibilityHidden(true) }
      HStack(spacing: 10) {
        if suche { Ic("search", size: 19).foregroundStyle(f.ink).padding(.leading, 16) }
        Group {
          let p = Text(hint).foregroundStyle(f.a(0.5))
          if passwort { SecureField("", text: $text, prompt: p) } else { TextField("", text: $text, prompt: p) }
        }
        .focused($fokus).txt(16, line: 21, f.ink).tint(f.ink).autocorrectionDisabled().textInputAutocapitalization(.never).keyboardType(adresse ? .URL : .default).textContentType(inhalt).submitLabel(taste)
        .onSubmit { onDone?() }
        .onChange(of: text) { onChange?() }
        .accessibilityLabel(label ?? hint)
        .padding(.leading, suche ? 0 : 20)
        if suche, !text.isEmpty {
          Druck(label: "Löschen", onTap: { text = "" }) { Ic("close", size: 13).foregroundStyle(f.ink).frame(width: 28, height: 28).background(f.a(0.16), in: Circle()).padding(10) }
        }
      }
      .padding(.trailing, suche && !text.isEmpty ? 0 : 20).frame(minHeight: h)
      .contentShape(Capsule())
      .onTapGesture { fokus = true }
      .glas(Capsule(), dunkel: f.dark)
    }
    .onAppear {
      guard auto else { return }
      // Erst nach dem Seitenwechsel, sonst ruckelt er
      Task {
        await pause(0.45)
        fokus = true
      }
    }
  }
}
