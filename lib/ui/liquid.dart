import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'icons.dart';
import 'theme.dart';

// Bedienelemente von iOS 26 selbst: Glas, runde Knöpfe und die Leiste mit der wandernden Linse.
// Nur benutzen, wenn Native.glas gesetzt ist.

const _codec = StandardMessageCodec();
final _tippen = {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)};
// Nach 300 ms gehört die Berührung dem Knopf, davor kann sie noch zum Rollen werden (gleiche Grenzen in Glas.swift)
final _halten = {Factory<OneSequenceGestureRecognizer>(() => LongPressGestureRecognizer(duration: const Duration(milliseconds: 300)))};

/// Zahl der Vollbilder über den Hauptseiten, einschließlich der gerade verschwindenden.
final vollbilder = ValueNotifier(0);

/// Gemeinsamer Teil von Knopf und Leiste: Symbole als Bild laden, Zustand schicken, Tippen melden.
abstract class _NativState<T extends StatefulWidget> extends State<T> {
  MethodChannel? _kanal;
  Map<String, Uint8List>? _bilder;
  Map<String, Object?>? _zuletzt;
  double _dpr = 0;
  Route<dynamic>? _route;
  Animation<double>? _rein, _raus;
  bool _drin = false, _unten = false, _sicht = false, _da = false, _steht = false;

  /// 2: Ersatz liegt noch darunter, 1: er blendet aus, 0: weg.
  int _warm = 0;
  Timer? _uhr;

  String get art;
  bool get tippbar => true;

  /// Reagiert sofort und lässt die Seite trotzdem rollen.
  bool get rollbar => false;

  /// iOS ändert den Zustand beim Tippen selbst, danach gilt wieder der von Flutter.
  bool get gleicht => rollbar;

  /// Glas ist beim Erscheinen kurz fast schwarz. So lange zeigt iOS es nicht, und der Ersatz bleibt darunter (Zeiten wie waerme in Glas.swift).
  /// Knöpfe verdecken es selbst.
  bool get waermt => false;
  List<(String, double)> get symbole => const [];
  Map<String, Object?> zustand(Map<String, Uint8List> bilder);
  void getippt(int n) {}
  void gehalten(int n) {}

  /// Dasselbe von Flutter gezeichnet, solange die Seite wechselt.
  Widget ersatz(BuildContext context);

  // Ansichten von iOS unter einer hereinfahrenden Seite zwingen Flutter, für jede eine eigene Ebene in Bildschirmgröße
  // darüberzulegen. Das ruckelt und lässt Streifen aus. Deshalb sind sie nur auf der ruhenden, obersten Seite zu sehen.
  void _verfolge() {
    final r = ModalRoute.of(context);
    if (r == _route && _da) return;
    _loese();
    _da = true;
    _route = r;
    if (r is PageRoute) {
      _unten = r.isFirst || r.navigator != Navigator.maybeOf(context, rootNavigator: true);
      (_rein = r.animation)?.addStatusListener(_status);
      (_raus = r.secondaryAnimation)?.addStatusListener(_status);
      vollbilder.addListener(_pruefe);
    }
    _sicht = _frei();
  }

  void _loese() {
    _rein?.removeStatusListener(_status);
    _raus?.removeStatusListener(_status);
    vollbilder.removeListener(_pruefe);
    _rein = _raus = null;
  }

  bool _frei() {
    if (_route is! PageRoute) return true;
    final s = _rein?.status;
    _drin = _drin || s == null || s == AnimationStatus.completed || s == AnimationStatus.reverse;
    return _drin && (_raus?.isDismissed ?? true) && !(_unten && vollbilder.value > 0);
  }

  void _status(AnimationStatus _) => _pruefe();

  void _waerme() {
    _uhr?.cancel();
    if (!waermt) return;
    setState(() => _warm = 2);
    _uhr = Timer(const Duration(milliseconds: 720), () {
      setState(() => _warm = 1);
      _uhr = Timer(const Duration(milliseconds: 170), () => setState(() => _warm = 0));
    });
  }

