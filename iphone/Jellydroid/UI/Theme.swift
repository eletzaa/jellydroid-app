import SwiftUI

extension Color {
  nonisolated init(argb n: UInt32) {
    func t(_ s: UInt32) -> Double { Double((n >> s) & 0xFF) / 255 }
    self.init(.sRGB, red: t(16), green: t(8), blue: t(0), opacity: t(24))
  }
}

/// Jellydroid colors, the same values as on the TV.
nonisolated struct Palette: Equatable, Sendable {
  let dark: Bool
  let ink, inv, dim, bg, ph, edgeInset, sheetItem, warmAccent, okText, errorText, shadowColor, glow: Color

  static let ok = Color(argb: 0xFF5F_D39A), okInk = Color(argb: 0xFF0D_1220), toggleControl = Color(argb: 0xFF2F_A66F), swipeOffset = Color(argb: 0xFF7A_A7FF)
  static let okSurface = Color(argb: 0x295F_D39A), errorSurface = Color(argb: 0x29FF_6E64)

  /// Dark glass on images, the same in both designs.
  static let imageGlass = Color(argb: 0x8C14_1821), imageEdge = Color(argb: 0x2EFF_FFFF), panel = Color(argb: 0xF716_1A24), showToast = Color(argb: 0xF228_2A2E)
  static let avatars = [0xFF0B_6B68, 0xFF1D_3B63, 0xFF8A_3A16, 0xFF3C_5217, 0xFF6F_4A12, 0xFF4A_4D57, 0xFF14_506E, 0xFF7A_2146].map { Color(argb: $0) }

  func a(_ alpha: Double) -> Color { ink.opacity(alpha) }

  static let night = Palette(
    dark: true, ink: .white, inv: Color(argb: 0xFF0D_1220), dim: Color(argb: 0xC7FF_FFFF), bg: Color(argb: 0xFF0D_151D), ph: Color(argb: 0xFF1E_2330), edgeInset: Color(argb: 0x38FF_FFFF),
    sheetItem: Color(argb: 0xFF1A_1E29), warmAccent: Color(argb: 0xFFFF_D08A), okText: Color(argb: 0xFF9B_E8AC), errorText: Color(argb: 0xFFFF_B4A8), shadowColor: .black, glow: Color(argb: 0x21D2_C8B8))
  static let tag = Palette(
    dark: false, ink: Color(argb: 0xFF14_171C), inv: .white, dim: Color(argb: 0xB314_171C), bg: Color(argb: 0xFFE4_E8EC), ph: Color(argb: 0xFFC6_CCD4), edgeInset: Color(argb: 0x1F00_0000),
    sheetItem: Color(argb: 0xFFEE_F1F4), warmAccent: Color(argb: 0xFF7A_4700), okText: Color(argb: 0xFF1E_6B35), errorText: Color(argb: 0xFFB3_261E), shadowColor: Color(argb: 0x4000_0000), glow: Color(argb: 0xBFFF_FAF0))
}

private nonisolated struct PaletteKey: EnvironmentKey { static let defaultValue = Palette.night }
private nonisolated struct InnerRadiusKey: EnvironmentKey { static let defaultValue = Metrics.boxRadius }

extension EnvironmentValues {
  var palette: Palette {
    get { self[PaletteKey.self] }
    set { self[PaletteKey.self] = newValue }
  }
  /// Radius for boxes in a sheet, so they follow its corners.
  var innerRadius: Double {
    get { self[InnerRadiusKey.self] }
    set { self[InnerRadiusKey.self] = newValue }
  }
}

extension View {
  func design(_ f: Palette) -> some View { environment(\.palette, f).environment(\.colorScheme, f.dark ? .dark : .light) }
}

/// Metrics used by several components.
nonisolated enum Metrics {
  static let edgeInset = 20.0, gapSize = 12.0, boxRadius = 26.0, imageRadius = 16.0, rowHeight = 54.0

  /// Smallest tap target and largest width of forms.
  static let tapTarget = 48.0, narrow = 600.0

  /// Corner radius of the screen. iOS does not reveal it, so it is looked up by screen size. New sizes get the value of the latest devices.
  static func cornerInset(_ s: CGSize) -> Double {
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

enum Motion {
  static var reducedMotion: Bool { UIAccessibility.isReduceMotionEnabled }
  static let pressSpring = smooth(0.14), fadeOut = smooth(0.18), quickFade = smooth(0.24)
  static let springBack = Animation.interpolatingSpring(stiffness: 400, damping: 28)
  static func smooth(_ d: Double) -> Animation { .timingCurve(0.23, 1, 0.32, 1, duration: d) }
}

enum Haptics {
  static func prefs() { UISelectionFeedbackGenerator().selectionChanged() }
  static func impact(_ s: UIImpactFeedbackGenerator.FeedbackStyle) { UIImpactFeedbackGenerator(style: s).impactOccurred() }
}

/// Fonts of the app. Line height is fixed, so spacing is the same everywhere.
enum AppFont: String {
  case displayMedium = "InterDisplay-Medium", displaySemibold = "InterDisplay-SemiBold", displayBold = "InterDisplay-Bold"
  case text = "Inter-Regular", textMedium = "Inter-Medium", textSemibold = "Inter-SemiBold"

  /// Natural line height of Inter.
  static let lineHeight = 1.21
}

private struct Typesetting: ViewModifier {
  let appFont: AppFont, pointSize: Double, lineHeight: Double?, letterSpacing: Double, tone: Color?, monospacedDigits: Bool

  func body(content: Content) -> some View {
    let additional = (lineHeight ?? pointSize * AppFont.lineHeight) - pointSize * AppFont.lineHeight
    let f = Font.custom(appFont.rawValue, size: pointSize)
    let t = content.font(monospacedDigits ? f.monospacedDigit() : f).kerning(letterSpacing * pointSize).lineSpacing(max(0, additional)).padding(.vertical, additional / 2)
    if let tone { t.foregroundStyle(tone) } else { t }
  }
}

enum FontWeight { case normal, mediumWeight, semiboldWeight, boldWeight }

extension View {
  /// Headings and buttons.
  func disp(_ s: Double, _ d: FontWeight = .semiboldWeight, line: Double? = nil, spacing: Double = 0, _ c: Color? = nil, monospacedDigits: Bool = false) -> some View {
    modifier(Typesetting(appFont: d == .boldWeight ? .displayBold : d == .mediumWeight ? .displayMedium : .displaySemibold, pointSize: s, lineHeight: line, letterSpacing: spacing, tone: c, monospacedDigits: monospacedDigits))
  }

  /// Body text.
  func txt(_ s: Double, _ d: FontWeight = .normal, line: Double? = nil, _ c: Color? = nil, monospacedDigits: Bool = false) -> some View {
    modifier(Typesetting(appFont: d == .normal ? .text : d == .mediumWeight ? .textMedium : .textSemibold, pointSize: s, lineHeight: line, letterSpacing: 0, tone: c, monospacedDigits: monospacedDigits))
  }
}
