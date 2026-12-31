import SwiftUI

/// Kachel mit Bild 16:9, Titel und einer Zeile darunter. Im Raster (ohne [w]) darf der Titel zwei Zeilen haben.
struct Kachel: View {
  let m: Media
  var w: Double?
  var sub: String?
  /// [spielt]: Tippen startet sofort, halten öffnet die Details.
  var fortschritt = false
  var spielt = false
  var onTap: (() -> Void)?
  @Environment(\.farben) private var f

  var body: some View {
    let fehlt = m.isSeerr && !m.inLibrary, zeile = sub ?? m.subtitle
    Druck(label: [m.title, zeile].joined(separator: ", "), onTap: { if let onTap { onTap() } else if spielt { abspielen(m) } else { zeigeDetail(m) } }, onLong: { zeigeDetail(m) }) {
      VStack(alignment: .leading, spacing: 0) {
        Bildkachel(m.image, ersatz: m.backdrop) {
          if spielt { Ic("play", size: 18).foregroundStyle(.white).frame(width: 36, height: 36).glas(18, dunkel: true, art: .bild).environment(\.colorScheme, .dark).ecke(.topTrailing, 10) }
          if fehlt, let s = m.statusLabel { Statusmarke(text: s, da: m.seerr == 5).ecke(.topLeading, 8) }
          if !fehlt, m.played { Gesehen().ecke(.topTrailing, 8) }
          if fortschritt, m.progress > 0 { Balken(m.progress, farbe: .white, grund: .white.opacity(0.32)).ecke(.bottom, 10) }
        }
        Text(m.title).disp(15, line: 19, f.ink).lineLimit(w == nil ? 2 : 1).multilineTextAlignment(.leading).padding(.top, 9)
        Text(zeile.isEmpty ? " " : zeile).txt(13, line: 18, f.dim, ziffern: true).lineLimit(1)
      }
      .frame(width: w.map { CGFloat($0) }).frame(maxWidth: w == nil ? .infinity : nil, alignment: .leading)
    }
  }
}

struct Gesehen: View {
  var body: some View { Ic("check", size: 13).foregroundStyle(Farben.okInk).frame(width: 24, height: 24).background(Farben.ok, in: Circle()) }
}

struct Statusmarke: View {
  let text: String
  var da = false
  var body: some View {
    HStack(spacing: 4) {
      Ic(da ? "check" : "clock", size: 12)
      Text(text).txt(12, .mittel, line: 16)
    }
    .foregroundStyle(da ? Farben.nacht.okText : Farben.nacht.warm).padding(.leading, 6).padding(.trailing, 9).frame(height: 24).background(Color(argb: 0xC714_1821), in: Capsule())
  }
}

/// Liste mit kleinem Bild links: Suche, Downloads, Folgen.
struct Bildzeile<A: View, U: View, R: View>: View {
  let image: String?
  let title: String
  let sub: String
  var ersatz: String?
  /// Zeile zum Ankreuzen, der Haken gehört dann mit zur Tippfläche.
  var wahl: Bool?
  var jetzt = false
  var an = true
  let onTap: () -> Void
  @ViewBuilder let auf: A
  @ViewBuilder let unter: U
  @ViewBuilder let right: R
  @Environment(\.farben) private var f

  init(
    image: String?, title: String, sub: String, ersatz: String? = nil, wahl: Bool? = nil, jetzt: Bool = false, an: Bool = true, onTap: @escaping () -> Void, @ViewBuilder auf: () -> A = { EmptyView() },
    @ViewBuilder unter: () -> U = { EmptyView() }, @ViewBuilder right: () -> R = { EmptyView() }
  ) {
    self.image = image
    self.title = title
    self.sub = sub
    self.ersatz = ersatz
    self.wahl = wahl
    self.jetzt = jetzt
    self.an = an
    self.onTap = onTap
    self.auf = auf()
    self.unter = unter()
    self.right = right()
  }

  var body: some View {
    HStack(spacing: 6) {
      Druck(scale: 0.98, an: an, gewaehlt: wahl == true, onTap: onTap) {
        HStack(spacing: 14) {
          Bildkachel(image, r: 12, ersatz: ersatz) { auf }.frame(width: 112)
          VStack(alignment: .leading, spacing: 0) {
            Text(title).disp(16, line: 21, jetzt ? (f.dark ? Farben.ok : f.okText) : f.ink).lineLimit(2)
            if !sub.isEmpty { Text(sub).txt(13, line: 18, f.dim, ziffern: true).lineLimit(2) }
            unter
          }
          .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
          if let wahl { Haken(on: wahl) }
        }
        .padding(.vertical, 6)
      }
      right
    }
    .frame(minHeight: 76)
  }
}

/// Großes Titelbild, das nach unten in den Grund ausläuft.
struct Titelbild: View {
  let url: String?
  var ersatz: String?
  @Environment(\.farben) private var f
  var body: some View {
    let s: [Gradient.Stop] = f.dark ? [.init(color: .black, location: 0.42), .init(color: .clear, location: 0.97)] : [.init(color: .black, location: 0.34), .init(color: .clear, location: 0.78)]
    Bild(url, ersatz: ersatz)
      .mask { LinearGradient(stops: s, startPoint: .top, endPoint: .bottom) }
      .overlay { LinearGradient(stops: [.init(color: Color(argb: 0x8008_0C14), location: 0), .init(color: Color(argb: 0x0008_0C14), location: 0.26)], startPoint: .top, endPoint: .bottom).allowsHitTesting(false) }
      .modifier(UhrHell())
  }
}

/// Solange die Ansicht unter Uhr und Akku liegt, sind beide hell.
struct UhrHell: ViewModifier {
  @State private var id = UUID()
  @State private var oben = false
  @State private var da = false
  func body(content: Content) -> some View {
    content
      .onGeometryChange(for: Bool.self) { g in
        let r = g.frame(in: .global)
        return r.maxY > 36 && r.minY < 36
      } action: {
        oben = $0
        wege.uhr(id, hell: da && oben)
      }
      .onAppear {
        da = true
        wege.uhr(id, hell: oben)
      }
      .onDisappear {
        da = false
        wege.uhr(id, hell: false)
      }
  }
}

struct Restzeit: View {
  let m: Media
  @Environment(\.farben) private var f
  var body: some View {
    HStack(spacing: 12) {
      Balken(m.progress)
      Text("noch \(m.restMin) Min").txt(13, line: 18, f.dim, ziffern: true)
    }
  }
}

/// Zwei Spalten, auf breiten Geräten mehr.
struct Raster<K: View>: View {
  let l: [Media]
  @ViewBuilder let kachel: (Media) -> K
  var body: some View {
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140, maximum: 260), spacing: 12, alignment: .top)], spacing: 20) { ForEach(l) { kachel($0) } }.padding(.horizontal, Mass.rand).padding(.bottom, 20)
  }
}
