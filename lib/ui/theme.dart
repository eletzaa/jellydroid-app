import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

/// Farben von Jellydroid, dieselben Werte wie am Fernseher.
class Farben {
  const Farben._({required this.dark, required this.ink, required this.inv, required this.dim, required this.bg, required this.ph, required this.glas, required this.rand,
    required this.blatt, required this.warm, required this.okText, required this.erText, required this.schatten, required this.schein});

  final bool dark;
  final Color ink, inv, dim, bg, ph, glas, rand, blatt, warm, okText, erText, schatten, schein;

  static const ok = Color(0xFF5FD39A), okInk = Color(0xFF0D1220), schalter = Color(0xFF2FA66F), wisch = Color(0xFF7AA7FF), weiss = Color(0xFFFFFFFF), schwarz = Color(0xFF000000);
  static const okFlaeche = Color(0x295FD39A), erFlaeche = Color(0x29FF6E64);

  /// Dunkles Glas auf Bildern, in beiden Designs gleich.
  static const bildglas = Color(0x8C141821), bildrand = Color(0x2EFFFFFF), abdunkeln = Color(0x9404060A), feld = Color(0xF7161A24), meldung = Color(0xF2282A2E);
  static const avatare = [Color(0xFF0B6B68), Color(0xFF1D3B63), Color(0xFF8A3A16), Color(0xFF3C5217), Color(0xFF6F4A12), Color(0xFF4A4D57), Color(0xFF14506E), Color(0xFF7A2146)];

  Color a(double alpha) => ink.withValues(alpha: alpha);

  static const nacht = Farben._(
    dark: true, ink: weiss, inv: Color(0xFF0D1220), dim: Color(0xC7FFFFFF), bg: Color(0xFF0D151D), ph: Color(0xFF1E2330), glas: Color(0xFF1C1F26), rand: Color(0x38FFFFFF),
    blatt: Color(0xFF1A1E29), warm: Color(0xFFFFD08A), okText: Color(0xFF9BE8AC), erText: Color(0xFFFFB4A8), schatten: schwarz, schein: Color(0x21D2C8B8),
  );
  static const tag = Farben._(
    dark: false, ink: Color(0xFF14171C), inv: weiss, dim: Color(0xB314171C), bg: Color(0xFFE4E8EC), ph: Color(0xFFC6CCD4), glas: Color(0xFFF4F6F8), rand: Color(0x1F000000),
    blatt: Color(0xFFEEF1F4), warm: Color(0xFF7A4700), okText: Color(0xFF1E6B35), erText: Color(0xFFB3261E), schatten: Color(0x40000000), schein: Color(0xBFFFFAF0),
  );

  static Farben of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<Design>()!.farben;
}

/// Gibt die Farben nach unten.
class Design extends InheritedWidget {
  const Design({super.key, required this.farben, required super.child});
  final Farben farben;

  @override
  bool updateShouldNotify(Design o) => o.farben != farben;
}

/// Uhr und Akku am oberen Rand, passend zu dem, was dahinter liegt.
class Statusleiste extends StatelessWidget {
  const Statusleiste({super.key, required this.hell, required this.child});

  /// Helle Schrift auf dunklem Grund.
  final bool hell;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: (hell ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: const Color(0x00000000), systemNavigationBarColor: const Color(0x00000000), systemNavigationBarIconBrightness: hell ? Brightness.light : Brightness.dark, systemNavigationBarContrastEnforced: false),
        child: child,
      );
}

/// Seite, die immer dunkel ist.
class Nacht extends StatelessWidget {
  const Nacht({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Statusleiste(hell: true, child: Design(farben: Farben.nacht, child: child));
}

/// Maße, die in mehreren Bausteinen vorkommen.
class Mass {
  static const rand = 20.0, luecke = 12.0, kasten = 26.0, bild = 16.0, zeile = 54.0;

  /// Kleinste Tippfläche und größte Breite von Formularen auf Tablets.
  static const tipp = 48.0, schmal = 600.0;

  /// Radius der Bildschirmecken am iPhone. iOS verrät ihn nicht, deshalb nach der Größe des Bildschirms. Neue Größen bekommen den Wert der neuesten Geräte.
  static double ecke(Size s) => switch ((s.shortestSide.round(), s.longestSide.round())) {
        (375, 812) || (414, 896) => 40,
        (390, 844) => 47,
        (428, 926) => 53,
        (393, 852) || (430, 932) => 55,
        (_, <= 736) || (>= 560, _) => 46,
        _ => 62,
      };
}

class Zeit {
  static const druck = Duration(milliseconds: 140), raus = Duration(milliseconds: 180), kurz = Duration(milliseconds: 240), feder = Duration(milliseconds: 400);
  static const weich = Cubic(.23, 1, .32, 1);
  static const federn = _Feder();

  static bool ruhig(BuildContext c) => MediaQuery.maybeDisableAnimationsOf(c) ?? false;
  static Duration von(BuildContext c, Duration d) => ruhig(c) ? Duration.zero : d;
}

/// Feder mit Steifigkeit 400 und Dämpfung 28 auf 400 ms.
class _Feder extends Curve {
  const _Feder();
  static const _w = [0.0, .066, .217, .397, .574, .726, .846, .933, .991, 1.025, 1.042, 1.046, 1.043, 1.036, 1.028, 1.02, 1.013, 1.007, 1.003, 1.0, 1.0];
  @override
  double transformInternal(double t) {
    final x = t * (_w.length - 1), i = x.floor().clamp(0, _w.length - 2);
    return _w[i] + (_w[i + 1] - _w[i]) * (x - i);
  }
}

/// Überschriften und Knöpfe.
TextStyle disp(double size, {FontWeight w = FontWeight.w600, double? line, double spacing = 0, Color? color, bool ziffern = false}) => TextStyle(
      fontFamily: 'Display', fontSize: size, fontWeight: w, height: line == null ? null : line / size, letterSpacing: spacing * size, color: color,
      fontFeatures: ziffern ? const [FontFeature.tabularFigures()] : null, decoration: TextDecoration.none,
    );

/// Fließtext.
TextStyle txt(double size, {FontWeight w = FontWeight.w400, double? line, Color? color, bool ziffern = false}) => TextStyle(
      fontFamily: 'Text', fontSize: size, fontWeight: w, height: line == null ? null : line / size, color: color, letterSpacing: 0,
      fontFeatures: ziffern ? const [FontFeature.tabularFigures()] : null, decoration: TextDecoration.none,
    );
