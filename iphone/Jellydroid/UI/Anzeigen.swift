import SwiftUI

struct Verbunden: View {
  let ok: Bool
  @Environment(\.farben) private var f
  var body: some View {
    let c = ok ? f.okText : f.erText
    HStack(spacing: 7) {
      Circle().fill(c).frame(width: 7, height: 7)
      Text(ok ? "Verbunden" : "Getrennt").txt(13, .mittel, line: 17, c)
    }
    .padding(.horizontal, 11).frame(height: 28).background(ok ? Farben.okFlaeche : Farben.erFlaeche, in: Capsule())
  }
}

struct Leer<I: View>: View {
  let icon: String
  let title: String
  @ViewBuilder let inhalt: I
  @Environment(\.farben) private var f

  init(_ icon: String, _ title: String, @ViewBuilder inhalt: () -> I) {
    self.icon = icon
    self.title = title
    self.inhalt = inhalt()
  }

  var body: some View {
    VStack(spacing: 14) {
      Ic(icon, size: 34).foregroundStyle(f.dim).frame(width: 84, height: 84).background(f.a(0.08), in: Circle())
      Text(title).disp(20, line: 26, f.ink).multilineTextAlignment(.center)
      inhalt
    }
    .frame(maxWidth: .infinity).padding(EdgeInsets(top: 90, leading: 32, bottom: 0, trailing: 32))
  }
}
extension Leer where I == EmptyView {
  init(_ icon: String, _ title: String) { self.init(icon, title) { EmptyView() } }
}

struct Dreher: View {
  var size = 28.0
  var farbe: Color?
  @Environment(\.farben) private var f
  var body: some View {
    TimelineView(.animation) { t in
      Circle().trim(from: 0, to: 0.75).stroke(farbe ?? f.ink, style: StrokeStyle(lineWidth: size * 0.11, lineCap: .round)).padding(size * 0.055)
        .rotationEffect(.degrees(t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.8) / 0.8 * 360 - 90))
    }
    .frame(width: size, height: size).accessibilityLabel("Wird geladen")
  }
}

/// Dreher in der Mitte einer Seite, die noch lädt.
struct Lade: View {
  var oben = 140.0
  var body: some View { Dreher().frame(maxWidth: .infinity).padding(.top, oben) }
}

func namensfarbe(_ name: String) -> Color {
  var h: UInt32 = 0
  for c in name.trimmingCharacters(in: .whitespaces).lowercased().unicodeScalars { h = h &* 31 &+ c.value }
  return Farben.avatare[Int(h % 8)]
}

/// Kreis mit Anfangsbuchstaben in fester Farbe, darüber das Foto, wenn es eins gibt.
struct Avatar: View {
  let name: String
  let size: Double
  var image: String?
  var zwei = false

  init(_ name: String, _ size: Double, image: String? = nil, zwei: Bool = false) {
    self.name = name
    self.size = size
    self.image = image
    self.zwei = zwei
  }

  var body: some View {
    let w = name.split(separator: " ")
    let t = w.isEmpty ? "?" : zwei && w.count > 1 ? "\(w[0].prefix(1))\(w[w.count - 1].prefix(1))" : String(w[0].prefix(1))
    namensfarbe(name)
      .overlay { Text(t.uppercased()).disp(size * 0.4, .halb, .white).dynamicTypeSize(.large) }
      .overlay { if let image { Bild(image, leer: .clear) } }
      .frame(width: size, height: size).clipShape(Circle())
  }
}

/// Dünner Fortschritt, zum Beispiel unter "Weiterschauen".
struct Balken: View {
  let value: Double
  var farbe: Color?
  var grund: Color?
  var h = 4.0
  @Environment(\.farben) private var f

  init(_ value: Double, farbe: Color? = nil, grund: Color? = nil, h: Double = 4) {
    self.value = value
    self.farbe = farbe
    self.grund = grund
    self.h = h
  }

  var body: some View {
    GeometryReader { g in
      Capsule().fill(farbe ?? f.ink).frame(width: g.size.width * min(1, max(0, value)))
    }
    .frame(height: h).background(grund ?? f.a(0.22)).clipShape(Capsule()).accessibilityHidden(true)
  }
}

struct Marke: View {
  let text: String
  var stern = false
  @Environment(\.farben) private var f
  var body: some View { Text(stern ? "★ \(text)" : text).txt(12.5, .mittel, line: 16, stern ? f.warm : f.ink).padding(.horizontal, 9).frame(height: 24).background(f.a(0.12), in: Capsule()) }
}

