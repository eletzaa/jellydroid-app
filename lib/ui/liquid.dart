import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'icons.dart';

// Bedienelemente von iOS 26 selbst: Glas, runde Knöpfe und die Leiste mit der wandernden Linse.
// Nur benutzen, wenn Native.glas gesetzt ist.

const _codec = StandardMessageCodec();
final _tippen = {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)};
// Nach 150 ms gehört die Berührung dem Knopf, davor kann sie noch zum Rollen werden (gleiche Grenzen in Glas.swift)
final _halten = {Factory<OneSequenceGestureRecognizer>(() => LongPressGestureRecognizer(duration: const Duration(milliseconds: 150)))};

/// Gemeinsamer Teil von Knopf und Leiste: Symbole als Bild laden, Zustand schicken, Tippen melden.
abstract class _NativState<T extends StatefulWidget> extends State<T> {
  MethodChannel? _kanal;
  Map<String, Uint8List>? _bilder;
  Map<String, Object?>? _zuletzt;
  double _dpr = 0;

  String get art;
  bool get tippbar => true;

  /// Reagiert sofort und lässt die Seite trotzdem rollen.
  bool get rollbar => false;
  List<(String, double)> get symbole => const [];
  Map<String, Object?> zustand(Map<String, Uint8List> bilder);
  void getippt(int n) {}
  void gehalten() {}

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = MediaQuery.devicePixelRatioOf(context);
    if (d == _dpr) return;
    _dpr = d;
    _laden();
  }

  @override
  void didUpdateWidget(T alt) {
    super.didUpdateWidget(alt);
    _laden();
  }

  Future<void> _laden() async {
    final s = symbole;
    final fertig = {for (final (n, g) in s) n: Ic.fertig(n, g, _dpr)};
    if (fertig.values.every((b) => b != null)) {
      _bilder = fertig.cast<String, Uint8List>();
    } else {
      final b = {for (final (n, g) in s) n: await Ic.png(n, g, _dpr)};
      if (!mounted || !listEquals(s, symbole)) return;
      setState(() => _bilder = b);
    }
    _schicken();
  }

  void _schicken() {
    final w = _werte;
    if (_kanal == null || _gleich(w, _zuletzt)) return;
    _zuletzt = w;
    _kanal!.invokeMethod('set', w).ignore();
  }

  static bool _gleich(Map<String, Object?> a, Map<String, Object?>? b) =>
      b != null && a.length == b.length && a.entries.every((e) => e.value is List ? listEquals(e.value as List, b[e.key] as List?) : e.value == b[e.key]);

  Map<String, Object?> get _werte => {...zustand(_bilder!), 'dpr': _dpr};

  bool get _rollt {
    for (var s = context.findAncestorStateOfType<ScrollableState>(); s != null; s = s.context.findAncestorStateOfType<ScrollableState>()) {
      if (s.position.isScrollingNotifier.value) return true;
    }
    return false;
  }

  Widget nativ() => _bilder == null
      ? const SizedBox.expand()
      : UiKitView(
          viewType: 'jellydroid/$art', gestureRecognizers: !tippbar ? const {} : rollbar ? _halten : _tippen, gestureBlockingPolicy: rollbar ? UiKitViewGestureBlockingPolicy.doNotBlockGesture : UiKitViewGestureBlockingPolicy.fallbackToPluginDefault, hitTestBehavior: tippbar ? PlatformViewHitTestBehavior.opaque : PlatformViewHitTestBehavior.transparent,
          creationParams: _zuletzt = _werte, creationParamsCodec: _codec,
          onPlatformViewCreated: (id) {
            _kanal = MethodChannel('jellydroid/$art/$id')
              ..setMethodCallHandler((c) async {
                if (!mounted) return;
                if (c.method == 'lang') return gehalten();
                if (c.method != 'tipp') return;
                if (!rollbar || !_rollt) getippt(c.arguments as int);
                _zuletzt = rollbar ? null : _zuletzt;
                if (rollbar) _schicken();
              });
            _schicken();
          },
        );

  @override
  void dispose() {
    _kanal?.setMethodCallHandler(null);
    super.dispose();
  }
}

