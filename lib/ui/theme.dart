import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

/// Colours of Jellydroid, the same values as on the TV.
class Palette {
  const Palette._({required this.dark, required this.ink, required this.inv, required this.dim, required this.bg, required this.ph, required this.glass, required this.border,
    required this.sheet, required this.warm, required this.okText, required this.errText, required this.shadow, required this.glow});

  final bool dark;
  final Color ink, inv, dim, bg, ph, glass, border, sheet, warm, okText, errText, shadow, glow;

  static const ok = Color(0xFF5FD39A), okInk = Color(0xFF0D1220), toggle = Color(0xFF2FA66F), swipe = Color(0xFF7AA7FF), white = Color(0xFFFFFFFF), black = Color(0xFF000000);
  static const okFill = Color(0x295FD39A), errFill = Color(0x29FF6E64);

  /// Dark glass on pictures, the same in both designs.
  static const imageGlass = Color(0x8C141821), imageBorder = Color(0x2EFFFFFF), scrim = Color(0x9404060A), panel = Color(0xF7161A24), notice = Color(0xF2282A2E);
  static const avatars = [Color(0xFF0B6B68), Color(0xFF1D3B63), Color(0xFF8A3A16), Color(0xFF3C5217), Color(0xFF6F4A12), Color(0xFF4A4D57), Color(0xFF14506E), Color(0xFF7A2146)];

  Color a(double alpha) => ink.withValues(alpha: alpha);

  static const night = Palette._(
    dark: true, ink: white, inv: Color(0xFF0D1220), dim: Color(0xC7FFFFFF), bg: Color(0xFF0D151D), ph: Color(0xFF1E2330), glass: Color(0xFF1C1F26), border: Color(0x38FFFFFF),
    sheet: Color(0xFF1A1E29), warm: Color(0xFFFFD08A), okText: Color(0xFF9BE8AC), errText: Color(0xFFFFB4A8), shadow: black, glow: Color(0x21D2C8B8),
  );
  static const day = Palette._(
    dark: false, ink: Color(0xFF14171C), inv: white, dim: Color(0xB314171C), bg: Color(0xFFE4E8EC), ph: Color(0xFFC6CCD4), glass: Color(0xFFF4F6F8), border: Color(0x1F000000),
    sheet: Color(0xFFEEF1F4), warm: Color(0xFF7A4700), okText: Color(0xFF1E6B35), errText: Color(0xFFB3261E), shadow: Color(0x40000000), glow: Color(0xBFFFFAF0),
  );

  static Palette of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<Design>()!.colors;
}

/// Passes the colours down.
class Design extends InheritedWidget {
  const Design({super.key, required this.colors, required super.child});
  final Palette colors;

  @override
  bool updateShouldNotify(Design o) => o.colors != colors;
}

/// Clock and battery at the top edge, matching what is behind them.
class StatusBarStyle extends StatelessWidget {
  const StatusBarStyle({super.key, required this.light, required this.child});

  /// Light text on a dark background.
  final bool light;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: (light ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: const Color(0x00000000), systemNavigationBarColor: const Color(0x00000000), systemNavigationBarIconBrightness: light ? Brightness.light : Brightness.dark, systemNavigationBarContrastEnforced: false),
        child: child,
      );
}

/// Page that is always dark.
class DarkPage extends StatelessWidget {
  const DarkPage({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => StatusBarStyle(light: true, child: Design(colors: Palette.night, child: child));
}

/// Sizes used in several components.
class Sizes {
  static const margin = 20.0, gap = 12.0, box = 26.0, image = 16.0, row = 54.0;

  /// Smallest tap area and largest width of forms on tablets.
  static const tapArea = 48.0, formWidth = 600.0;

  /// Radius of the screen corners on the iPhone. iOS does not tell, so it goes by the screen size. New sizes get the value of the latest devices.
  static double screenCorner(Size s) => switch ((s.shortestSide.round(), s.longestSide.round())) {
        (375, 812) || (414, 896) => 40,
        (390, 844) => 47,
        (428, 926) => 53,
        (393, 852) || (430, 932) => 55,
        (_, <= 736) || (>= 560, _) => 46,
        _ => 62,
      };
}

class Motion {
  static const press = Duration(milliseconds: 140), exit = Duration(milliseconds: 180), short = Duration(milliseconds: 240), spring = Duration(milliseconds: 400);
  static const ease = Cubic(.23, 1, .32, 1);
  static const springCurve = _SpringCurve();

  static bool reduced(BuildContext c) => MediaQuery.maybeDisableAnimationsOf(c) ?? false;
  static Duration of(BuildContext c, Duration d) => reduced(c) ? Duration.zero : d;
}

/// Spring with stiffness 400 and damping 28 over 400 ms.
class _SpringCurve extends Curve {
  const _SpringCurve();
  static const _w = [0.0, .066, .217, .397, .574, .726, .846, .933, .991, 1.025, 1.042, 1.046, 1.043, 1.036, 1.028, 1.02, 1.013, 1.007, 1.003, 1.0, 1.0];
  @override
  double transformInternal(double t) {
    final x = t * (_w.length - 1), i = x.floor().clamp(0, _w.length - 2);
    return _w[i] + (_w[i + 1] - _w[i]) * (x - i);
  }
}

/// Headings and buttons.
TextStyle disp(double size, {FontWeight w = FontWeight.w600, double? line, double spacing = 0, Color? color, bool tabular = false}) => TextStyle(
      fontFamily: 'Display', fontSize: size, fontWeight: w, height: line == null ? null : line / size, letterSpacing: spacing * size, color: color,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null, decoration: TextDecoration.none,
    );

/// Body text.
TextStyle txt(double size, {FontWeight w = FontWeight.w400, double? line, Color? color, bool tabular = false}) => TextStyle(
      fontFamily: 'Text', fontSize: size, fontWeight: w, height: line == null ? null : line / size, color: color, letterSpacing: 0,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null, decoration: TextDecoration.none,
    );