  void _pruefe() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _pruefe());
      return;
    }
    final s = _frei();
    if (s == _sicht) return;
    setState(() => _sicht = s);
    if (s && _steht) _waerme();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _verfolge();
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
      b != null && a.length == b.length && a.entries.every((e) => _selbe(e.value, b[e.key]));

  static bool _selbe(Object? a, Object? b) => switch ((a, b)) {
        (final Uint8List x, final Uint8List y) => identical(x, y) || listEquals(x, y),
        (final List x, final List y) => x.length == y.length && x.indexed.every((e) => _selbe(e.$2, y[e.$1])),
        (final Map<String, Object?> x, final Map<String, Object?> y) => _gleich(x, y),
        _ => a == b,
      };

  Map<String, Object?> get _werte => {...zustand(_bilder!), 'dpr': _dpr};

  bool get _rollt {
    for (var s = context.findAncestorStateOfType<ScrollableState>(); s != null; s = s.context.findAncestorStateOfType<ScrollableState>()) {
      if (s.position.isScrollingNotifier.value) return true;
    }
    return false;
  }

  Widget nativ() => Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
        if (!_sicht || !_steht || _warm > 0) AnimatedOpacity(key: const ValueKey(1), opacity: _sicht && _steht && _warm == 1 ? 0 : 1, duration: Duration(milliseconds: _warm == 1 ? 150 : 0), child: ersatz(context)),
        // Durchsichtig bleibt die Ansicht bestehen, liegt aber nicht mehr im Bild
        if (_bilder != null && (_sicht || _kanal != null)) Opacity(key: const ValueKey(0), opacity: _sicht ? 1 : 0, child: _ansicht()),
      ]);

  Widget _ansicht() => UiKitView(
          viewType: 'jellydroid/$art', gestureRecognizers: !tippbar ? const {} : rollbar ? _halten : _tippen, gestureBlockingPolicy: rollbar ? UiKitViewGestureBlockingPolicy.doNotBlockGesture : UiKitViewGestureBlockingPolicy.fallbackToPluginDefault, hitTestBehavior: tippbar ? PlatformViewHitTestBehavior.opaque : PlatformViewHitTestBehavior.transparent,
          creationParams: _kanal == null ? _zuletzt = _werte : _zuletzt, creationParamsCodec: _codec,
          onPlatformViewCreated: (id) {
            _kanal = MethodChannel('jellydroid/$art/$id')
              ..setMethodCallHandler((c) async {
                if (!mounted) return;
                if (c.method == 'lang') return gehalten(c.arguments as int);
                if (c.method != 'tipp') return;
                if (!rollbar || !_rollt) getippt(c.arguments as int);
                if (!gleicht) return;
                // Erst nach dem Neuzeichnen, sonst springt iOS kurz auf den alten Stand zurück
                await SchedulerBinding.instance.endOfFrame;
                if (!mounted) return;
                _zuletzt = null;
                _schicken();
              });
            _schicken();
            SchedulerBinding.instance.addPostFrameCallback((_) => SchedulerBinding.instance.scheduleFrameCallback((_) {
              if (!mounted) return;
              setState(() => _steht = true);
              _waerme();
            }));
          },
        );

  @override
  void dispose() {
    _loese();
    _uhr?.cancel();
    _kanal?.setMethodCallHandler(null);
    super.dispose();
  }
}

/// Getöntes Glas ist satter und dunkler als seine Farbe, am iPhone gemessen. Gleich wie glasfarbe in Glas.swift.
Color glasfarbe(Color c) {
  final h = HSVColor.fromColor(c), s = h.saturation;
  return h.withSaturation(math.min(1, s * 1.26)).withValue(h.value * (1 - .32 * s)).toColor();
}