/// Glas als Fläche, [farbe] tönt es. Berührungen gehen an Flutter.
class Glasbild extends StatefulWidget {
  const Glasbild({super.key, required this.r, required this.dunkel, this.farbe, this.klar = false});
  final double r;
  final bool dunkel, klar;
  final Color? farbe;

  @override
  State<Glasbild> createState() => _GlasbildState();
}

class _GlasbildState extends _NativState<Glasbild> {
  @override
  String get art => 'glas';
  @override
  bool get tippbar => false;
  @override
  Map<String, Object?> zustand(Map<String, Uint8List> b) => {'r': widget.r, 'dunkel': widget.dunkel, 'farbe': widget.farbe?.toARGB32(), 'klar': widget.klar};

  @override
  Widget build(BuildContext context) => nativ();
}

/// Schalter von iOS. Die ganze Zeile legt ihn auch um.
class GlasSchalter extends StatefulWidget {
  const GlasSchalter(this.an, {super.key, required this.dunkel, required this.farbe, required this.onChange});
  final bool an, dunkel;
  final ValueChanged<bool> onChange;
  final Color farbe;

  @override
  State<GlasSchalter> createState() => _GlasSchalterState();
}

class _GlasSchalterState extends _NativState<GlasSchalter> {
  @override
  String get art => 'glasschalter';
  @override
  bool get rollbar => true;
  @override
  void getippt(int n) => widget.onChange(n == 1);
  @override
  Map<String, Object?> zustand(Map<String, Uint8List> b) => {'an': widget.an, 'dunkel': widget.dunkel, 'farbe': widget.farbe.toARGB32()};

  @override
  Widget build(BuildContext context) => SizedBox(width: 64, height: 32, child: nativ());
}

/// Umschalter von iOS mit gleitender Glaslinse.
class GlasWahl extends StatefulWidget {
  const GlasWahl(this.namen, {super.key, required this.cur, required this.onTap, required this.dunkel});
  final List<String> namen;
  final int cur;
  final ValueChanged<int> onTap;
  final bool dunkel;

  @override
  State<GlasWahl> createState() => _GlasWahlState();
}

class _GlasWahlState extends _NativState<GlasWahl> {
  @override
  String get art => 'glaswahl';
  @override
  Map<String, Object?> zustand(Map<String, Uint8List> b) => {'namen': widget.namen, 'cur': widget.cur, 'dunkel': widget.dunkel};
  @override
  void getippt(int n) => widget.onTap(n);

  @override
  Widget build(BuildContext context) => nativ();
}

/// Weicher Rand oben. BackdropFilter wirkt nicht über Ansichten von iOS, deshalb zeichnet ihn iOS selbst.
class Glasrand extends StatefulWidget {
  const Glasrand(this.t, {super.key, required this.farbe, required this.orte, required this.deckung});
  final double t;
  final Color farbe;
  final List<double> orte, deckung;

  @override
  State<Glasrand> createState() => _GlasrandState();
}

class _GlasrandState extends _NativState<Glasrand> {
  @override
  String get art => 'glasrand';
  @override
  bool get tippbar => false;
  @override
  Map<String, Object?> zustand(Map<String, Uint8List> b) => {'t': widget.t, 'farbe': widget.farbe.toARGB32(), 'orte': widget.orte, 'deckung': widget.deckung};

  @override
  Widget build(BuildContext context) => nativ();
}

/// Knopf aus Glas. [child] gibt nur die Größe vor, gezeichnet wird alles von iOS.
/// Beim Drücken wächst er über seinen Rand, dafür ist die Ansicht etwas größer.
class GlasTaste extends StatefulWidget {
  const GlasTaste(this.label, {
    super.key, required this.child, required this.dunkel, this.icon, this.ic = 20, this.kreis = 0, this.um = false, this.hinten = false, this.text, this.groesse = 16, this.w = FontWeight.w600,
    this.links = 0, this.rechts = 0, this.abstand = 0, this.mitte = false, this.anfang = false, this.r, this.farbe, this.schriftfarbe, this.busy = false, this.gewaehlt = false, this.onTap, this.onLong,
  });
  final String label;
  final String? icon, text;

