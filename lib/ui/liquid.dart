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

/// Glas als Fläche. Berührungen gehen an Flutter.
class Glasbild extends StatelessWidget {
  const Glasbild({super.key, required this.r, required this.dunkel});
  final double r;
  final bool dunkel;

  @override
  Widget build(BuildContext context) => UiKitView(
        key: ValueKey(dunkel), viewType: 'jellydroid/glas', hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        creationParams: {'r': r, 'dunkel': dunkel}, creationParamsCodec: _codec,
      );
}

/// Gemeinsamer Teil von Knopf und Leiste: Symbole als Bild laden, Zustand schicken, Tippen melden.
abstract class _NativState<T extends StatefulWidget> extends State<T> {
  MethodChannel? _kanal;
  Map<String, Uint8List>? _bilder;
  double _dpr = 0;

  String get art;
  List<(String, double)> get symbole;
  Map<String, Object?> zustand(Map<String, Uint8List> bilder);
  void getippt(int n);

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
    _kanal?.invokeMethod('set', _werte).ignore();
  }

  Map<String, Object?> get _werte => {...zustand(_bilder!), 'dpr': _dpr};

  Widget nativ() => _bilder == null
      ? const SizedBox.expand()
      : UiKitView(
          viewType: 'jellydroid/$art', gestureRecognizers: _tippen, creationParams: _werte, creationParamsCodec: _codec,
          onPlatformViewCreated: (id) {
            _kanal = MethodChannel('jellydroid/$art/$id')
              ..setMethodCallHandler((c) async {
                if (mounted && c.method == 'tipp') getippt(c.arguments as int);
              })
              ..invokeMethod('set', _werte).ignore();
          },
        );

  @override
  void dispose() {
    _kanal?.setMethodCallHandler(null);
    super.dispose();
  }
}

/// Runder Glasknopf. Beim Drücken wächst er über seinen Rand, dafür ist die Ansicht etwas größer.
class GlasTaste extends StatefulWidget {
  const GlasTaste(this.icon, this.label, {super.key, required this.size, required this.ic, required this.dunkel, required this.farbe, this.onTap});
  final String icon, label;
  final double size, ic;
  final bool dunkel;
  final Color farbe;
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
      {'bild': b[widget.icon], 'name': widget.icon, 'label': widget.label, 'dunkel': widget.dunkel, 'farbe': widget.farbe.toARGB32(), 'an': widget.onTap != null, 'luft': GlasTaste.luft};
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
