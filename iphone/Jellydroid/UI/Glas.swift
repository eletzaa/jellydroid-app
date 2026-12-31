import SwiftUI

// Alles, was aus Liquid Glass ist, entsteht hier. Vor iOS 26 zeigen dieselben Bausteine eine flache oder matte Fläche.

/// Wo ein Glas liegt. Davon hängt nur das Aussehen vor iOS 26 ab.
enum Glasart { case knopf, bild, leiste }

extension View {
  /// Glasfläche mit festem Radius. [farbe] tönt sie, [beweglich] wächst, verzerrt sich und leuchtet unter dem Finger.
  func glas(_ r: Double, dunkel: Bool, farbe: Color? = nil, beweglich: Bool = false, klar: Bool = false, art: Glasart = .knopf) -> some View {
    glas(RoundedRectangle(cornerRadius: r, style: .continuous), dunkel: dunkel, farbe: farbe, beweglich: beweglich, klar: klar, art: art)
  }

  @ViewBuilder
  func glas(_ form: some Shape, dunkel: Bool, farbe: Color? = nil, beweglich: Bool = false, klar: Bool = false, art: Glasart = .knopf) -> some View {
    if #available(iOS 26.0, *) {
      glassEffect((klar ? Glass.clear : .regular).tint(farbe).interactive(beweglich), in: form)
    } else {
      background { Matt(form: form, dunkel: dunkel, farbe: farbe, art: art) }
    }
  }
}

private struct Matt<F: Shape>: View {
  let form: F, dunkel: Bool, farbe: Color?, art: Glasart
  var body: some View {
    let f = dunkel ? Farben.nacht : .tag
    ZStack {
      if let farbe {
        form.fill(farbe)
      } else if art == .knopf {
        form.fill(f.a(0.10))
        form.stroke(f.a(0.16), lineWidth: 1)
      } else {
        form.fill(.ultraThinMaterial)
        form.fill(art == .bild ? Farben.bildglas : f.blatt.opacity(0.6))
        form.stroke(art == .bild ? Farben.bildrand : f.rand, lineWidth: 1)
      }
    }
  }
}

private nonisolated struct AufGlas: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
  /// Auf einem Blatt aus Glas wäre ungetöntes Glas nicht zu sehen.
  var aufGlas: Bool {
    get { self[AufGlas.self] }
    set { self[AufGlas.self] = newValue }
  }
}

/// Glas, das beieinander liegt. Nur in einem gemeinsamen Behälter fließt es ineinander, wenn man es übereinander zieht.
/// In Ruhe bleiben die Teile getrennt, dafür liegt die Grenze knapp unter ihrem [abstand].
struct GlasGruppe<I: View>: View {
  var abstand = 8.0
  /// Auf Bildern immer dunkel. iOS färbt das Glas nach der Gruppe, nicht nach dem Knopf darin.
  var bild = false
  @ViewBuilder let inhalt: I
  @Environment(\.farben) private var f

  var body: some View {
    if #available(iOS 26.0, *) {
      GlassEffectContainer(spacing: max(0, min(10, abstand) - 2)) { inhalt }.environment(\.colorScheme, bild || f.dark ? .dark : .light)
    } else {
      inhalt
    }
  }
}

/// Knopf aus Glas. Kapsel, solange [r] fehlt.
struct Glasknopf<I: View>: View {
  let label: String
  var r: Double?
  var farbe: Color?
  /// Dunkles oder helles Glas, ohne Angabe nach der Seite.
  var dunkel: Bool?
  var an = true
  var gewaehlt = false
  var onTap: () -> Void
  var onLong: (() -> Void)?
  var gehalten: ((Bool) -> Void)?
  @ViewBuilder let inhalt: I
  @Environment(\.farben) private var f