/// Fläche, die dem Glas im Stand gleicht. Über Bildern ist es fast durchsichtig.
class _Flach extends StatelessWidget {
  const _Flach({this.r, required this.dunkel, this.farbe, this.child});
  final double? r;
  final bool dunkel;
  final Color? farbe;
  final Widget? child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: ShapeDecoration(
          color: farbe == null ? Farben.weiss.withValues(alpha: dunkel ? .09 : .45) : glasfarbe(farbe!),
          shape: r == null
              ? StadiumBorder(side: BorderSide(color: farbe == null ? (dunkel ? Farben.nacht : Farben.tag).a(.12) : const Color(0x00000000)))
              : RoundedRectangleBorder(borderRadius: BorderRadius.circular(r!), side: BorderSide(color: farbe == null ? (dunkel ? Farben.nacht : Farben.tag).a(.12) : const Color(0x00000000))),
        ),
        child: child,
      );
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
  Widget ersatz(BuildContext context) => _Flach(r: widget.r, dunkel: widget.dunkel, farbe: widget.farbe);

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
  // Nicht rollbar: Sonst melden der Schalter und seine Zeile denselben Tipp
  @override
  bool get gleicht => true;
  @override
  void getippt(int n) => widget.onChange(n == 1);
  @override
  Map<String, Object?> zustand(Map<String, Uint8List> b) => {'an': widget.an, 'dunkel': widget.dunkel, 'farbe': widget.farbe.toARGB32()};
  @override
  Widget ersatz(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: DecoratedBox(
          decoration: ShapeDecoration(shape: const StadiumBorder(), color: widget.an ? widget.farbe : (widget.dunkel ? Farben.nacht : Farben.tag).a(.3)),
          child: Align(alignment: widget.an ? Alignment.centerRight : Alignment.centerLeft, child: Container(margin: const EdgeInsets.all(2), width: 38, decoration: const ShapeDecoration(shape: StadiumBorder(), color: Farben.weiss))),
        ),
      );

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
  Widget ersatz(BuildContext context) {
    final f = widget.dunkel ? Farben.nacht : Farben.tag;
    return DecoratedBox(
      decoration: ShapeDecoration(shape: const StadiumBorder(), color: f.a(.12)),
      child: Row(children: [
        for (final (i, n) in widget.namen.indexed)
          Expanded(child: Container(margin: const EdgeInsets.all(3), alignment: Alignment.center, decoration: ShapeDecoration(shape: const StadiumBorder(), color: f.a(i == widget.cur ? .22 : 0)), child: Text(n, maxLines: 1, style: disp(14, line: 18, color: f.ink)))),
      ]),
    );
  }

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
  Widget ersatz(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: widget.orte, colors: [for (final d in widget.deckung) widget.farbe.withValues(alpha: d * widget.t)])),
      );

  @override
  Widget build(BuildContext context) => nativ();
}

/// Knöpfe aus Glas, die beieinander liegen. iOS zeichnet sie in einem gemeinsamen Behälter, nur darin fließen sie ineinander, wenn man sie übereinander zieht.
class GlasGruppe extends StatefulWidget {
  const GlasGruppe({super.key, required this.child});
  final Widget child;

  /// Beim Drücken wächst ein Knopf über seinen Rand, dafür ist die Ansicht etwas größer.
  static const luft = 10.0;

  @override
  State<GlasGruppe> createState() => _GlasGruppeState();
}

class _InGruppe extends InheritedWidget {
  const _InGruppe(this.gruppe, this.zeigt, {required super.child});
  final _GlasGruppeState gruppe;

  /// iOS zeigt die Knöpfe, sonst zeichnet sie Flutter.
  final bool zeigt;
  @override
  bool updateShouldNotify(_InGruppe o) => o.zeigt != zeigt || o.gruppe != gruppe;
}

class _GlasGruppeState extends _NativState<GlasGruppe> {
  final _tasten = <_TasteState>{};
  final _inhalt = GlobalKey();
  Map<int, Rect> _orte = {};
  bool _misst = false;

  @override
  String get art => 'glasgruppe';
  @override
  bool get rollbar => true;
  @override
  List<(String, double)> get symbole => [
        for (final t in _tasten)
          if (t.widget.t.icon != null) (t.widget.t.icon!, t.widget.t.ic),
      ];
  @override
  Map<String, Object?> zustand(Map<String, Uint8List> b) => {
        'dunkel': _tasten.every((t) => t.widget.t.dunkel),
        'tasten': [
          for (final t in _tasten)
            if (_orte[t.id] case final o?) {...t.zustand(b), 'x': o.left + GlasGruppe.luft, 'y': o.top + GlasGruppe.luft, 'w': o.width, 'h': o.height},
        ],
      };

  _TasteState? _von(int id) => _tasten.where((t) => t.id == id).firstOrNull;
  @override
  void getippt(int n) => _von(n)?.getippt();
  @override
  void gehalten(int n) => _von(n)?.gehalten();
  @override
  Widget ersatz(BuildContext context) => const SizedBox.shrink();

  void _dazu(_TasteState t) => _tasten.add(t);
  void _weg(_TasteState t) {
    _tasten.remove(t);
    _messen();
  }

