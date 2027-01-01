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

// Controls of iOS 26 itself: glass, round buttons and the bar with the moving lens.
// Use only if Native.glass is set.

const _codec = StandardMessageCodec();
final _tapRecognizers = {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)};
// After 300 ms the touch belongs to the button, before that it can still turn into scrolling (same limits on the iOS side)
final _holdRecognizers = {Factory<OneSequenceGestureRecognizer>(() => LongPressGestureRecognizer(duration: const Duration(milliseconds: 300)))};

/// Number of full screens above the main pages, including those just disappearing.
final fullScreens = ValueNotifier(0);

/// Common part of button and bar: load icons as images, send the state, report taps.
abstract class _NativeState<T extends StatefulWidget> extends State<T> {
  MethodChannel? _channel;
  Map<String, Uint8List>? _images;
  Map<String, Object?>? _lastSent;
  double _dpr = 0;
  Route<dynamic>? _route;
  Animation<double>? _entering, _leaving;
  bool _entered = false, _below = false, _visible = false, _attached = false, _settled = false;

  /// 2: the stand-in is still below, 1: it fades out, 0: gone.
  int _warm = 0;
  Timer? _timer;

  String get viewKind;
  bool get tappable => true;

  /// Reacts right away and still lets the page scroll.
  bool get scrollable => false;

  /// iOS changes the state itself on a tap, after that Flutter's counts again.
  bool get resyncs => scrollable;

  /// Glass is almost black for a moment when it appears. iOS hides it that long and the stand-in stays below.
  /// Buttons cover it themselves.
  bool get warmsUp => false;
  List<(String, double)> get icons => const [];
  Map<String, Object?> values(Map<String, Uint8List> images);
  void tapped(int n) {}
  void held(int n) {}

  /// The same drawn by Flutter while the page changes.
  Widget standIn(BuildContext context);

  // iOS views under a page sliding in force Flutter to put a layer the size of the screen
  // above each of them. That stutters and leaves stripes. So they are only visible on the resting, topmost page.
  void _track() {
    final r = ModalRoute.of(context);
    if (r == _route && _attached) return;
    _detach();
    _attached = true;
    _route = r;
    if (r is PageRoute) {
      _below = r.isFirst || r.navigator != Navigator.maybeOf(context, rootNavigator: true);
      (_entering = r.animation)?.addStatusListener(_status);
      (_leaving = r.secondaryAnimation)?.addStatusListener(_status);
      fullScreens.addListener(_check);
    }
    _visible = _canShow();
  }

  void _detach() {
    _entering?.removeStatusListener(_status);
    _leaving?.removeStatusListener(_status);
    fullScreens.removeListener(_check);
    _entering = _leaving = null;
  }

  bool _canShow() {
    if (_route is! PageRoute) return true;
    final s = _entering?.status;
    _entered = _entered || s == null || s == AnimationStatus.completed || s == AnimationStatus.reverse;
    return _entered && (_leaving?.isDismissed ?? true) && !(_below && fullScreens.value > 0);
  }

  void _status(AnimationStatus _) => _check();

  void _warmUp() {
    _timer?.cancel();
    if (!warmsUp) return;
    setState(() => _warm = 2);
    _timer = Timer(const Duration(milliseconds: 720), () {
      setState(() => _warm = 1);
      _timer = Timer(const Duration(milliseconds: 170), () => setState(() => _warm = 0));
    });
  }