  var body: some View {
    let form = r.map { AnyShape(RoundedRectangle(cornerRadius: $0, style: .continuous)) } ?? AnyShape(Capsule())
    Tippbar(label: label, an: an, gewaehlt: gewaehlt, onTap: onTap, onLong: onLong) {
      inhalt.opacity(an ? 1 : 0.45).contentShape(form)
    } stil: { Glasstil(form: form, dunkel: dunkel ?? f.dark, farbe: farbe, an: an, gehalten: gehalten) }
  }
}

private struct Glasstil: ButtonStyle {
  let form: AnyShape, dunkel: Bool, farbe: Color?, an: Bool, gehalten: ((Bool) -> Void)?
  @Environment(\.aufGlas) private var aufGlas

  func makeBody(configuration c: Configuration) -> some View {
    Group {
      if #available(iOS 26.0, *) {
        c.label.glas(form, dunkel: dunkel, farbe: farbe ?? (aufGlas ? (dunkel ? Farben.nacht : .tag).a(0.10) : nil), beweglich: an)
      } else {
        c.label.glas(form, dunkel: dunkel, farbe: farbe).scaleEffect(c.isPressed ? 0.96 : 1).animation(c.isPressed ? Zeit.druck : Zeit.feder, value: c.isPressed)
      }
    }
    // Getöntes Glas trägt dunkle Schrift, deshalb hell. Sonst nach der Fläche
    .environment(\.colorScheme, farbe == nil && dunkel ? .dark : .light)
    .animation(Zeit.kurz, value: farbe)
    .onChange(of: c.isPressed) { _, p in gehalten?(p) }
  }
}

/// Knopf mit Halten. Nach dem Halten zählt das Loslassen nicht mehr als Tippen.
struct Tippbar<I: View, S: ButtonStyle>: View {
  var label: String?
  var an = true
  var gewaehlt = false
  let onTap: () -> Void
  var onLong: (() -> Void)?
  @ViewBuilder let inhalt: I
  let stil: () -> S
  @State private var lang = Date.distantPast

  var body: some View {
    let b = Button {
      if lang.timeIntervalSinceNow > -0.4 {
        lang = .distantPast
        return
      }
      lang = .distantPast
      onTap()
    } label: { inhalt }
    .buttonStyle(stil())
    .disabled(!an)
    .accessibilityAddTraits(gewaehlt ? .isSelected : [])
    Group {
      if let onLong {
        b.simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in
          // Bis zum Loslassen gesperrt
          lang = .distantFuture
          Haptik.stoss(.medium)
          onLong()
        })
        .accessibilityAction(named: "Mehr") { onLong() }
      } else {
        b
      }
    }
    .modifier(Beschriftet(label: label))
  }
}

private struct Beschriftet: ViewModifier {
  let label: String?
  func body(content: Content) -> some View { if let label { content.accessibilityLabel(label) } else { content } }
}

/// Druckgefühl für alles ohne eigenes Glas: kleiner werden, beim Loslassen zurückfedern.
struct Druck<I: View>: View {
  var label: String?
  var scale = 0.96
  var an = true
  var gewaehlt = false
  /// Runder Knopf ohne Fläche: wächst und leuchtet auf.
  var licht = false
  let onTap: () -> Void
  var onLong: (() -> Void)?
  var gehalten: ((Bool) -> Void)?
  @ViewBuilder let inhalt: I

  var body: some View {
    Tippbar(label: label, an: an, gewaehlt: gewaehlt, onTap: onTap, onLong: onLong) { inhalt.contentShape(Rectangle()) } stil: { Druckstil(scale: licht ? 1.15 : scale, licht: licht, gehalten: gehalten) }
  }
}

private struct Druckstil: ButtonStyle {
  let scale: Double, licht: Bool, gehalten: ((Bool) -> Void)?
  @Environment(\.farben) private var f

  func makeBody(configuration c: Configuration) -> some View {
    c.label
      .background { if licht { Circle().fill(f.a(c.isPressed ? 0.16 : 0)) } }
      .scaleEffect(c.isPressed ? scale : 1)
      .animation(c.isPressed ? Zeit.druck : Zeit.feder, value: c.isPressed)
      .onChange(of: c.isPressed) { _, p in gehalten?(p) }
  }
}

