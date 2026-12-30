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

/// Gemeinsamer Teil von Knopf und Leiste: Symbole als Bild laden, Zustand schicken, Tippen melden.
abstract class _NativState<T extends StatefulWidget> extends State<T> {
  MethodChannel? _kanal;
  Map<String, Uint8List>? _bilder;
  Map<String, Object?>? _zuletzt;
  double _dpr = 0;

  String get art;
  bool get tippbar => true;
  List<(String, double)> get symbole => const [];
  Map<String, Object?> zustand(Map<String, Uint8List> bilder);
  void getippt(int n) {}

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

  Widget nativ() => _bilder == null
      ? const SizedBox.expand()
      : UiKitView(
          viewType: 'jellydroid/$art', gestureRecognizers: tippbar ? _tippen : const {}, hitTestBehavior: tippbar ? PlatformViewHitTestBehavior.opaque : PlatformViewHitTestBehavior.transparent,
          creationParams: _zuletzt = _werte, creationParamsCodec: _codec,
          onPlatformViewCreated: (id) {
            _kanal = MethodChannel('jellydroid/$art/$id')
              ..setMethodCallHandler((c) async {
                if (mounted && c.method == 'tipp') getippt(c.arguments as int);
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

/// Schalter von iOS. Umgelegt wird er über die ganze Zeile.
class GlasSchalter extends StatefulWidget {
  const GlasSchalter(this.an, {super.key, required this.dunkel, required this.farbe});
  final bool an, dunkel;
  final Color farbe;

  @override
  State<GlasSchalter> createState() => _GlasSchalterState();
}

class _GlasSchalterState extends _NativState<GlasSchalter> {
  @override
  String get art => 'glasschalter';
  @override
  bool get tippbar => false;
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

/// Runder Glasknopf. Beim Drücken wächst er über seinen Rand, dafür ist die Ansicht etwas größer.
class GlasTaste extends StatefulWidget {
  const GlasTaste(this.icon, this.label, {super.key, required this.size, required this.ic, required this.dunkel, this.onTap});
  final String icon, label;
  final double size, ic;
  final bool dunkel;
  final VoidCallback? onTap;

  static const luft = 10.0;

  @override
  State<GlasTaste> createState() => _GlasTasteState();
}

class _GlasTasteState extends _NativState<GlasTaste> {
  @override
  String get art => 'glastaste';
  @override
  List<(String, double)> get symbole => [(widget.icon, widget.ic)];
  @override
  Map<String, Object?> zustand(Map<String, Uint8List> b) =>
      {'bild': b[widget.icon], 'name': widget.icon, 'label': widget.label, 'dunkel': widget.dunkel, 'an': widget.onTap != null, 'luft': GlasTaste.luft};
  @override
  void getippt(int n) {
    HapticFeedback.selectionClick();
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.size + 2 * GlasTaste.luft;
    // Die Luft um den Knopf gehört nicht zur Tippfläche, sonst verdeckt sie den Nachbarn
    return SizedBox.square(dimension: widget.size, child: OverflowBox(minWidth: g, maxWidth: g, minHeight: g, maxHeight: g, child: nativ()));
  }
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

/// In Kopfzeilen sind runde Knöpfe aus Glas.
class Glaskopf extends InheritedWidget {
  const Glaskopf({super.key, required super.child});
  static bool da(BuildContext c) => c.dependOnInheritedWidgetOfExactType<Glaskopf>() != null;
  @override
  bool updateShouldNotify(Glaskopf o) => false;
}