  void _check() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _check());
      return;
    }
    final s = _canShow();
    if (s == _visible) return;
    setState(() => _visible = s);
    if (s && _settled) _warmUp();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _track();
    final d = MediaQuery.devicePixelRatioOf(context);
    if (d == _dpr) return;
    _dpr = d;
    _prepare();
  }

  @override
  void didUpdateWidget(T old) {
    super.didUpdateWidget(old);
    _prepare();
  }

  Future<void> _prepare() async {
    final s = icons;
    final ready = {for (final (n, g) in s) n: Ic.cachedPng(n, g, _dpr)};
    if (ready.values.every((b) => b != null)) {
      _images = ready.cast<String, Uint8List>();
    } else {
      final b = {for (final (n, g) in s) n: await Ic.png(n, g, _dpr)};
      if (!mounted || !listEquals(s, icons)) return;
      setState(() => _images = b);
    }
    _push();
  }

  void _push() {
    final w = _values;
    if (_channel == null || _sameMap(w, _lastSent)) return;
    _lastSent = w;
    _channel!.invokeMethod('set', w).ignore();
  }

  static bool _sameMap(Map<String, Object?> a, Map<String, Object?>? b) =>
      b != null && a.length == b.length && a.entries.every((e) => _same(e.value, b[e.key]));

  static bool _same(Object? a, Object? b) => switch ((a, b)) {
        (final Uint8List x, final Uint8List y) => identical(x, y) || listEquals(x, y),
        (final List x, final List y) => x.length == y.length && x.indexed.every((e) => _same(e.$2, y[e.$1])),
        (final Map<String, Object?> x, final Map<String, Object?> y) => _sameMap(x, y),
        _ => a == b,
      };

  Map<String, Object?> get _values => {...values(_images!), 'dpr': _dpr};

  bool get _scrolling {
    for (var s = context.findAncestorStateOfType<ScrollableState>(); s != null; s = s.context.findAncestorStateOfType<ScrollableState>()) {
      if (s.position.isScrollingNotifier.value) return true;
    }
    return false;
  }

  Widget nativeView() => Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
        if (!_visible || !_settled || _warm > 0) AnimatedOpacity(key: const ValueKey(1), opacity: _visible && _settled && _warm == 1 ? 0 : 1, duration: Duration(milliseconds: _warm == 1 ? 150 : 0), child: standIn(context)),
        // Transparent keeps the view alive, but no longer in the picture
        if (_images != null && (_visible || _channel != null)) Opacity(key: const ValueKey(0), opacity: _visible ? 1 : 0, child: _platformView()),
      ]);

  Widget _platformView() => UiKitView(
          viewType: 'jellydroid/$viewKind', gestureRecognizers: !tappable ? const {} : scrollable ? _holdRecognizers : _tapRecognizers, gestureBlockingPolicy: scrollable ? UiKitViewGestureBlockingPolicy.doNotBlockGesture : UiKitViewGestureBlockingPolicy.fallbackToPluginDefault, hitTestBehavior: tappable ? PlatformViewHitTestBehavior.opaque : PlatformViewHitTestBehavior.transparent,
          creationParams: _channel == null ? _lastSent = _values : _lastSent, creationParamsCodec: _codec,
          onPlatformViewCreated: (id) {
            _channel = MethodChannel('jellydroid/$viewKind/$id')
              ..setMethodCallHandler((c) async {
                if (!mounted) return;
                if (c.method == 'long') return held(c.arguments as int);
                if (c.method != 'tap') return;
                if (!scrollable || !_scrolling) tapped(c.arguments as int);
                if (!resyncs) return;
                // Only after redrawing, otherwise iOS briefly jumps back to the old state
                await SchedulerBinding.instance.endOfFrame;
                if (!mounted) return;
                _lastSent = null;
                _push();
              });
            _push();
            SchedulerBinding.instance.addPostFrameCallback((_) => SchedulerBinding.instance.scheduleFrameCallback((_) {
              if (!mounted) return;
              setState(() => _settled = true);
              _warmUp();
            }));
          },
        );

  @override
  void dispose() {
    _detach();
    _timer?.cancel();
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }
}

/// Tinted glass is richer and darker than its colour, measured on the iPhone.
Color glassColor(Color c) {
  final h = HSVColor.fromColor(c), s = h.saturation;
  return h.withSaturation(math.min(1, s * 1.26)).withValue(h.value * (1 - .32 * s)).toColor();
}

/// Surface that matches the glass at rest. Over pictures it is almost transparent.
class _FlatGlass extends StatelessWidget {
  const _FlatGlass({this.r, required this.dark, this.color, this.child});
  final double? r;
  final bool dark;
  final Color? color;
  final Widget? child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: ShapeDecoration(
          color: color == null ? Palette.white.withValues(alpha: dark ? .09 : .45) : glassColor(color!),
          shape: r == null
              ? StadiumBorder(side: BorderSide(color: color == null ? (dark ? Palette.night : Palette.day).a(.12) : const Color(0x00000000)))
              : RoundedRectangleBorder(borderRadius: BorderRadius.circular(r!), side: BorderSide(color: color == null ? (dark ? Palette.night : Palette.day).a(.12) : const Color(0x00000000))),
        ),
        child: child,
      );
}