  /// Nach dem Bild nachsehen, wo die Knöpfe liegen und wie sie aussehen.
  void _messen() {
    if (_misst) return;
    _misst = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _misst = false;
      final g = mounted ? _inhalt.currentContext?.findRenderObject() : null;
      if (g is! RenderBox || !g.attached) return;
      final erste = _orte.isEmpty;
      _orte = {
        for (final t in _tasten)
          if (t.mounted)
            if (t.context.findRenderObject() case final RenderBox b when b.attached && b.hasSize) t.id: b.localToGlobal(Offset.zero, ancestor: g) & b.size,
      };
      _laden();
      if (erste && _orte.isNotEmpty) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) => _InGruppe(
        this, _sicht && _steht,
        child: Stack(clipBehavior: Clip.none, fit: StackFit.passthrough, children: [
          KeyedSubtree(key: _inhalt, child: widget.child),
          if (_orte.isNotEmpty || _kanal != null)
            Positioned(
              left: -GlasGruppe.luft, right: -GlasGruppe.luft, top: -GlasGruppe.luft, bottom: -GlasGruppe.luft,
              // Zwischen den Knöpfen gehört die Berührung dem, was darunter liegt
              child: _Treffer((p) => _sicht && _steht && _orte.values.any((o) => o.contains(p - const Offset(GlasGruppe.luft, GlasGruppe.luft))), child: nativ()),
            ),
        ]),
      );
}

/// Nimmt nur Berührungen an, die [trifft] annimmt.
class _Treffer extends SingleChildRenderObjectWidget {
  const _Treffer(this.trifft, {required super.child});
  final bool Function(Offset) trifft;
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTreffer(trifft);
  @override
  void updateRenderObject(BuildContext context, _RenderTreffer r) => r.trifft = trifft;
}

class _RenderTreffer extends RenderProxyBox {
  _RenderTreffer(this.trifft);
  bool Function(Offset) trifft;
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => trifft(position) && super.hitTest(result, position: position);
}

/// Sagt Bescheid, wenn der Knopf neu gezeichnet wird. Dann kann er auch woanders liegen.
class _Melder extends SingleChildRenderObjectWidget {
  const _Melder(this.melde, {required super.child});
  final VoidCallback melde;
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMelder(melde);
  @override
  void updateRenderObject(BuildContext context, _RenderMelder r) => r.melde = melde;
}

class _RenderMelder extends RenderProxyBox {
  _RenderMelder(this.melde);
  VoidCallback melde;
  @override
  void paint(PaintingContext context, Offset offset) {
    melde();
    super.paint(context, offset);
  }
}

/// Knopf aus Glas. [child] gibt nur die Größe vor, gezeichnet wird alles von iOS. Ohne [GlasGruppe] darüber bildet er eine eigene.
class GlasTaste extends StatelessWidget {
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

  @override
  Widget build(BuildContext context) {
    final t = _Taste(this);
    return context.getInheritedWidgetOfExactType<_InGruppe>() == null ? GlasGruppe(child: t) : t;
  }
}

class _Taste extends StatefulWidget {
  const _Taste(this.t);
  final GlasTaste t;
  @override
  State<_Taste> createState() => _TasteState();
}

