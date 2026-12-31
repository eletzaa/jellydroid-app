import SwiftUI

extension Color {
  nonisolated init(argb n: UInt32) {
    func t(_ s: UInt32) -> Double { Double((n >> s) & 0xFF) / 255 }
    self.init(.sRGB, red: t(16), green: t(8), blue: t(0), opacity: t(24))
  }
}

/// Farben von Jellydroid, dieselben Werte wie am Fernseher.
nonisolated struct Farben: Equatable, Sendable {
  let dark: Bool
  let ink, inv, dim, bg, ph, rand, blatt, warm, okText, erText, schatten, schein: Color

  static let ok = Color(argb: 0xFF5F_D39A), okInk = Color(argb: 0xFF0D_1220), schalter = Color(argb: 0xFF2F_A66F), wisch = Color(argb: 0xFF7A_A7FF)
  static let okFlaeche = Color(argb: 0x295F_D39A), erFlaeche = Color(argb: 0x29FF_6E64)

  /// Dunkles Glas auf Bildern, in beiden Designs gleich.
  static let bildglas = Color(argb: 0x8C14_1821), bildrand = Color(argb: 0x2EFF_FFFF), feld = Color(argb: 0xF716_1A24), meldung = Color(argb: 0xF228_2A2E)
  static let avatare = [0xFF0B_6B68, 0xFF1D_3B63, 0xFF8A_3A16, 0xFF3C_5217, 0xFF6F_4A12, 0xFF4A_4D57, 0xFF14_506E, 0xFF7A_2146].map { Color(argb: $0) }

  func a(_ alpha: Double) -> Color { ink.opacity(alpha) }

  static let nacht = Farben(
    dark: true, ink: .white, inv: Color(argb: 0xFF0D_1220), dim: Color(argb: 0xC7FF_FFFF), bg: Color(argb: 0xFF0D_151D), ph: Color(argb: 0xFF1E_2330), rand: Color(argb: 0x38FF_FFFF),
    blatt: Color(argb: 0xFF1A_1E29), warm: Color(argb: 0xFFFF_D08A), okText: Color(argb: 0xFF9B_E8AC), erText: Color(argb: 0xFFFF_B4A8), schatten: .black, schein: Color(argb: 0x21D2_C8B8))
  static let tag = Farben(
    dark: false, ink: Color(argb: 0xFF14_171C), inv: .white, dim: Color(argb: 0xB314_171C), bg: Color(argb: 0xFFE4_E8EC), ph: Color(argb: 0xFFC6_CCD4), rand: Color(argb: 0x1F00_0000),
    blatt: Color(argb: 0xFFEE_F1F4), warm: Color(argb: 0xFF7A_4700), okText: Color(argb: 0xFF1E_6B35), erText: Color(argb: 0xFFB3_261E), schatten: Color(argb: 0x4000_0000), schein: Color(argb: 0xBFFF_FAF0))
}

private nonisolated struct FarbenSchluessel: EnvironmentKey { static let defaultValue = Farben.nacht }
private nonisolated struct InnenSchluessel: EnvironmentKey { static let defaultValue = Mass.kasten }

extension EnvironmentValues {
  var farben: Farben {
    get { self[FarbenSchluessel.self] }
    set { self[FarbenSchluessel.self] = newValue }
  }
  /// Radius für Kästen in einem Blatt, damit sie dessen Ecken folgen.
  var innen: Double {
    get { self[InnenSchluessel.self] }
    set { self[InnenSchluessel.self] = newValue }
  }
}

extension View {
  func design(_ f: Farben) -> some View { environment(\.farben, f).environment(\.colorScheme, f.dark ? .dark : .light) }
}

/// Maße, die in mehreren Bausteinen vorkommen.
nonisolated enum Mass {
  static let rand = 20.0, luecke = 12.0, kasten = 26.0, bild = 16.0, zeile = 54.0

  /// Kleinste Tippfläche und größte Breite von Formularen.
  static let tipp = 48.0, schmal = 600.0

  /// Radius der Bildschirmecken. iOS verrät ihn nicht, deshalb nach der Größe des Bildschirms. Neue Größen bekommen den Wert der neuesten Geräte.
  static func ecke(_ s: CGSize) -> Double {
    switch (Int(min(s.width, s.height)), Int(max(s.width, s.height))) {
    case (375, 812), (414, 896): 40
    case (390, 844): 47
    case (428, 926): 53
    case (393, 852), (430, 932): 55
    case (_, ...736): 46
    default: 62
    }
  }
}

enum Zeit {
  static var ruhig: Bool { UIAccessibility.isReduceMotionEnabled }
  static let druck = weich(0.14), raus = weich(0.18), kurz = weich(0.24)
  static let feder = Animation.interpolatingSpring(stiffness: 400, damping: 28)
  static func weich(_ d: Double) -> Animation { .timingCurve(0.23, 1, 0.32, 1, duration: d) }
}

enum Haptik {
  static func wahl() { UISelectionFeedbackGenerator().selectionChanged() }
  static func stoss(_ s: UIImpactFeedbackGenerator.FeedbackStyle) { UIImpactFeedbackGenerator(style: s).impactOccurred() }
}

/// Schriften der App. Die Zeilenhöhe steht fest, damit Abstände überall gleich sind.
enum Schrift: String {
  case displayMittel = "InterDisplay-Medium", displayHalb = "InterDisplay-SemiBold", displayFett = "InterDisplay-Bold"
  case text = "Inter-Regular", textMittel = "Inter-Medium", textHalb = "Inter-SemiBold"

  /// Natürliche Zeilenhöhe von Inter.
  static let zeile = 1.21
}

private struct Satz: ViewModifier {
  let schrift: Schrift, groesse: Double, zeile: Double?, sperrung: Double, farbe: Color?, ziffern: Bool

  func body(content: Content) -> some View {
    let mehr = (zeile ?? groesse * Schrift.zeile) - groesse * Schrift.zeile
    let f = Font.custom(schrift.rawValue, size: groesse)
    let t = content.font(ziffern ? f.monospacedDigit() : f).kerning(sperrung * groesse).lineSpacing(max(0, mehr)).padding(.vertical, mehr / 2)
    if let farbe { t.foregroundStyle(farbe) } else { t }
  }
}

enum Dicke { case normal, mittel, halb, fett }

extension View {
  /// Überschriften und Knöpfe.
  func disp(_ s: Double, _ d: Dicke = .halb, line: Double? = nil, spacing: Double = 0, _ c: Color? = nil, ziffern: Bool = false) -> some View {
    modifier(Satz(schrift: d == .fett ? .displayFett : d == .mittel ? .displayMittel : .displayHalb, groesse: s, zeile: line, sperrung: spacing, farbe: c, ziffern: ziffern))
  }

  /// Fließtext.
  func txt(_ s: Double, _ d: Dicke = .normal, line: Double? = nil, _ c: Color? = nil, ziffern: Bool = false) -> some View {
    modifier(Satz(schrift: d == .normal ? .text : d == .mittel ? .textMittel : .textHalb, groesse: s, zeile: line, sperrung: 0, farbe: c, ziffern: ziffern))
  }
}