/// Glass as a surface, [color] tints it. Touches go to Flutter.
class GlassSurface extends StatefulWidget {
  const GlassSurface({super.key, required this.r, required this.dark, this.color, this.clear = false});
  final double r;
  final bool dark, clear;
  final Color? color;

  @override
  State<GlassSurface> createState() => _GlassSurfaceState();
}

class _GlassSurfaceState extends _NativeState<GlassSurface> {
  @override
  String get viewKind => 'glass';
  @override
  bool get tappable => false;
  @override
  Map<String, Object?> values(Map<String, Uint8List> b) => {'r': widget.r, 'dark': widget.dark, 'color': widget.color?.toARGB32(), 'clear': widget.clear};
  @override
  Widget standIn(BuildContext context) => _FlatGlass(r: widget.r, dark: widget.dark, color: widget.color);

  @override
  Widget build(BuildContext context) => nativeView();
}

/// Switch of iOS. The whole row toggles it too.
class GlassSwitch extends StatefulWidget {
  const GlassSwitch(this.on, {super.key, required this.dark, required this.color, required this.onChange});
  final bool on, dark;
  final ValueChanged<bool> onChange;
  final Color color;

  @override
  State<GlassSwitch> createState() => _GlassSwitchState();
}

class _GlassSwitchState extends _NativeState<GlassSwitch> {
  @override
  String get viewKind => 'glass_switch';
  // Not scrollable: otherwise the switch and its row report the same tap
  @override
  bool get resyncs => true;
  @override
  void tapped(int n) => widget.onChange(n == 1);
  @override
  Map<String, Object?> values(Map<String, Uint8List> b) => {'on': widget.on, 'dark': widget.dark, 'color': widget.color.toARGB32()};
  @override
  Widget standIn(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: DecoratedBox(
          decoration: ShapeDecoration(shape: const StadiumBorder(), color: widget.on ? widget.color : (widget.dark ? Palette.night : Palette.day).a(.3)),
          child: Align(alignment: widget.on ? Alignment.centerRight : Alignment.centerLeft, child: Container(margin: const EdgeInsets.all(2), width: 38, decoration: const ShapeDecoration(shape: StadiumBorder(), color: Palette.white))),
        ),
      );

  @override
  Widget build(BuildContext context) => SizedBox(width: 64, height: 32, child: nativeView());
}

/// Segment switch of iOS with a sliding glass lens.
class GlassSegments extends StatefulWidget {
  const GlassSegments(this.names, {super.key, required this.cur, required this.onTap, required this.dark});
  final List<String> names;
  final int cur;
  final ValueChanged<int> onTap;
  final bool dark;

  @override
  State<GlassSegments> createState() => _GlassSegmentsState();
}