class _TasteState extends State<_Taste> {
  static int _naechste = 0;
  final id = _naechste++;
  _GlasGruppeState? _gruppe;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final g = context.dependOnInheritedWidgetOfExactType<_InGruppe>()!.gruppe;
    if (g == _gruppe) return;
    _gruppe?._weg(this);
    (_gruppe = g)._dazu(this);
  }

  @override
  void didUpdateWidget(_Taste alt) {
    super.didUpdateWidget(alt);
    _gruppe?._messen();
  }

  @override
  void dispose() {
    _gruppe?._weg(this);
    super.dispose();
  }

  Map<String, Object?> zustand(Map<String, Uint8List> b) {
    final w = widget.t;
    return {
      'id': id, 'bild': b[w.icon], 'name': '${w.icon}${w.um}', 'label': w.label, 'dunkel': w.dunkel, 'an': w.onTap != null || w.busy, 'kreis': w.kreis, 'um': w.um, 'hinten': w.hinten,
      'text': w.text, 'schrift': w.w == FontWeight.w500 ? 'inter_display_medium' : 'inter_display_semibold', 'groesse': MediaQuery.textScalerOf(context).scale(w.groesse),
      'links': w.links, 'rechts': w.rechts, 'abstand': w.abstand, 'mitte': w.mitte, 'anfang': w.anfang, 'r': w.r, 'farbe': w.farbe?.toARGB32(), 'schriftfarbe': (w.schriftfarbe ?? (w.dunkel ? Farben.nacht : Farben.tag).ink).toARGB32(), 'busy': w.busy, 'gewaehlt': w.gewaehlt, 'lang': w.onLong != null,
    };
  }

  void getippt() {
    if (!mounted || widget.t.busy || widget.t.onTap == null) return;
    HapticFeedback.selectionClick();
    widget.t.onTap!();
  }

  void gehalten() {
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    widget.t.onLong?.call();
  }

  /// Dasselbe von Flutter gezeichnet, solange die Seite wechselt.
  Widget _ersatz(BuildContext context) {
    final w = widget.t, f = w.dunkel ? Farben.nacht : Farben.tag, fg = w.schriftfarbe ?? f.ink;
    Widget? sym = w.icon == null ? null : Ic(w.icon!, size: w.ic, color: fg);
    if (sym != null && w.kreis > 0) {
      sym = Container(
        width: w.kreis, height: w.kreis, alignment: Alignment.center, decoration: ShapeDecoration(shape: const CircleBorder(), color: fg.withValues(alpha: .13)),
        child: w.um ? RotatedBox(quarterTurns: 2, child: sym) : sym,
      );
    }
    final text = w.text == null ? null : Text(w.text!, maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(w.groesse, w: w.w, color: fg)), mitte = w.mitte && sym != null;
    return _Wuchs(
        onTap: w.onTap == null || w.busy ? null : () => getippt(),
        child: Opacity(
          opacity: w.onTap == null && !w.busy ? .45 : 1,
          child: _Flach(
            r: w.r, dunkel: w.dunkel, farbe: w.farbe,
            child: Padding(
              padding: text == null ? EdgeInsets.zero : EdgeInsets.only(left: w.links, right: math.max(0, w.rechts - 3)),
              child: Row(mainAxisAlignment: w.anfang ? MainAxisAlignment.start : MainAxisAlignment.center, children: [
                if (sym != null && !w.hinten) sym,
                if (text != null && sym != null && !w.hinten) SizedBox(width: w.abstand),
                if (text != null) mitte ? Expanded(child: Padding(padding: EdgeInsets.only(right: w.kreis * .7), child: Center(child: text))) : Flexible(child: text),
                if (text != null && sym != null && w.hinten) SizedBox(width: w.abstand),
                if (sym != null && w.hinten) sym,
              ]),
            ),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final g = context.dependOnInheritedWidgetOfExactType<_InGruppe>()!;
    return _Melder(g.gruppe._messen, child: Stack(clipBehavior: Clip.none, fit: StackFit.passthrough, children: [
          IgnorePointer(child: ExcludeSemantics(child: Opacity(opacity: 0, child: widget.t.child))),
          if (!g.zeigt) Positioned.fill(child: _ersatz(context)),
        ]));
  }
}

/// Wächst beim Drücken wie der Knopf von iOS.
class _Wuchs extends StatefulWidget {
  const _Wuchs({required this.onTap, required this.child});
  final VoidCallback? onTap;
  final Widget child;
  @override
  State<_Wuchs> createState() => _WuchsState();
}

class _WuchsState extends State<_Wuchs> {
  bool _unten = false;
  void _set(bool v) => setState(() => _unten = v);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => GestureDetector(
          behavior: HitTestBehavior.opaque, onTap: widget.onTap,
          onTapDown: widget.onTap == null ? null : (_) => _set(true), onTapUp: (_) => _set(false), onTapCancel: () => _set(false),
          // Rundherum gleich viel, egal wie breit der Knopf ist
          child: AnimatedScale(scale: _unten ? 1 + 8 / math.max(44, c.maxWidth) : 1, duration: _unten ? Zeit.druck : Zeit.feder, curve: _unten ? Zeit.weich : Zeit.federn, child: widget.child),
        ),
      );
}

/// Leiste unten: die Tableiste von iOS.
class GlasTabs extends StatefulWidget {
  const GlasTabs(this.tabs, {super.key, required this.ersatz, required this.cur, required this.onTap, required this.dunkel, required this.farbe});
  final List<(String, String)> tabs;

  /// Inhalt der Kapsel, solange iOS die Leiste nicht zeigt.
  final Widget ersatz;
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
  bool get waermt => true;
  @override
  List<(String, double)> get symbole => [for (final (_, ic) in widget.tabs) (ic, 25)];
  @override
  Map<String, Object?> zustand(Map<String, Uint8List> b) =>
      {'namen': [for (final (l, _) in widget.tabs) l], 'bilder': [for (final (_, ic) in widget.tabs) b[ic]], 'cur': widget.cur, 'dunkel': widget.dunkel, 'farbe': widget.farbe.toARGB32()};
  @override
  void getippt(int n) => widget.onTap(n);
  @override
  Widget ersatz(BuildContext context) => Align(
        alignment: Alignment.bottomCenter,
        child: Container(height: 62, margin: const EdgeInsets.fromLTRB(21, 0, 21, 21), child: _Flach(dunkel: widget.dunkel, child: Padding(padding: const EdgeInsets.all(4), child: widget.ersatz))),
      );

  @override
  Widget build(BuildContext context) => nativ();
}