/// Weicher Rand oben wie bei Apple Karten: Was unter Uhr und Dynamic Island rollt, wird unscharf und läuft nach unten aus.
/// Höhe und Verlauf sind am Original gemessen (tool/randvergleich.swift).
struct Randblur: UIViewRepresentable {
  /// 0 = Seite steht oben, 1 = gerollt.
  let t: Double
  let farbe: Color

  func makeUIView(context: Context) -> Rand { Rand() }
  func updateUIView(_ v: Rand, context: Context) { v.setze(t, UIColor(farbe)) }

  final class Rand: UIView {
    private final class Verlauf: UIView {
      override class var layerClass: AnyClass { CAGradientLayer.self }
      func setze(_ orte: [Double], _ farben: [UIColor]) {
        guard let g = layer as? CAGradientLayer else { return }
        g.locations = orte.map { NSNumber(value: $0) }
        g.colors = farben.map(\.cgColor)
      }
    }
    private struct Stufe {
      let sicht = UIVisualEffectView(), maske = Verlauf(), staerke: Double
      var lauf: UIViewPropertyAnimator?
      init(_ s: Double) { staerke = s }
    }

    private static let orte = [0.0, 0.1, 0.2, 0.28, 0.44, 0.54, 0.64, 0.74, 0.84, 1.0], deckung = [0.83, 0.81, 0.75, 0.68, 0.48, 0.33, 0.20, 0.10, 0.04, 0.0]
    private let tonung = Verlauf()
    private var stufen: [Stufe] = []
    private var t = 0.0
    private var farbe: UIColor?

    init() {
      super.init(frame: .zero)
      isUserInteractionEnabled = false
      for (staerke, ende) in [(0.10, 1.0), (0.16, 0.55)] {
        let s = Stufe(staerke)
        s.maske.setze([0, ende * 0.5, ende], [.black, UIColor(white: 0, alpha: 0.7), .clear])
        s.sicht.mask = s.maske
        addSubview(s.sicht)
        stufen.append(s)
      }
      addSubview(tonung)
      neu()
      // Im Hintergrund beendet iOS angehaltene Animationen, die Unschärfe stünde danach auf voll
      NotificationCenter.default.addObserver(self, selector: #selector(neu), name: UIApplication.didBecomeActiveNotification, object: nil)
    }
    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
      super.layoutSubviews()
      for s in stufen {
        s.sicht.frame = bounds
        s.maske.frame = bounds
      }
      tonung.frame = bounds
    }

    override func didMoveToWindow() {
      super.didMoveToWindow()
      // Ein laufender Animator darf nicht freigegeben werden
      if window == nil { halt() } else { neu() }
    }

    private func halt() {
      for i in stufen.indices {
        stufen[i].lauf?.stopAnimation(true)
        stufen[i].lauf = nil
      }
    }

    @objc private func neu() {
      halt()
      guard window != nil else { return }
      for i in stufen.indices {
        let v = stufen[i].sicht
        v.effect = nil
        let l = UIViewPropertyAnimator(duration: 1, curve: .linear) { v.effect = UIBlurEffect(style: .regular) }
        l.pausesOnCompletion = true
        stufen[i].lauf = l
      }
      zeige()
    }

    /// Die Unschärfe ist eine angehaltene Animation: Anteil mal voller Weichzeichner.
    private func zeige() {
      isHidden = t == 0
      tonung.alpha = t
      for s in stufen { s.lauf?.fractionComplete = s.staerke * t }
    }

    func setze(_ neu: Double, _ f: UIColor) {
      if f != farbe {
        farbe = f
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        tonung.setze(Self.orte, Self.deckung.map { f.withAlphaComponent($0) })
        CATransaction.commit()
      }
      if neu != t {
        t = neu
        zeige()
      }
    }
  }
}