class _GlassSegmentsState extends _NativeState<GlassSegments> {
  @override
  String get viewKind => 'glass_segments';
  @override
  Map<String, Object?> values(Map<String, Uint8List> b) => {'names': widget.names, 'cur': widget.cur, 'dark': widget.dark};
  @override
  void tapped(int n) => widget.onTap(n);
  @override
  Widget standIn(BuildContext context) {
    final f = widget.dark ? Palette.night : Palette.day;
    return DecoratedBox(
      decoration: ShapeDecoration(shape: const StadiumBorder(), color: f.a(.12)),
      child: Row(children: [
        for (final (i, n) in widget.names.indexed)
          Expanded(child: Container(margin: const EdgeInsets.all(3), alignment: Alignment.center, decoration: ShapeDecoration(shape: const StadiumBorder(), color: f.a(i == widget.cur ? .22 : 0)), child: Text(n, maxLines: 1, style: disp(14, line: 18, color: f.ink)))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => nativeView();
}

/// Soft edge at the top. BackdropFilter has no effect over iOS views, so iOS draws it itself.
class GlassEdge extends StatefulWidget {
  const GlassEdge(this.t, {super.key, required this.color, required this.stops, required this.opacities});
  final double t;
  final Color color;
  final List<double> stops, opacities;

  @override
  State<GlassEdge> createState() => _GlassEdgeState();
}

class _GlassEdgeState extends _NativeState<GlassEdge> {
  @override
  String get viewKind => 'glass_edge';
  @override
  bool get tappable => false;
  @override
  Map<String, Object?> values(Map<String, Uint8List> b) => {'t': widget.t, 'color': widget.color.toARGB32(), 'stops': widget.stops, 'opacities': widget.opacities};
  @override
  Widget standIn(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: widget.stops, colors: [for (final d in widget.opacities) widget.color.withValues(alpha: d * widget.t)])),
      );

  @override
  Widget build(BuildContext context) => nativeView();
}

/// Glass buttons that sit next to each other. iOS draws them in a shared container, only there do they merge when dragged over each other.
class GlassGroup extends StatefulWidget {
  const GlassGroup({super.key, required this.child});
  final Widget child;

  /// A pressed button grows beyond its edge, so the view is a bit larger.
  static const overflow = 10.0;

  @override
  State<GlassGroup> createState() => _GlassGroupState();
}

class _GroupScope extends InheritedWidget {
  const _GroupScope(this.group, this.shown, {required super.child});
  final _GlassGroupState group;

  /// iOS shows the buttons, otherwise Flutter draws them.
  final bool shown;
  @override
  bool updateShouldNotify(_GroupScope o) => o.shown != shown || o.group != group;
}

class _GlassGroupState extends _NativeState<GlassGroup> {
  final _buttons = <_GlassButtonBodyState>{};
  final _content = GlobalKey();
  Map<int, Rect> _places = {};
  bool _measuring = false;

  @override
  String get viewKind => 'glass_group';
  @override
  bool get scrollable => true;
  @override
  List<(String, double)> get icons => [
        for (final t in _buttons)
          if (t.widget.t.icon != null) (t.widget.t.icon!, t.widget.t.ic),
      ];
  @override
  Map<String, Object?> values(Map<String, Uint8List> b) => {
        'dark': _buttons.every((t) => t.widget.t.dark),
        'buttons': [
          for (final t in _buttons)
            if (_places[t.id] case final o?) {...t.values(b), 'x': o.left + GlassGroup.overflow, 'y': o.top + GlassGroup.overflow, 'w': o.width, 'h': o.height},
        ],
      };

  _GlassButtonBodyState? _buttonById(int id) => _buttons.where((t) => t.id == id).firstOrNull;
  @override
  void tapped(int n) => _buttonById(n)?.tapped();
  @override
  void held(int n) => _buttonById(n)?.held();
  @override
  Widget standIn(BuildContext context) => const SizedBox.shrink();

  void _add(_GlassButtonBodyState t) => _buttons.add(t);
  void _remove(_GlassButtonBodyState t) {
    _buttons.remove(t);
    _measure();
  }

  /// After the frame, look up where the buttons are and how they look.
  void _measure() {
    if (_measuring) return;
    _measuring = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _measuring = false;
      final g = mounted ? _content.currentContext?.findRenderObject() : null;
      if (g is! RenderBox || !g.attached) return;
      final first = _places.isEmpty;
      _places = {
        for (final t in _buttons)
          if (t.mounted)
            if (t.context.findRenderObject() case final RenderBox b when b.attached && b.hasSize) t.id: b.localToGlobal(Offset.zero, ancestor: g) & b.size,
      };
      _prepare();
      if (first && _places.isNotEmpty) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) => _GroupScope(
        this, _visible && _settled,
        child: Stack(clipBehavior: Clip.none, fit: StackFit.passthrough, children: [
          KeyedSubtree(key: _content, child: widget.child),
          if (_places.isNotEmpty || _channel != null)
            Positioned(
              left: -GlassGroup.overflow, right: -GlassGroup.overflow, top: -GlassGroup.overflow, bottom: -GlassGroup.overflow,
              // Between the buttons the touch belongs to what is below
              child: _HitFilter((p) => _visible && _settled && _places.values.any((o) => o.contains(p - const Offset(GlassGroup.overflow, GlassGroup.overflow))), child: nativeView()),
            ),
        ]),
      );
}

/// Takes only touches that [hits] accepts.
class _HitFilter extends SingleChildRenderObjectWidget {
  const _HitFilter(this.hits, {required super.child});
  final bool Function(Offset) hits;
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHitFilter(hits);
  @override
  void updateRenderObject(BuildContext context, _RenderHitFilter r) => r.hits = hits;
}

class _RenderHitFilter extends RenderProxyBox {
  _RenderHitFilter(this.hits);
  bool Function(Offset) hits;
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => hits(position) && super.hitTest(result, position: position);
}

/// Tells when the button is redrawn. It may have moved then.
class _PaintListener extends SingleChildRenderObjectWidget {
  const _PaintListener(this.onPaint, {required super.child});
  final VoidCallback onPaint;
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPaintListener(onPaint);
  @override
  void updateRenderObject(BuildContext context, _RenderPaintListener r) => r.onPaint = onPaint;
}

class _RenderPaintListener extends RenderProxyBox {
  _RenderPaintListener(this.onPaint);
  VoidCallback onPaint;
  @override
  void paint(PaintingContext context, Offset offset) {
    onPaint();
    super.paint(context, offset);
  }
}

/// Glass button. [child] only sets the size, iOS draws everything. Without a [GlassGroup] above it forms its own.
class GlassButton extends StatelessWidget {
  const GlassButton(this.label, {
    super.key, required this.child, required this.dark, this.icon, this.ic = 20, this.circle = 0, this.turned = false, this.trailing = false, this.text, this.fontSize = 16, this.w = FontWeight.w600,
    this.left = 0, this.right = 0, this.gap = 0, this.center = false, this.leading = false, this.r, this.color, this.textColor, this.busy = false, this.selected = false, this.onTap, this.onLong,
  });
  final String label;
  final String? icon, text;

  /// [circle]: diameter of the surface behind the icon. [r]: radius, otherwise a capsule.
  final double ic, circle, fontSize, left, right, gap;
  final double? r;
  final FontWeight w;

  /// [turned] rotates the icon, [trailing] puts it after the text, [center] centres the text in the rest, [leading] starts on the left.
  final bool dark, turned, trailing, center, leading, busy, selected;
  final Color? color, textColor;
  final VoidCallback? onTap, onLong;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = _GlassButtonBody(this);
    return context.getInheritedWidgetOfExactType<_GroupScope>() == null ? GlassGroup(child: t) : t;
  }
}

class _GlassButtonBody extends StatefulWidget {
  const _GlassButtonBody(this.t);
  final GlassButton t;
  @override
  State<_GlassButtonBody> createState() => _GlassButtonBodyState();
}

class _GlassButtonBodyState extends State<_GlassButtonBody> {
  static int _nextId = 0;
  final id = _nextId++;
  _GlassGroupState? _group;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final g = context.dependOnInheritedWidgetOfExactType<_GroupScope>()!.group;
    if (g == _group) return;
    _group?._remove(this);
    (_group = g)._add(this);
  }

  @override
  void didUpdateWidget(_GlassButtonBody old) {
    super.didUpdateWidget(old);
    _group?._measure();
  }

  @override
  void dispose() {
    _group?._remove(this);
    super.dispose();
  }

  Map<String, Object?> values(Map<String, Uint8List> b) {
    final w = widget.t;
    return {
      'id': id, 'image': b[w.icon], 'name': '${w.icon}${w.turned}', 'label': w.label, 'dark': w.dark, 'on': w.onTap != null || w.busy, 'circle': w.circle, 'turned': w.turned, 'trailing': w.trailing,
      'text': w.text, 'font': w.w == FontWeight.w500 ? 'inter_display_medium' : 'inter_display_semibold', 'size': MediaQuery.textScalerOf(context).scale(w.fontSize),
      'left': w.left, 'right': w.right, 'gap': w.gap, 'center': w.center, 'leading': w.leading, 'r': w.r, 'color': w.color?.toARGB32(), 'textColor': (w.textColor ?? (w.dark ? Palette.night : Palette.day).ink).toARGB32(), 'busy': w.busy, 'selected': w.selected, 'long': w.onLong != null,
    };
  }

  void tapped() {
    if (!mounted || widget.t.busy || widget.t.onTap == null) return;
    HapticFeedback.selectionClick();
    widget.t.onTap!();
  }

  void held() {
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    widget.t.onLong?.call();
  }

  /// The same drawn by Flutter while the page changes.
  Widget _standIn(BuildContext context) {
    final w = widget.t, f = w.dark ? Palette.night : Palette.day, fg = w.textColor ?? f.ink;
    Widget? sym = w.icon == null ? null : Ic(w.icon!, size: w.ic, color: fg);
    if (sym != null && w.circle > 0) {
      sym = Container(
        width: w.circle, height: w.circle, alignment: Alignment.center, decoration: ShapeDecoration(shape: const CircleBorder(), color: fg.withValues(alpha: .13)),
        child: w.turned ? RotatedBox(quarterTurns: 2, child: sym) : sym,
      );
    }
    final text = w.text == null ? null : Text(w.text!, maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(w.fontSize, w: w.w, color: fg)), center = w.center && sym != null;
    return _PressGrow(
        onTap: w.onTap == null || w.busy ? null : () => tapped(),
        child: Opacity(
          opacity: w.onTap == null && !w.busy ? .45 : 1,
          child: _FlatGlass(
            r: w.r, dark: w.dark, color: w.color,
            child: Padding(
              padding: text == null ? EdgeInsets.zero : EdgeInsets.only(left: w.left, right: math.max(0, w.right - 3)),
              child: Row(mainAxisAlignment: w.leading ? MainAxisAlignment.start : MainAxisAlignment.center, children: [
                if (sym != null && !w.trailing) sym,
                if (text != null && sym != null && !w.trailing) SizedBox(width: w.gap),
                if (text != null) center ? Expanded(child: Padding(padding: EdgeInsets.only(right: w.circle * .7), child: Center(child: text))) : Flexible(child: text),
                if (text != null && sym != null && w.trailing) SizedBox(width: w.gap),
                if (sym != null && w.trailing) sym,
              ]),
            ),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final g = context.dependOnInheritedWidgetOfExactType<_GroupScope>()!;
    return _PaintListener(g.group._measure, child: Stack(clipBehavior: Clip.none, fit: StackFit.passthrough, children: [
          IgnorePointer(child: ExcludeSemantics(child: Opacity(opacity: 0, child: widget.t.child))),
          if (!g.shown) Positioned.fill(child: _standIn(context)),
        ]));
  }
}

/// Grows when pressed like the button of iOS.
class _PressGrow extends StatefulWidget {
  const _PressGrow({required this.onTap, required this.child});
  final VoidCallback? onTap;
  final Widget child;
  @override
  State<_PressGrow> createState() => _PressGrowState();
}

class _PressGrowState extends State<_PressGrow> {
  bool _below = false;
  void _set(bool v) => setState(() => _below = v);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => GestureDetector(
          behavior: HitTestBehavior.opaque, onTap: widget.onTap,
          onTapDown: widget.onTap == null ? null : (_) => _set(true), onTapUp: (_) => _set(false), onTapCancel: () => _set(false),
          // The same amount all around, no matter how wide the button is
          child: AnimatedScale(scale: _below ? 1 + 8 / math.max(44, c.maxWidth) : 1, duration: _below ? Motion.press : Motion.spring, curve: _below ? Motion.ease : Motion.springCurve, child: widget.child),
        ),
      );
}

/// Bar at the bottom: the tab bar of iOS.
class GlassTabs extends StatefulWidget {
  const GlassTabs(this.tabs, {super.key, required this.standIn, required this.cur, required this.onTap, required this.dark, required this.color});
  final List<(String, String)> tabs;

  /// Content of the capsule while iOS does not show the bar.
  final Widget standIn;
  final int cur;
  final ValueChanged<int> onTap;
  final bool dark;
  final Color color;

  @override
  State<GlassTabs> createState() => _GlassTabsState();
}

class _GlassTabsState extends _NativeState<GlassTabs> {
  @override
  String get viewKind => 'glass_tabs';
  @override
  bool get warmsUp => true;
  @override
  List<(String, double)> get icons => [for (final (_, ic) in widget.tabs) (ic, 25)];
  @override
  Map<String, Object?> values(Map<String, Uint8List> b) =>
      {'names': [for (final (l, _) in widget.tabs) l], 'images': [for (final (_, ic) in widget.tabs) b[ic]], 'cur': widget.cur, 'dark': widget.dark, 'color': widget.color.toARGB32()};
  @override
  void tapped(int n) => widget.onTap(n);
  @override
  Widget standIn(BuildContext context) => Align(
        alignment: Alignment.bottomCenter,
        child: Container(height: 62, margin: const EdgeInsets.fromLTRB(21, 0, 21, 21), child: _FlatGlass(dark: widget.dark, child: Padding(padding: const EdgeInsets.all(4), child: widget.standIn))),
      );

  @override
  Widget build(BuildContext context) => nativeView();
}