  /// [kreis]: Durchmesser der Fläche hinter dem Symbol. [r]: Radius, sonst Kapsel.
  final double ic, kreis, groesse, links, rechts, abstand;
  final double? r;
  final FontWeight w;

  /// [um] dreht das Symbol, [hinten] setzt es hinter den Text, [mitte] zentriert den Text im Rest, [anfang] beginnt links.
  final bool dunkel, um, hinten, mitte, anfang, busy, gewaehlt;
  final Color? farbe, schriftfarbe;
  final VoidCallback? onTap, onLong;
  final Widget child;

  static const luft = 10.0;

  @override
  State<GlasTaste> createState() => _GlasTasteState();
}

class _GlasTasteState extends _NativState<GlasTaste> {
  @override
  String get art => 'glastaste';
  @override
  bool get rollbar => true;
  @override
  List<(String, double)> get symbole => [if (widget.icon != null) (widget.icon!, widget.ic)];
  @override
  Map<String, Object?> zustand(Map<String, Uint8List> b) {
    final w = widget;
    return {
      'bild': b[w.icon], 'name': '${w.icon}${w.um}', 'label': w.label, 'dunkel': w.dunkel, 'an': w.onTap != null || w.busy, 'luft': GlasTaste.luft, 'kreis': w.kreis, 'um': w.um, 'hinten': w.hinten,
      'text': w.text, 'schrift': w.w == FontWeight.w500 ? 'inter_display_medium' : 'inter_display_semibold', 'groesse': MediaQuery.textScalerOf(context).scale(w.groesse),
      'links': w.links, 'rechts': w.rechts, 'abstand': w.abstand, 'mitte': w.mitte, 'anfang': w.anfang, 'r': w.r, 'farbe': w.farbe?.toARGB32(), 'schriftfarbe': w.schriftfarbe?.toARGB32(), 'busy': w.busy, 'gewaehlt': w.gewaehlt, 'lang': w.onLong != null,
    };
  }

  @override
  void getippt(int n) {
    if (widget.busy || widget.onTap == null) return;
    HapticFeedback.selectionClick();
    widget.onTap!();
  }

  @override
  void gehalten() {
    HapticFeedback.mediumImpact();
    widget.onLong?.call();
  }

  // Die Luft um den Knopf gehört nicht zur Tippfläche, sonst verdeckt sie den Nachbarn
  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, fit: StackFit.passthrough, children: [
        IgnorePointer(child: ExcludeSemantics(child: Opacity(opacity: 0, child: widget.child))),
        Positioned(left: -GlasTaste.luft, right: -GlasTaste.luft, top: -GlasTaste.luft, bottom: -GlasTaste.luft, child: nativ()),
      ]);
}

/// Leiste unten: die Tableiste von iOS.
class GlasTabs extends StatefulWidget {
  const GlasTabs(this.tabs, {super.key, required this.cur, required this.onTap, required this.dunkel, required this.farbe});
  final List<(String, String)> tabs;
  final int cur;
  final ValueChanged<int> onTap;
  final bool dunkel;
  final Color farbe;

  @override
  State<GlasTabs> createState() => _GlasTabsState();
}

class _GlasTabsState extends _NativState<GlasTabs> {
  @override
  String get art => 'glastabs';
  @override
  List<(String, double)> get symbole => [for (final (_, ic) in widget.tabs) (ic, 25)];
  @override
  Map<String, Object?> zustand(Map<String, Uint8List> b) =>
      {'namen': [for (final (l, _) in widget.tabs) l], 'bilder': [for (final (_, ic) in widget.tabs) b[ic]], 'cur': widget.cur, 'dunkel': widget.dunkel, 'farbe': widget.farbe.toARGB32()};
  @override
  void getippt(int n) => widget.onTap(n);

  @override
  Widget build(BuildContext context) => nativ();
}