/// Platzhalter in der Größe dessen, was noch lädt. In Schimmer setzen.
struct Block: View {
  var w: Double?
  let h: Double
  var r = 7.0
  @Environment(\.farben) private var f
  var body: some View { RoundedRectangle(cornerRadius: r, style: .continuous).fill(f.a(0.12)).frame(width: w.map { CGFloat($0) }, height: h).frame(maxWidth: w == nil ? .infinity : nil) }
}

/// Lässt einen hellen Streifen über Platzhalter laufen.
struct Schimmer<I: View>: View {
  @ViewBuilder let inhalt: I
  @Environment(\.farben) private var f
  var body: some View {
    inhalt.overlay {
      if !Zeit.ruhig {
        TimelineView(.animation) { t in
          let v = t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.5) / 1.5
          LinearGradient(colors: [f.ink.opacity(0), f.ink.opacity(0.16), f.ink.opacity(0)], startPoint: UnitPoint(x: v * 2 - 1, y: 0.5), endPoint: UnitPoint(x: v * 2, y: 0.5))
        }
        .mask { inhalt }
      }
    }
    .accessibilityElement(children: .ignore).accessibilityLabel("Wird geladen")
  }
}

/// Schieber für Position und Lautstärke. [dick] = ohne Knauf in Ruhe.
struct Schieber: View {
  let value: Double
  var label = "Position"
  var dick = false
  var marks: [Double] = []
  var buffer = 0.0
  let onChange: (Double) -> Void
  let onEnd: (Double) -> Void
  @State private var zieht: Double?
  @Environment(\.farben) private var f

  var body: some View {
    GeometryReader { g in
      let w = g.size.width, v = min(1, max(0, zieht ?? value)), h = dick ? 10.0 : 6.0
      ZStack(alignment: .leading) {
        ZStack(alignment: .leading) {
          f.a(0.2)
          if buffer > 0 { f.a(0.22).frame(width: w * min(1, buffer)) }
          f.ink.frame(width: w * v)
          ForEach(marks, id: \.self) { m in Color.black.opacity(0.55).frame(width: 3).offset(x: w * m - 1.5) }
        }
        .frame(height: h).clipShape(Capsule())
        knauf(w, v)
      }
      .frame(maxHeight: .infinity).contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 4).onChanged { d in
          let n = min(1, max(0, d.location.x / w))
          if zieht == nil { withAnimation(Zeit.feder) { zieht = n } } else { zieht = n }
          onChange(n)
        }.onEnded { _ in
          guard let n = zieht else { return }
          withAnimation(Zeit.feder) { zieht = nil }
          onEnd(n)
        }
      )
      .onTapGesture { p in
        let n = min(1, max(0, p.x / w))
        onChange(n)
        onEnd(n)
      }
    }
    .frame(height: 44)
    .accessibilityElement().accessibilityLabel(label).accessibilityValue("\(Int((value * 100).rounded())) %")
    .accessibilityAdjustableAction { r in
      let n = min(1, max(0, value + (r == .increment ? 0.04 : -0.04)))
      onChange(n)
      onEnd(n)
    }
  }

  /// Wie bei iOS 26: ruhend ein weißer Knauf, beim Ziehen eine Linse aus Glas.
  @ViewBuilder
  private func knauf(_ w: Double, _ v: Double) -> some View {
    let x = min(max(-6, w - 30), max(-6, w * v - 18))
    if #available(iOS 26.0, *) {
      if zieht != nil {
        Color.clear.frame(width: 36, height: 22).glas(Capsule(), dunkel: f.dark, klar: true).scaleEffect(1.35).offset(x: x)
      } else if !dick {
        Capsule().fill(.white).shadow(color: .black.opacity(0.3), radius: 2, y: 1).frame(width: 36, height: 22).offset(x: x)
      }
    } else if !dick {
      Circle().fill(f.ink).frame(width: 16, height: 16).scaleEffect(zieht == nil ? 1 : 1.4).offset(x: w * v - 8)
    }
  }
}

/// Lässt Listeneinträge gestaffelt von unten erscheinen.
struct Auftritt<I: View>: View {
  var index = 0
  @ViewBuilder let inhalt: I
  @State private var da = Zeit.ruhig
  var body: some View {
    inhalt.opacity(da ? 1 : 0).offset(y: da ? 0 : 8).onAppear { withAnimation(Zeit.kurz.delay(Double(min(index, 8)) * 0.04)) { da = true } }
  }
}

/// Zeichnet seinen Inhalt zweimal je Sekunde neu, für laufende Zeiten.
struct Zeitgeber<I: View>: View {
  @ViewBuilder let inhalt: () -> I
  var body: some View { TimelineView(.periodic(from: .now, by: 0.5)) { _ in inhalt() } }
}
