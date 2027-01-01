import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';

import '../player/native.dart';
import 'icons.dart';
import 'liquid.dart';
export 'liquid.dart' show GlassGroup;
import 'platform.dart';
import 'theme.dart';

export 'icons.dart';
export 'platform.dart' show isIos;
export 'theme.dart';

/// Press feel of all buttons: shrink to 0.96, spring back on release.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.onLong, this.label, this.selected, this.toggled, this.glow = false, this.scale = .96, this.hit = HitTestBehavior.opaque});
  final Widget child;
  final VoidCallback? onTap, onLong;
  final String? label;
  final bool? selected, toggled;

  /// Without a glass surface of its own: from iOS 26 the button grows and lights up round.
  final bool glow;
  final double scale;
  final HitTestBehavior hit;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true, label: widget.label, selected: widget.selected, toggled: widget.toggled, enabled: widget.onTap != null, excludeSemantics: widget.label != null, onTap: widget.onTap,
        child: GestureDetector(
          behavior: widget.hit,
          onTapDown: widget.onTap == null ? null : (_) => _set(true),
          onTapUp: (_) => _set(false),
          onTapCancel: () => _set(false),
          onTap: widget.onTap,
          onLongPress: widget.onLong,
          child: AnimatedScale(
            scale: !_down ? 1 : widget.glow && Native.glass ? 1.15 : widget.scale,
            duration: Motion.of(context, _down ? Motion.press : Motion.spring),
            curve: _down ? Motion.ease : Motion.springCurve,
            child: !widget.glow || !Native.glass ? widget.child : AnimatedContainer(duration: Motion.of(context, Motion.short), decoration: ShapeDecoration(shape: const CircleBorder(), color: Palette.of(context).a(_down ? .16 : 0)), child: widget.child),
          ),
        ),
      );
}

BoxDecoration _surface(Palette f, {double r = 24, double a = .10, double b = .16}) =>
    BoxDecoration(color: f.a(a), borderRadius: BorderRadius.circular(r), border: b == 0 ? null : Border.all(color: f.a(b)));

/// Surface of a control: Liquid Glass from iOS 26, otherwise [flat]. [color] tints the glass.
class ControlSurface extends StatelessWidget {
  const ControlSurface({super.key, required this.child, required this.r, required this.flat, this.color, this.dark, this.clip = Clip.none});
  final Widget child;
  final double r;
  final BoxDecoration flat;
  final Color? color;
  final bool? dark;
  final Clip clip;

  @override
  Widget build(BuildContext context) => Native.glass
      ? Stack(fit: StackFit.passthrough, children: [
          Positioned.fill(child: GlassSurface(r: r, dark: dark ?? Palette.of(context).dark, color: color)),
          clip == Clip.none ? child : ClipRRect(borderRadius: BorderRadius.circular(r), clipBehavior: clip, child: child),
        ])
      : AnimatedContainer(duration: Motion.of(context, Motion.short), decoration: flat, clipBehavior: clip, child: child);
}

/// Floating surfaces on pictures: Liquid Glass from iOS 26, otherwise frosted glass.
class FrostedGlass extends StatelessWidget {
  const FrostedGlass({super.key, required this.child, this.r = 24, this.blur = 14, this.color, this.border});
  final Widget child;
  final double r, blur;
  final Color? color, border;

  @override
  Widget build(BuildContext context) => Native.glass ? Stack(fit: StackFit.passthrough, children: [Positioned.fill(child: GlassSurface(r: r, dark: true)), child]) : ClipRRect(
        borderRadius: BorderRadius.circular(r),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: DecoratedBox(
            position: DecorationPosition.background,
            decoration: BoxDecoration(color: color ?? Palette.imageGlass, borderRadius: BorderRadius.circular(r), border: Border.all(color: border ?? Palette.imageBorder)),
            child: child,
          ),
        ),
      );
}

/// Floating bars: Liquid Glass from iOS 26, otherwise frosted glass.
class BarGlass extends StatelessWidget {
  const BarGlass({super.key, required this.child, required this.r, this.opacity = .8});
  final Widget child;
  final double r, opacity;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    if (!Native.glass) return FrostedGlass(r: r, blur: 26, color: f.glass.withValues(alpha: opacity), border: f.border, child: child);
    return Stack(fit: StackFit.passthrough, children: [Positioned.fill(child: GlassSurface(r: r, dark: f.dark)), child]);
  }
}

/// Top edge as on iOS 26: what scrolls under the clock and Dynamic Island gets soft and fades out downwards.
/// Height and curve are measured on the original (tool/edge_comparison.swift). Only there once the page is scrolled.
class EdgeBlur extends StatefulWidget {
  const EdgeBlur({super.key, required this.child});
  final Widget child;
  @override
  State<EdgeBlur> createState() => _EdgeBlurState();
}

class _EdgeBlurState extends State<EdgeBlur> {
  final _t = ValueNotifier(0.0);
  static const _steps = 12, _strength = 6.0;
  static const _stops = [0.0, .1, .2, .28, .44, .54, .64, .74, .84, 1.0], _opacities = [.83, .81, .75, .68, .48, .33, .20, .10, .04, .0];

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  bool _onScroll(int depth, ScrollMetrics m) {
    if (depth == 0 && m.axis == Axis.vertical) _t.value = (m.pixels / 24).clamp(0, 1);
    return false;
  }

  static double _opacityAt(double u) {
    final i = _stops.lastIndexWhere((o) => o <= u).clamp(0, _stops.length - 2);
    return _opacities[i] + (_opacities[i + 1] - _opacities[i]) * (u - _stops[i]) / (_stops[i + 1] - _stops[i]);
  }

  @override
  Widget build(BuildContext context) {
    final above = MediaQuery.viewPaddingOf(context).top, h = above + 44, bg = Palette.of(context).bg;
    return Stack(children: [
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _onScroll(n.depth, n.metrics),
        child: NotificationListener<ScrollUpdateNotification>(onNotification: (n) => _onScroll(n.depth, n.metrics), child: widget.child),
      ),
      if (above > 0)
        Positioned(
          top: 0, left: 0, right: 0, height: h,
          child: IgnorePointer(
            child: ValueListenableBuilder(
              valueListenable: _t,
              builder: (_, t, _) => Native.glass
                  ? GlassEdge(t, color: bg, stops: _stops, opacities: _opacities)
                  : t == 0
                  ? const SizedBox()
                  : BackdropGroup(
                      child: Stack(children: [
                        for (var i = 0; i < _steps; i++)
                          Positioned(
                            left: 0, right: 0, top: h * i / _steps, height: h / _steps,
                            child: ClipRect(child: BackdropFilter.grouped(filter: ImageFilter.blur(sigmaX: _strength * t * _opacityAt((i + .5) / _steps), sigmaY: _strength * t * _opacityAt((i + .5) / _steps)), child: const SizedBox.expand())),
                          ),
                        Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: _stops, colors: [for (final d in _opacities) bg.withValues(alpha: d * t)])))),
                      ]),
                    ),
            ),
          ),
        ),
    ]);
  }
}

/// Text button: capsule with a circle of its own for the icon, gap of 4 everywhere.
class PillButton extends StatelessWidget {
  const PillButton(this.text, {super.key, this.icon, this.onTap, this.primary = false, this.wide = false, this.h = 48, this.glass = false, this.busy = false});
  final String text;
  final String? icon;
  final VoidCallback? onTap;
  final bool primary, wide, glass, busy;
  final double h;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context), fg = primary ? f.inv : glass ? Palette.white : f.ink, slot = h - 8, small = h <= 40;
    final circle = icon == null && !busy
        ? null
        : Container(
            width: slot, height: slot, alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: primary ? f.inv.withValues(alpha: .14) : fg.withValues(alpha: .12)),
            child: AnimatedSwitcher(
              duration: Motion.of(context, Motion.short),
              child: busy ? Spinner(key: const ValueKey(0), size: small ? 14 : 18, color: fg) : Ic(icon!, key: ValueKey(icon), size: small ? 16 : 20, color: fg),
            ),
          );
    final label = Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: disp(small ? 14 : 16, line: 20, color: fg));
    final content = Row(mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
      ?circle,
      if (circle != null) const SizedBox(width: 10),
      if (wide) Expanded(child: Padding(padding: EdgeInsets.only(right: circle == null ? 0 : slot * .7), child: label)) else Flexible(child: label),
    ]);
    final pad = EdgeInsets.only(left: circle == null ? (small ? 16 : 22) : 4, right: small ? 16 : 22);
    final disabled = onTap == null && !busy;
    Widget dimmed(Widget c) => AnimatedOpacity(opacity: disabled ? .4 : 1, duration: Motion.short, child: c);
    final core = Container(constraints: BoxConstraints(minHeight: h), padding: pad, child: content);
    Widget w = glass && !primary
        ? FrostedGlass(r: h / 2, child: core)
        : ControlSurface(
            r: h / 2,
            flat: primary ? BoxDecoration(color: f.ink, borderRadius: BorderRadius.circular(h / 2)) : _surface(f, r: h / 2),
            child: core,
          );
    if (Native.glass) {
      w = GlassButton(
        text, icon: icon, ic: small ? 16 : 20, circle: circle == null ? 0 : slot, text: text, fontSize: small ? 14 : 16, left: pad.left, right: pad.right, gap: circle == null ? 0 : 10, center: wide,
        dark: glass || f.dark, color: primary ? f.ink : null, textColor: primary ? f.inv : null, busy: busy, onTap: onTap, child: core,
      );
      return h < Sizes.tapArea ? Padding(padding: EdgeInsets.symmetric(vertical: (Sizes.tapArea - h) / 2), child: w) : w;
    }
    w = dimmed(w);
    if (h < Sizes.tapArea) w = Padding(padding: EdgeInsets.symmetric(vertical: (Sizes.tapArea - h) / 2), child: w);
    return Pressable(onTap: busy ? null : onTap, label: text, scale: wide ? .98 : .96, child: w);
  }
}

/// Round icon button.
class RoundButton extends StatelessWidget {
  const RoundButton(this.icon, this.label, {super.key, this.onTap, this.onLong, this.size = 44, this.ic, this.on = false, this.glass = false, this.bare = false, this.bright = false});
  final String icon, label;
  final VoidCallback? onTap, onLong;
  final double size;
  final double? ic;

  /// Active = green. [glass] on pictures, [bare] without a surface, [bright] = large white play button.
  final bool on, glass, bare, bright;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context), fg = on || bright ? Palette.okInk : glass ? Palette.white : f.ink, g = ic ?? (size <= 40 ? 18 : size >= 70 ? 34 : size >= 50 ? 24 : 21);
    if (Native.glass && !bare) {
      final t = GlassButton(
        label, icon: icon, ic: g, dark: glass || f.dark, color: on ? Palette.ok : bright ? Palette.white : null, textColor: on || bright ? Palette.okInk : null, selected: on, onTap: onTap, onLong: onLong,
        child: SizedBox.square(dimension: size),
      );
      return size >= Sizes.tapArea ? t : SizedBox.square(dimension: Sizes.tapArea, child: Center(child: t));
    }
    final kind = SizedBox.square(
      dimension: size,
      child: Center(
        child: AnimatedSwitcher(
          duration: Motion.of(context, Motion.short),
          transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .8, end: 1.0).animate(a), child: c)),
          child: Ic(icon, key: ValueKey('$icon$on'), size: g, color: fg),
        ),
      ),
    );
    final Widget w;
    if (glass && !on) {
      w = FrostedGlass(r: size / 2, child: kind);
    } else {
      w = AnimatedContainer(
        duration: Motion.of(context, Motion.short),
        decoration: on
            ? const ShapeDecoration(color: Palette.ok, shape: CircleBorder())
            : bright
                ? const ShapeDecoration(color: Palette.white, shape: CircleBorder())
                : bare
                    ? const ShapeDecoration(color: Color(0x00000000), shape: CircleBorder())
                    : ShapeDecoration(color: f.a(.10), shape: CircleBorder(side: BorderSide(color: f.a(.16)))),
        child: kind,
      );
    }
    return Pressable(onTap: onTap, onLong: onLong, label: label, glow: true, child: size >= Sizes.tapArea ? w : SizedBox.square(dimension: Sizes.tapArea, child: Center(child: w)));
  }
}

class Chip extends StatelessWidget {
  const Chip(this.text, {super.key, required this.sel, required this.onTap});
  final String text;
  final bool sel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    final core = Container(height: 36, padding: const EdgeInsets.symmetric(horizontal: 16), alignment: Alignment.center, child: Text(text, style: disp(15, w: FontWeight.w500, line: 20, color: sel ? Palette.okInk : f.ink)));
    const touch = EdgeInsets.symmetric(vertical: 6);
    if (Native.glass) {
      return Padding(padding: touch, child: GlassButton(
        text, text: text, fontSize: 15, w: FontWeight.w500, left: 16, right: 16, dark: f.dark, color: sel ? Palette.ok : null, textColor: sel ? Palette.okInk : null, selected: sel, onTap: onTap, child: core,
      ));
    }
    return Pressable(
      onTap: onTap, label: text, selected: sel,
      child: Padding(padding: touch, child: AnimatedContainer(duration: Motion.of(context, Motion.short), decoration: BoxDecoration(color: sel ? Palette.ok : f.a(.10), borderRadius: BorderRadius.circular(18)), child: core)),
    );
  }
}

/// Horizontal selection. The chosen chip moves into view.
class Chips extends StatefulWidget {
  const Chips(this.names, this.current, this.onPick, {super.key, this.pad = const EdgeInsets.fromLTRB(Sizes.margin, 0, Sizes.margin, 12)});
  final List<String> names;
  final int current;
  final ValueChanged<int> onPick;
  final EdgeInsets pad;

  @override
  State<Chips> createState() => _ChipsState();
}

class _ChipsState extends State<Chips> {
  final _keys = <int, GlobalKey>{};

  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _keys[widget.current]?.currentContext;
        if (c != null && mounted) Scrollable.ensureVisible(c, alignment: .5, duration: Motion.of(context, Motion.short), curve: Motion.ease);
      });

  @override
  void initState() {
    super.initState();
    if (widget.current > 0) _show();
  }

  @override
  void didUpdateWidget(Chips old) {
    super.didUpdateWidget(old);
    if (old.current != widget.current) _show();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal, padding: widget.pad,
        child: GlassGroup(child: Row(spacing: 8, children: [
          for (final (i, n) in widget.names.indexed) Chip(n, key: _keys[i] ??= GlobalKey(), sel: i == widget.current, onTap: () => widget.onPick(i)),
        ])),
      );
}

// ---------- Rows ----------

/// Radius for boxes in a sheet, so they follow its corners.
class _InnerRadius extends InheritedWidget {
  const _InnerRadius({required this.r, required super.child});
  final double r;
  static double of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<_InnerRadius>()?.r ?? Sizes.box;
  @override
  bool updateShouldNotify(_InnerRadius o) => o.r != r;
}

/// Box with rows, radius 26. In a sheet it follows the sheet's corners.
class RowBox extends StatelessWidget {
  const RowBox(this.children, {super.key, this.title, this.pad = const EdgeInsets.fromLTRB(Sizes.margin, 0, Sizes.margin, 26), this.lines = true});
  final List<Widget> children;
  final String? title;
  final EdgeInsets pad;
  final bool lines;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    return Padding(
      padding: pad,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (title != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(title!, style: disp(17, line: 22, color: f.ink))),
        Container(
          decoration: _surface(f, r: _InnerRadius.of(context), a: .07, b: .08),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, c) in children.indexed) ...[
              if (i > 0 && lines) Container(height: 1, margin: const EdgeInsets.symmetric(horizontal: 18), color: f.a(.08)),
              c,
            ],
          ]),
        ),
      ]),
    );
  }
}

class ListRow extends StatelessWidget {
  const ListRow(this.text, {super.key, this.value, this.icon, this.onTap, this.right, this.arrow = true, this.selected, this.toggled});
  final String text;
  final String? value, icon;
  final VoidCallback? onTap;
  final Widget? right;
  final bool arrow;
  final bool? selected, toggled;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    final w = Container(
      constraints: const BoxConstraints(minHeight: Sizes.row), padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 3),
      child: Row(spacing: 12, children: [
        if (icon != null) Ic(icon!, color: f.dim),
        Expanded(child: Text(text, style: txt(16, line: 21, color: f.ink))),
        if (value != null) Flexible(flex: 0, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 190), child: Text(value!, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(15, line: 20, color: f.dim, tabular: true)))),
        ?right,
        if (right == null && arrow && onTap != null) Ic('chevR', size: 14, color: f.a(.5)),
      ]),
    );
    return onTap == null ? w : Pressable(onTap: onTap, scale: .985, selected: selected, toggled: toggled, child: w);
  }
}

class ToggleRow extends StatelessWidget {
  const ToggleRow(this.text, this.on, this.onChange, {super.key, this.icon});
  final String text;
  final String? icon;
  final bool on;
  final ValueChanged<bool> onChange;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    return ListRow(
      text, icon: icon, toggled: on,
      onTap: () {
        HapticFeedback.selectionClick();
        onChange(!on);
      },
      right: Native.glass ? GlassSwitch(on, dark: f.dark, color: Palette.toggle, onChange: onChange) : AnimatedContainer(
        duration: Motion.of(context, Motion.short), width: 52, height: 32, padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: on ? Palette.toggle : f.a(.18), borderRadius: BorderRadius.circular(16)),
        child: AnimatedAlign(
          duration: Motion.of(context, Motion.spring), curve: Motion.springCurve, alignment: on ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(width: 26, height: 26, decoration: const BoxDecoration(shape: BoxShape.circle, color: Palette.white, boxShadow: [BoxShadow(color: Color(0x4D000000), blurRadius: 3, offset: Offset(0, 1))])),
        ),
      ),
    );
  }
}

/// Row with a value pill. The list covers the content, the selection is green.
class Dropdown extends StatelessWidget {
  const Dropdown(this.text, this.options, this.current, this.onPick, {super.key});
  final String text;
  final List<String> options;
  final int current;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final i = current.clamp(0, math.max(0, options.length - 1)).toInt();
    return DropdownList(
      options: options, current: i, onPick: onPick,
      builder: (context, open, toggle) => ListRow(
        text, onTap: options.isEmpty ? null : toggle,
        right: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220),
          child: DropdownPill(options.isEmpty ? 'Keine' : options[i], open: open, onTap: options.isEmpty ? null : toggle, h: 36, fontSize: 14, w: FontWeight.w500, left: 14, gap: 8),
        ),
      ),
    );
  }
}

/// Capsule with text and arrow, opens a [DropdownList].
class DropdownPill extends StatelessWidget {
  const DropdownPill(this.text, {super.key, required this.open, required this.onTap, this.h = 48, this.fontSize = 18, this.w = FontWeight.w600, this.left = 20, this.gap = 16, this.arrow = true});
  final String text;
  final bool open, arrow;
  final VoidCallback? onTap;
  final double h, fontSize, left, gap;
  final FontWeight w;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context), k = h - (h > 40 ? 16 : 8), right = arrow ? (h - k) / 2 : left;
    final core = Container(height: h, padding: EdgeInsets.fromLTRB(left, 0, right, 0), child: Row(mainAxisSize: MainAxisSize.min, spacing: gap, children: [
      Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(fontSize, w: w, line: fontSize + 4, color: f.ink))),
      if (arrow) ChevronCircle(open, size: k),
    ]));
    if (Native.glass) {
      return GlassButton(text, text: text, fontSize: fontSize, w: w, icon: arrow ? 'chevD' : null, ic: k * .44, circle: arrow ? k : 0, turned: open, trailing: true, left: left, right: right, gap: arrow ? gap : 0, dark: f.dark, onTap: onTap, child: core);
    }
    return Pressable(onTap: onTap, label: text, child: DecoratedBox(decoration: BoxDecoration(color: f.a(.11), borderRadius: BorderRadius.circular(h / 2)), child: core));
  }
}

/// Arrow in a circle, turns when opening.
class ChevronCircle extends StatelessWidget {
  const ChevronCircle(this.open, {super.key, this.size = 28});
  final bool open;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedRotation(
        turns: open ? .5 : 0, duration: Motion.of(context, Motion.short), curve: Motion.ease,
        child: Container(width: size, height: size, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: Palette.of(context).a(.12)), child: Ic('chevD', size: size * .44)),
      );
}

/// Dropdown list that grows out of its trigger.
class DropdownList extends StatefulWidget {
  const DropdownList({super.key, required this.options, required this.current, required this.onPick, required this.builder, this.alignLeft = false});
  final List<String> options;
  final int current;
  final ValueChanged<int> onPick;
  final Widget Function(BuildContext, bool open, VoidCallback toggle) builder;
  final bool alignLeft;

  @override
  State<DropdownList> createState() => _DropdownListState();
}

class _DropdownListState extends State<DropdownList> with SingleTickerProviderStateMixin {
  final _portal = OverlayPortalController(), _link = LayerLink();
  late final _a = AnimationController(vsync: this, duration: Motion.short, reverseDuration: const Duration(milliseconds: 150));
  bool _open = false, _upwards = false;
  double _max = 300;

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  void _toggle() => _open ? _close() : _show();

  void _show() {
    FocusManager.instance.primaryFocus?.unfocus();
    final box = context.findRenderObject()! as RenderBox, over = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final y = box.localToGlobal(Offset.zero, ancestor: over).dy, pad = MediaQuery.viewPaddingOf(context);
    final below = over.size.height - y - box.size.height - math.max(12, pad.bottom), above = y - math.max(12, pad.top);
    final want = widget.options.length * Sizes.tapArea + 16;
    _upwards = want > below && above > below;
    _max = math.max(110, math.min(want, _upwards ? above : below));
    setState(() => _open = true);
    _portal.show();
    Motion.reduced(context) ? _a.value = 1 : _a.forward(from: 0);
  }

  Future<void> _close([int? pick]) async {
    if (!_open) return;
    setState(() => _open = false);
    if (pick != null) widget.onPick(pick);
    await _a.reverse();
    if (mounted && !_open) _portal.hide();
  }

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    return PopScope(
      canPop: !_open,
      onPopInvokedWithResult: (did, _) {
        if (!did) _close();
      },
      child: CompositedTransformTarget(
        link: _link,
        child: OverlayPortal(
          controller: _portal,
          overlayChildBuilder: (_) => Design(
            colors: f,
            child: Stack(children: [
              Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _close, excludeFromSemantics: true)),
              CompositedTransformFollower(
                link: _link, showWhenUnlinked: false,
                targetAnchor: _upwards ? (widget.alignLeft ? Alignment.topLeft : Alignment.topRight) : (widget.alignLeft ? Alignment.bottomLeft : Alignment.bottomRight),
                followerAnchor: _upwards ? (widget.alignLeft ? Alignment.bottomLeft : Alignment.bottomRight) : (widget.alignLeft ? Alignment.topLeft : Alignment.topRight),
                offset: Offset(widget.alignLeft ? 0 : -8, _upwards ? -4 : 4),
                child: Align(
                  alignment: _upwards ? (widget.alignLeft ? Alignment.bottomLeft : Alignment.bottomRight) : (widget.alignLeft ? Alignment.topLeft : Alignment.topRight),
                  child: FadeTransition(
                    opacity: _a,
                    child: ScaleTransition(
                      scale: Tween(begin: .95, end: 1.0).animate(CurvedAnimation(parent: _a, curve: Motion.ease)),
                      alignment: Alignment(widget.alignLeft ? -1 : 1, _upwards ? 1 : -1),
                      child: ControlSurface(
                        r: 26, flat: BoxDecoration(color: f.sheet, borderRadius: BorderRadius.circular(26), border: Border.all(color: f.a(.14)), boxShadow: [BoxShadow(color: f.shadow, blurRadius: 50, spreadRadius: -12, offset: const Offset(0, 20))]),
                        child: Container(constraints: BoxConstraints(minWidth: 210, maxWidth: 320, maxHeight: _max), padding: const EdgeInsets.all(8), child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: SingleChildScrollView(
                            controller: ScrollController(initialScrollOffset: math.max(0, math.min(widget.current * Sizes.tapArea - _max / 2 + 30, widget.options.length * Sizes.tapArea + 16 - _max))),
                            child: IntrinsicWidth(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                for (final (i, o) in widget.options.indexed)
                                  Pressable(
                                    onTap: () => _close(i), label: o, selected: i == widget.current, scale: .98,
                                    child: Container(
                                      height: Sizes.tapArea, padding: const EdgeInsets.symmetric(horizontal: 16), alignment: Alignment.centerLeft,
                                      decoration: BoxDecoration(color: i == widget.current ? Palette.ok : null, borderRadius: BorderRadius.circular(18)),
                                      child: Text(o, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(15, line: 20, color: i == widget.current ? Palette.okInk : f.ink)),
                                    ),
                                  ),
                              ]),
                            ),
                          ),
                        )),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
          child: widget.builder(context, _open, _toggle),
        ),
      ),
    );
  }
}

/// Row with minus and plus.
class StepperRow extends StatelessWidget {
  const StepperRow(this.text, this.value, this.onStep, {super.key});
  final String text, value;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    Widget k(String i, String l, int d) => Native.glass ? _HoldButton(onStep: () => onStep(d), label: '$text $l', icon: i, child: const SizedBox.square(dimension: 36)) : _HoldButton(
          onStep: () => onStep(d), label: '$text $l',
          child: SizedBox.square(dimension: Sizes.tapArea, child: Center(child: Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: f.a(.12)), child: Ic(i, size: 14, color: f.ink)))),
        );
    // The capsule is 44 high, the tap areas reach 2 beyond it
    return ListRow(text, right: Stack(children: [
      Positioned.fill(child: Padding(padding: const EdgeInsets.all(2), child: DecoratedBox(decoration: BoxDecoration(color: f.a(.10), borderRadius: BorderRadius.circular(22))))),
      Row(mainAxisSize: MainAxisSize.min, children: [
        k('minus', 'weniger', -1),
        ConstrainedBox(constraints: const BoxConstraints(minWidth: 54), child: Text(value, textAlign: TextAlign.center, style: disp(14, w: FontWeight.w500, line: 18, color: f.ink, tabular: true))),
        k('plus', 'mehr', 1),
      ]),
    ]));
  }
}

/// Button that keeps counting while held.
class _HoldButton extends StatefulWidget {
  const _HoldButton({required this.onStep, required this.label, required this.child, this.icon});
  final String? icon;
  final VoidCallback onStep;
  final String label;
  final Widget child;
  @override
  State<_HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<_HoldButton> {
  Timer? _t;
  void _stop() {
    _t?.cancel();
    _t = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  void _submit() => _t = Timer.periodic(const Duration(milliseconds: 90), (_) => widget.onStep());

  @override
  Widget build(BuildContext context) => Listener(
        onPointerUp: (_) => _stop(), onPointerCancel: (_) => _stop(),
        child: widget.icon != null
            ? SizedBox.square(dimension: Sizes.tapArea, child: Center(child: GlassButton(widget.label, icon: widget.icon, ic: 14, dark: Palette.of(context).dark, onTap: widget.onStep, onLong: _submit, child: widget.child)))
            : Pressable(onTap: widget.onStep, label: widget.label, onLong: _submit, child: widget.child),
      );
}

/// Row that is selected as a whole (devices, seasons, sorting).
class OptionRow extends StatelessWidget {
  const OptionRow(this.text, {super.key, required this.sel, this.onTap, this.icon, this.value, this.more = false});
  final String text;
  final String? icon, value;

  /// Leads to another view.
  final bool sel, more;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context), fg = sel ? Palette.okInk : f.ink, d = sel ? Palette.okInk.withValues(alpha: .7) : f.dim;
    return Pressable(
      onTap: onTap, scale: .985, selected: sel,
      child: AnimatedOpacity(
        opacity: onTap == null ? .45 : 1, duration: Motion.short,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: _highlighted(math.min(_InnerRadius.of(context) - 6, 25), Container(
          constraints: const BoxConstraints(minHeight: 50), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          child: Row(spacing: 12, children: [
            if (icon != null) Ic(icon!, size: 22, color: d),
            Expanded(child: Text(text, style: txt(16, line: 21, color: fg))),
            if (value != null) Text(value!, style: txt(15, line: 20, color: d, tabular: true)),
            if (more) Ic('chevR', size: 14, color: d),
          ]),
        ))),
      ),
    );
  }

  Widget _highlighted(double r, Widget w) => Native.glass && !sel ? w : ControlSurface(r: r, color: Palette.ok, flat: BoxDecoration(color: sel ? Palette.ok : Palette.ok.withValues(alpha: 0), borderRadius: BorderRadius.circular(r)), child: w);
}

/// Round check mark for multiple selection.
class CheckMark extends StatelessWidget {
  const CheckMark(this.on, {super.key});
  final bool on;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: Motion.of(context, Motion.short), width: 28, height: 28, alignment: Alignment.center,
        decoration: ShapeDecoration(color: on ? Palette.ok : Palette.ok.withValues(alpha: 0), shape: CircleBorder(side: BorderSide(width: 2, color: on ? Palette.ok : Palette.of(context).a(.28)))),
        child: on ? const Ic('check', size: 16, color: Palette.okInk) : null,
      );
}

/// Box around [OptionRow]s, gap of 6 to the highlight.
class OptionBox extends StatelessWidget {
  const OptionBox(this.children, {super.key, this.below = 14});
  final List<Widget> children;
  final double below;
  @override
  Widget build(BuildContext context) => RowBox([Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Column(children: children))], pad: EdgeInsets.only(bottom: below));
}

/// Two halves with a sliding highlight.
class SegmentSwitch extends StatelessWidget {
  const SegmentSwitch(this.names, this.current, this.onPick, {super.key});
  final List<String> names;
  final int current;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    if (Native.glass) return SizedBox(height: Sizes.tapArea, child: Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: GlassSegments(names, cur: current, onTap: onPick, dark: f.dark)));
    return SizedBox(
      height: Sizes.tapArea,
      child: Stack(children: [
        Container(
          margin: const EdgeInsets.symmetric(vertical: 2), padding: const EdgeInsets.all(4), decoration: BoxDecoration(color: f.a(.08), borderRadius: BorderRadius.circular(22)),
          child: AnimatedAlign(
            duration: Motion.of(context, Motion.spring), curve: Motion.springCurve, alignment: Alignment(names.length < 2 ? 0 : current * 2 / (names.length - 1) - 1, 0),
            child: FractionallySizedBox(widthFactor: 1 / names.length, child: DecoratedBox(decoration: BoxDecoration(color: f.a(.18), borderRadius: BorderRadius.circular(18)), child: const SizedBox.expand())),
          ),
        ),
        Row(children: [
          for (final (i, n) in names.indexed)
            Expanded(child: Pressable(onTap: () => onPick(i), label: n, selected: i == current, child: Center(child: Text(n, style: disp(15, w: FontWeight.w500, line: 20, color: f.ink))))),
        ]),
      ]),
    );
  }
}

/// Key of a character keyboard: a character or an icon.
class CharacterKey extends StatelessWidget {
  const CharacterKey(this.text, {super.key, required this.label, this.icon, this.h = 58, required this.onTap});
  final String? text, icon;
  final String label;
  final double h;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    final core = Container(height: h, alignment: Alignment.center, child: text == null ? Ic(icon!, size: 18, color: f.ink) : Text(text!, style: disp(22, line: 28, color: f.ink)));
    if (Native.glass) return GlassButton(label, icon: text == null ? icon : null, ic: 18, text: text, fontSize: 22, dark: f.dark, onTap: onTap, child: core);
    return Pressable(onTap: onTap, label: label, child: DecoratedBox(decoration: BoxDecoration(color: f.a(.09), borderRadius: BorderRadius.circular(h / 2)), child: core));
  }
}

/// Large round key in the middle of the direction pad.
class OkButton extends StatelessWidget {
  const OkButton({super.key, required this.onTap, required this.onLong});
  final VoidCallback onTap, onLong;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    if (Native.glass) return GlassButton('OK', text: 'OK', fontSize: 20, dark: f.dark, onTap: onTap, onLong: onLong, child: const SizedBox.square(dimension: 100));
    return Pressable(onTap: onTap, onLong: onLong, label: 'OK', child: Container(width: 100, height: 100, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: f.a(.16)), child: Text('OK', style: disp(20, line: 25, color: f.ink))));
  }
}

/// Key the size of an app tile.
class TileKey extends StatelessWidget {
  const TileKey(this.text, {super.key, required this.icon, required this.size, required this.onTap});
  final String text, icon;
  final Size size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context), core = SizedBox.fromSize(size: size, child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 8, children: [Ic(icon, size: 20, color: f.ink), Text(text, style: disp(14, line: 17, color: f.ink))]));
    if (Native.glass) return GlassButton(text, icon: icon, text: text, fontSize: 14, left: 12, right: 12, gap: 8, r: Sizes.image, dark: f.dark, onTap: onTap, child: core);
    return Pressable(onTap: onTap, label: text, child: DecoratedBox(decoration: _surface(f, r: Sizes.image), child: core));
  }
}

/// Looks like a search field and opens the search.
class SearchFieldButton extends StatelessWidget {
  const SearchFieldButton(this.text, {super.key, required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    final core = Container(height: 48, padding: const EdgeInsets.symmetric(horizontal: 18), child: Row(spacing: 12, children: [Ic('search', size: 20, color: f.ink), Text(text, style: txt(16, line: 21, color: f.dim))]));
    if (Native.glass) return GlassButton('Suchen', icon: 'search', text: text, w: FontWeight.w500, left: 18, right: 18, gap: 12, leading: true, dark: f.dark, onTap: onTap, child: core);
    return Pressable(onTap: onTap, scale: .985, label: 'Suchen', child: DecoratedBox(decoration: BoxDecoration(color: f.a(.08), borderRadius: BorderRadius.circular(24), border: Border.all(color: f.a(.2))), child: core));
  }
}

class InputField extends StatelessWidget {
  const InputField({super.key, this.label, required this.controller, this.hint, this.onChanged, this.onDone, this.password = false, this.auto = false, this.address = false, this.lead, this.trail, this.h = 52, this.focus, this.action, this.fill, this.below = 20});
  final String? label, hint;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged, onDone;
  final bool password, auto, address;
  final Widget? lead, trail;

  /// [below]: how much stays visible under the field when the keyboard opens.
  final double h, below;
  final FocusNode? focus;
  final TextInputAction? action;
  final Iterable<String>? fill;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    final field = Semantics(
      label: label ?? hint,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: h),
        child: ControlSurface(r: h / 2, flat: BoxDecoration(color: f.a(.08), borderRadius: BorderRadius.circular(h / 2), border: Border.all(color: f.a(.2))), child: CupertinoTextField(
          scrollPadding: EdgeInsets.fromLTRB(20, 20, 20, below),
          controller: controller, focusNode: focus, autofocus: auto, obscureText: password, onChanged: onChanged, onSubmitted: onDone, placeholder: hint, prefix: lead, suffix: trail,
          autocorrect: false, enableSuggestions: !address && !password, textCapitalization: TextCapitalization.none, keyboardType: address ? TextInputType.url : TextInputType.text, textInputAction: action, autofillHints: fill,
          padding: EdgeInsets.fromLTRB(lead == null ? 20 : 10, (h - 23) / 2, trail == null ? 20 : 8, (h - 23) / 2), cursorColor: f.ink, keyboardAppearance: f.dark ? Brightness.dark : Brightness.light,
          style: txt(16, line: 21, color: f.ink), placeholderStyle: txt(16, line: 21, color: f.a(.5)),
          decoration: null,
        )),
      ),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (label != null) Padding(padding: const EdgeInsets.fromLTRB(20, 0, 0, 8), child: ExcludeSemantics(child: Text(label!, style: txt(14, line: 20, color: f.dim)))),
      // With a button in the field both stay separate for screen readers
      trail == null ? MergeSemantics(child: field) : field,
    ]);
  }
}

// ---------- Displays ----------

class ConnectionStatus extends StatelessWidget {
  const ConnectionStatus(this.ok, {super.key});
  final bool ok;
  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context), c = ok ? f.okText : f.errText;
    return Container(
      height: 28, padding: const EdgeInsets.symmetric(horizontal: 11), decoration: BoxDecoration(color: ok ? Palette.okFill : Palette.errFill, borderRadius: BorderRadius.circular(14)),
      child: Row(mainAxisSize: MainAxisSize.min, spacing: 7, children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: c)),
        Text(ok ? 'Verbunden' : 'Getrennt', style: txt(13, w: FontWeight.w500, line: 17, color: c)),
      ]),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.icon, this.title, {super.key, this.children = const []});
  final String icon, title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 90, 32, 0),
      child: Column(spacing: 14, children: [
        Container(width: 84, height: 84, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: f.a(.08)), child: Ic(icon, size: 34, color: f.dim)),
        Text(title, textAlign: TextAlign.center, style: disp(20, line: 26, color: f.ink)),
        ...children,
      ]),
    );
  }
}

class Spinner extends StatefulWidget {
  const Spinner({super.key, this.size = 28, this.color});
  final double size;
  final Color? color;
  @override
  State<Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<Spinner> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat();
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(turns: _a, child: CustomPaint(size: Size.square(widget.size), painter: _Arc(widget.color ?? Palette.of(context).ink)));
}

class _Arc extends CustomPainter {
  _Arc(this.c);
  final Color c;
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width * .11;
    canvas.drawArc((Offset.zero & s).deflate(w / 2), -math.pi / 2, math.pi * 1.5, false, Paint()..color = c..strokeWidth = w..strokeCap = StrokeCap.round..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_Arc o) => o.c != c;
}

Color nameColor(String name) {
  var h = 0;
  for (final c in name.trim().toLowerCase().runes) {
    h = (h * 31 + c) & 0xFFFFFFFF;
  }
  return Palette.avatars[h % 8];
}

/// Circle with the initial in a fixed colour, with the photo on top if there is one.
class Avatar extends StatelessWidget {
  const Avatar(this.name, this.size, {super.key, this.image, this.twoLetters = false});
  final String name;
  final double size;
  final String? image;
  final bool twoLetters;

  @override
  Widget build(BuildContext context) {
    final w = name.trim().split(RegExp(r'\s+')), t = name.trim().isEmpty ? '?' : twoLetters && w.length > 1 ? '${w.first.characters.first}${w.last.characters.first}' : w.first.characters.first;
    return ClipOval(
      child: Container(
        width: size, height: size, color: nameColor(name), alignment: Alignment.center,
        child: Stack(alignment: Alignment.center, fit: StackFit.expand, children: [
          Center(child: Text(t.toUpperCase(), style: disp(size * .4, line: size * .4, color: Palette.white))),
          if (image != null) CachedNetworkImage(imageUrl: image!, fit: BoxFit.cover, errorWidget: (_, _, _) => const SizedBox(), fadeInDuration: Motion.short),
        ]),
      ),
    );
  }
}

/// Picture from the network or a download, softly faded in.
class RemoteImage extends StatelessWidget {
  const RemoteImage(this.url, {super.key, this.fit = BoxFit.cover, this.fallback, this.align = Alignment.center});
  final String? url, fallback;
  final BoxFit fit;
  final Alignment align;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context), blank = ColoredBox(color: f.ph, child: const SizedBox.expand());
    if (url == null) return blank;
    if (url!.startsWith('/')) return Image.file(file(url!), fit: fit, alignment: align, width: double.infinity, height: double.infinity, errorBuilder: (_, _, _) => blank);
    return CachedNetworkImage(
      imageUrl: url!, fit: fit, alignment: align, width: double.infinity, height: double.infinity, fadeInDuration: Motion.short, fadeOutDuration: Duration.zero,
      placeholder: (_, _) => blank, errorWidget: (_, _, _) => fallback == null ? blank : RemoteImage(fallback, fit: fit, align: align),
    );
  }
}

/// 16:9 with radius 16.
class PictureTile extends StatelessWidget {
  const PictureTile(this.url, {super.key, this.r = Sizes.image, this.children = const [], this.fallback});
  final String? url, fallback;
  final double r;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 16 / 9,
        child: ClipRRect(borderRadius: BorderRadius.circular(r), child: Stack(fit: StackFit.expand, children: [RemoteImage(url, fallback: fallback), ...children])),
      );
}

/// Thin progress, e.g. below "Weiterschauen".
class ProgressLine extends StatelessWidget {
  const ProgressLine(this.value, {super.key, this.color, this.back, this.h = 4});
  final double value, h;
  final Color? color, back;
  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(h / 2),
      child: Container(
        height: h, color: back ?? f.a(.22), alignment: Alignment.centerLeft,
        child: FractionallySizedBox(widthFactor: value.clamp(0, 1), child: DecoratedBox(decoration: BoxDecoration(color: color ?? f.ink, borderRadius: BorderRadius.circular(h / 2)), child: const SizedBox.expand())),
      ),
    );
  }
}

class InfoBadge extends StatelessWidget {
  const InfoBadge(this.text, {super.key, this.star = false});
  final String text;
  final bool star;
  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    return Container(
      height: 24, padding: const EdgeInsets.symmetric(horizontal: 9), decoration: BoxDecoration(color: f.a(.12), borderRadius: BorderRadius.circular(12)),
      child: Center(widthFactor: 1, child: Text(star ? '★ $text' : text, style: txt(12.5, w: FontWeight.w500, line: 16, color: star ? f.warm : f.ink))),
    );
  }
}

/// Placeholder the size of what is still loading. Put it into a [Shimmer].
class Block extends StatelessWidget {
  const Block({super.key, this.w, required this.h, this.r = 7});
  final double? w;
  final double h, r;
  @override
  Widget build(BuildContext context) => Container(width: w, height: h, decoration: BoxDecoration(color: Palette.of(context).a(.12), borderRadius: BorderRadius.circular(r)));
}

/// Runs a light stripe across placeholders.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});
  final Widget child;
  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Motion.reduced(context) ? _a.stop() : _a.repeat();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Palette.of(context).ink;
    return Semantics(
      label: 'Wird geladen', excludeSemantics: true,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _a, child: widget.child,
          builder: (_, w) => ShaderMask(
            blendMode: BlendMode.srcATop,
            // At 0 and 1 the stripe is beside the surface
            shaderCallback: (r) => LinearGradient(
              begin: Alignment(_a.value * 4 - 3, 0), end: Alignment(_a.value * 4 - 1, 0),
              colors: [c.withValues(alpha: 0), c.withValues(alpha: .16), c.withValues(alpha: 0)],
            ).createShader(r),
            child: w,
          ),
        ),
      ),
    );
  }
}

/// Slider for position and volume. [thick] = without a knob.
class TrackSlider extends StatefulWidget {
  const TrackSlider(this.value, {super.key, required this.onChange, this.onEnd, this.label = 'Position', this.thick = false, this.marks = const [], this.buffer = 0, this.track});
  final double value, buffer;
  final ValueChanged<double> onChange;
  final ValueChanged<double>? onEnd;
  final String label;
  final bool thick;
  final List<double> marks;
  final Color? track;

  @override
  State<TrackSlider> createState() => _TrackSliderState();
}

class _TrackSliderState extends State<TrackSlider> {
  double? _v;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context), v = (_v ?? widget.value).clamp(0.0, 1.0), h = widget.thick ? 10.0 : 6.0;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      void move(double x) {
        final n = (x / w).clamp(0.0, 1.0);
        setState(() => _v = n);
        widget.onChange(n);
      }

      void end() {
        final n = _v;
        if (n == null) return;
        setState(() => _v = null);
        widget.onEnd?.call(n);
      }

      void step(double d) {
        final n = (widget.value + d).clamp(0.0, 1.0);
        widget.onChange(n);
        widget.onEnd?.call(n);
      }

      return Semantics(
        slider: true, label: widget.label, value: '${(v * 100).round()} %', increasedValue: '${((v + .04).clamp(0, 1) * 100).round()} %', decreasedValue: '${((v - .04).clamp(0, 1) * 100).round()} %', onIncrease: () => step(.04), onDecrease: () => step(-.04),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (d) => move(d.localPosition.dx),
          onHorizontalDragUpdate: (d) => move(d.localPosition.dx),
          onHorizontalDragEnd: (_) => end(), onHorizontalDragCancel: end,
          onTapUp: (d) {
            move(d.localPosition.dx);
            end();
          },
          child: SizedBox(
            height: 44,
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(h / 2),
                child: SizedBox(
                  height: h, width: w,
                  child: Stack(children: [
                    Positioned.fill(child: ColoredBox(color: widget.track ?? f.a(.2))),
                    if (widget.buffer > 0) Positioned(left: 0, top: 0, bottom: 0, width: w * widget.buffer.clamp(0, 1), child: ColoredBox(color: f.a(.22))),
                    Positioned(left: 0, top: 0, bottom: 0, width: w * v, child: ColoredBox(color: f.ink)),
                    for (final m in widget.marks) Positioned(left: w * m - 1.5, top: 0, bottom: 0, width: 3, child: const ColoredBox(color: Color(0x8C000000))),
                  ]),
                ),
              ),
              // As on iOS 26: a white knob at rest, a lens of glass while dragging
              if (Native.glass && (!widget.thick || _v != null))
                Positioned(
                  left: (w * v - 18).clamp(-6, math.max(-6, w - 30)),
                  child: AnimatedScale(
                    scale: _v == null ? 1 : 1.35, duration: Motion.of(context, Motion.short), curve: Motion.springCurve,
                    child: SizedBox(width: 36, height: 22, child: _v == null ? const DecoratedBox(decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.all(Radius.circular(11)), boxShadow: [BoxShadow(color: Color(0x4D000000), blurRadius: 4, offset: Offset(0, 1))])) : GlassSurface(r: 11, dark: f.dark, clear: true)),
                  ),
                )
              else if (!widget.thick)
                Positioned(
                  left: w * v - 8,
                  child: AnimatedScale(scale: _v == null ? 1 : 1.4, duration: Motion.of(context, Motion.short), curve: Motion.springCurve, child: Container(width: 16, height: 16, decoration: BoxDecoration(shape: BoxShape.circle, color: f.ink))),
                ),
            ]),
          ),
        ),
      );
    });
  }
}

/// Number whose digits roll when it changes.
class RollingNumber extends StatelessWidget {
  const RollingNumber(this.text, this.style, {super.key});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final s = style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final h = (s.fontSize ?? 14) * (s.height ?? 1.2);
    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, c) in text.split('').indexed)
            if (int.tryParse(c) case final int d)
              ClipRect(
                child: SizedBox(
                  height: h,
                  child: TweenAnimationBuilder(
                    key: ValueKey(text.length - i), tween: Tween(end: d.toDouble()), duration: Motion.of(context, const Duration(milliseconds: 500)), curve: Motion.ease,
                    builder: (_, v, _) => Stack(clipBehavior: Clip.none, children: [
                      Opacity(opacity: 0, child: Text('0', style: s)),
                      for (var n = 0; n < 10; n++)
                        if ((n - v).abs() < 1) Positioned(top: (n - v) * h, child: Text('$n', style: s)),
                    ]),
                  ),
                ),
              )
            else
              Text(c, style: s),
        ]),
      ),
    );
  }
}

/// Height that opens and closes softly.
class Expandable extends StatelessWidget {
  const Expandable({super.key, required this.open, required this.child});
  final bool open;
  final Widget child;
  @override
  Widget build(BuildContext context) => ClipRect(
        child: AnimatedAlign(
          duration: Motion.of(context, const Duration(milliseconds: 420)), curve: Motion.ease, alignment: Alignment.topCenter, heightFactor: open ? 1 : 0,
          child: ExcludeSemantics(excluding: !open, child: IgnorePointer(ignoring: !open, child: child)),
        ),
      );
}

/// Lets list entries appear from below one after another.
class Entrance extends StatelessWidget {
  const Entrance(this.index, {super.key, required this.child});
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (Motion.reduced(context)) return child;
    final wait = math.min(index, 8) * 40;
    return TweenAnimationBuilder(
      tween: Tween(begin: 0.0, end: 1.0), duration: Duration(milliseconds: 240 + wait), curve: Interval(wait / (240 + wait), 1, curve: Motion.ease),
      builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 8 * (1 - v)), child: c)), child: child,
    );
  }
}

// ---------- Pages ----------

/// Limits forms and controls on wide devices.
class FormWidth extends StatelessWidget {
  const FormWidth({super.key, required this.child, this.alignLeft = false});
  final Widget child;
  final bool alignLeft;
  @override
  Widget build(BuildContext context) => Align(alignment: alignLeft ? Alignment.topLeft : Alignment.topCenter, heightFactor: 1, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: Sizes.formWidth), child: child));
}

/// Background of every page: background colour with a warm glow on the left.
class PageBackground extends StatelessWidget {
  const PageBackground({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: f.bg),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(-1, -.56), radius: .9, colors: [f.glow, f.glow.withValues(alpha: 0)], stops: const [0, .8], transform: const _OvalTransform())),
        child: DefaultTextStyle(style: txt(15, line: 20, color: f.ink), child: IconTheme(data: IconThemeData(color: f.ink), child: child)),
      ),
    );
  }
}

class _OvalTransform extends GradientTransform {
  const _OvalTransform();
  @override
  Matrix4? transform(Rect b, {TextDirection? textDirection}) {
    final y = b.top + b.height * .22;
    return Matrix4.identity()..translateByDouble(0, y, 0, 1)..scaleByDouble(1, b.height * .46 / (b.width * .9), 1, 1)..translateByDouble(0, -y, 0, 1);
  }
}

/// Header of the four main pages.
class PageHeader extends StatelessWidget {
  const PageHeader(this.title, {super.key, this.actions = const []});
  final String title;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 14, 12),
        child: GlassGroup(child: SizedBox(height: 48, child: Row(spacing: Native.glass ? 8 : 4, children: [
          Expanded(child: Semantics(header: true, child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(32, w: FontWeight.w700, line: 38, spacing: -.028, color: Palette.of(context).ink)))),
          for (final a in actions) a,
        ]))),
      );
}

/// Header of a subpage with a back button.
class SubpageHeader extends StatelessWidget {
  const SubpageHeader(this.title, {super.key, this.right, this.onBack});
  final String title;
  final Widget? right;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 18),
        child: GlassGroup(child: Row(spacing: 10, children: [
          RoundButton('back', 'Zurück', ic: 20, onTap: onBack ?? () => Navigator.of(context).maybePop()),
          Expanded(child: Semantics(header: true, child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(22, w: FontWeight.w700, line: 28, spacing: -.02, color: Palette.of(context).ink)))),
          ?right,
        ])),
      );
}

class TitleRow extends StatelessWidget {
  const TitleRow(this.title, {super.key, this.onTap});
  final String title;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    final t = Padding(
      padding: const EdgeInsets.fromLTRB(Sizes.margin, 0, Sizes.margin, 10),
      child: Row(spacing: 6, children: [
        Flexible(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(20, w: FontWeight.w700, line: 26, spacing: -.015, color: f.ink))),
        if (onTap != null) Ic('chevR', size: 14, color: f.a(.5)),
      ]),
    );
    return onTap == null ? Semantics(header: true, child: t) : Pressable(onTap: onTap, scale: .98, child: t);
  }
}

/// Horizontal row with a heading. The last tile is cut off.
class MediaRow extends StatelessWidget {
  const MediaRow(this.title, {super.key, required this.children, required this.h, this.onTap, this.gap = Sizes.gap, this.below = 26});
  final String title;
  final List<Widget> children;
  final double h, gap, below;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: below),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title.isNotEmpty) TitleRow(title, onTap: onTap),
          SizedBox(
            height: h,
            child: ListView.separated(
              scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: Sizes.margin), itemCount: children.length,
              separatorBuilder: (_, _) => SizedBox(width: gap), itemBuilder: (_, i) => children[i],
            ),
          ),
        ]),
      );
}

/// Sheet from below. iPhone: floating with a gap of 8, the corners run parallel to those of the screen, Android: flush with radius 28.
/// Header of a sheet with several views. [pinned] stays while scrolling, [jumpKey] scrolls to the top when it changes.
class SheetHeader {
  const SheetHeader(this.title, {this.onBack, this.pinned, this.jumpKey});
  final String title;
  final VoidCallback? onBack;
  final WidgetBuilder? pinned;
  final Object? jumpKey;
}

Future<T?> showSheet<T>(BuildContext context, String title, WidgetBuilder body, {WidgetBuilder? footer, ValueListenable<SheetHeader>? header}) =>
    Navigator.of(context, rootNavigator: true).push(_SheetRoute<T>(header ?? ValueNotifier(SheetHeader(title)), body, footer, Palette.of(context)));

class _SheetRoute<T> extends PopupRoute<T> {
  _SheetRoute(this.header, this.body, this.footer, this.colors);
  final ValueListenable<SheetHeader> header;
  final WidgetBuilder body;
  final WidgetBuilder? footer;
  final Palette colors;

  @override
  Color? get barrierColor => Palette.scrim;
  @override
  bool get barrierDismissible => true;
  @override
  String? get barrierLabel => 'Schließen';
  @override
  Duration get transitionDuration => Motion.spring;
  @override
  Duration get reverseTransitionDuration => Motion.exit;

  @override
  Widget buildPage(BuildContext context, Animation<double> a, Animation<double> b) => _Sheet(this);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> a, Animation<double> b, Widget child) {
    if (Motion.reduced(context)) return FadeTransition(opacity: a, child: child);
    return AnimatedBuilder(
      animation: a, child: child,
      builder: (_, c) => FractionalTranslation(translation: Offset(0, 1 - (a.status == AnimationStatus.reverse ? Motion.ease.flipped.transform(a.value) : Motion.springCurve.transform(a.value))), child: c),
    );
  }
}

class _Sheet extends StatefulWidget {
  const _Sheet(this.r);
  final _SheetRoute r;
  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  double _drag = 0;

  static const _gap = 8.0, _inner = 16.0;

  Widget _withGlass(Palette f, double r, Widget w) => Native.glass ? Stack(fit: StackFit.passthrough, children: [Positioned.fill(child: GlassSurface(r: r, dark: f.dark)), w]) : w;

  @override
  Widget build(BuildContext context) {
    final f = widget.r.colors, mq = MediaQuery.of(context), ios = isIos;
    final r = Sizes.screenCorner(mq.size) - _gap;
    final corners = ios ? BorderRadius.circular(r) : const BorderRadius.vertical(top: Radius.circular(28));
    final below = ios ? 0.0 : mq.viewPadding.bottom, wideScreen = mq.size.width > 560;
    void drag(DragUpdateDetails d) => setState(() => _drag = math.max(-24, _drag + d.delta.dy * (_drag < 0 ? .3 : 1)));
    void release(DragEndDetails d) {
      if (_drag > 110 || d.velocity.pixelsPerSecond.dy > 700) {
        Navigator.of(context).pop();
      } else {
        setState(() => _drag = 0);
      }
    }

    return Design(
      colors: f,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: AnimatedPadding(
          duration: Motion.short, curve: Motion.ease, padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
          child: Transform.translate(
            offset: Offset(0, _drag),
            child: Container(
              width: wideScreen ? 520 : null, margin: ios ? const EdgeInsets.all(_gap) : null,
              constraints: BoxConstraints(maxHeight: (mq.size.height - mq.viewInsets.bottom) * .8),
              // Extended downwards so no gap flashes while springing in
              decoration: Native.glass ? null : BoxDecoration(color: f.sheet, borderRadius: corners, border: ios ? Border.all(color: f.a(.10)) : null, boxShadow: ios ? null : [BoxShadow(color: f.sheet, offset: const Offset(0, 40))]),
              child: _withGlass(f, r, ClipRRect(
                borderRadius: corners,
                child: DefaultTextStyle(
                  style: txt(15, line: 20, color: f.ink),
                  child: ValueListenableBuilder(valueListenable: widget.r.header, builder: (context, header, _) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque, onVerticalDragUpdate: drag, onVerticalDragEnd: release,
                      child: Column(children: [
                        Container(width: 36, height: 5, margin: EdgeInsets.only(top: ios ? 8 : 14), decoration: BoxDecoration(color: f.a(.28), borderRadius: BorderRadius.circular(3))),
                        Padding(
                          padding: EdgeInsets.fromLTRB(header.onBack == null ? 24 : 12, 4, 12, 4),
                          child: Row(children: [
                            if (header.onBack != null) Padding(padding: const EdgeInsets.only(right: 8), child: RoundButton('back', 'Zurück', size: 40, onTap: header.onBack)),
                            Expanded(child: Semantics(header: true, child: Text(header.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: disp(22, w: FontWeight.w700, line: 28, spacing: -.02, color: f.ink)))),
                            RoundButton('close', 'Schließen', size: 40, ic: 16, onTap: () => Navigator.of(context).pop()),
                          ]),
                        ),
                      ]),
                    ),
                    if (header.pinned != null) Builder(builder: header.pinned!),
                    Flexible(child: SingleChildScrollView(key: ValueKey((header.title, header.jumpKey)), padding: EdgeInsets.fromLTRB(_inner, 4, _inner, widget.r.footer == null ? (ios ? _inner : 20) + below : 6), child: _InnerRadius(r: ios ? math.max(Sizes.box, r - _inner) : Sizes.box, child: Builder(builder: widget.r.body)))),
                    if (widget.r.footer != null) Padding(padding: EdgeInsets.fromLTRB(_inner, 8, _inner, (ios ? _inner : 20) + below), child: Builder(builder: widget.r.footer!)),
                  ])),
                ),
              )),
            ),
          ),
        ),
      ),
    );
  }
}

/// Short notice above the bar.
class Notice {
  static final navigator = GlobalKey<NavigatorState>();
  static OverlayEntry? _e;
  static Timer? _t;

  static void show(String text) {
    final o = navigator.currentState?.overlay;
    if (o == null) return;
    _t?.cancel();
    _e?.remove();
    final gone = ValueNotifier(false);
    late final OverlayEntry e;
    e = _e = OverlayEntry(builder: (c) {
      final landscape = MediaQuery.sizeOf(c).height < 500;
      return Positioned(
        left: 24, right: 24, bottom: (landscape ? 90 : 182) + MediaQuery.viewInsetsOf(c).bottom,
        child: IgnorePointer(
          child: Center(
            child: ValueListenableBuilder(
              valueListenable: gone,
              builder: (_, w, child) => TweenAnimationBuilder(
                tween: Tween(begin: 0.0, end: w ? 0.0 : 1.0), duration: w ? Motion.exit : Motion.short, curve: Motion.ease,
                builder: (_, v, _) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child)),
              ),
              child: Semantics(
                liveRegion: true,
                child: ControlSurface(
                  r: 22, dark: true, flat: BoxDecoration(color: Palette.notice, borderRadius: BorderRadius.circular(22)),
                  child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12), child: Text(text, textAlign: TextAlign.center, style: txt(14, line: 19, color: Palette.white))),
                ),
              ),
            ),
          ),
        ),
      );
    });
    o.insert(e);
    _t = Timer(const Duration(milliseconds: 2600), () {
      gone.value = true;
      _t = Timer(const Duration(milliseconds: 200), () {
        if (_e == e) {
          e.remove();
          _e = null;
        }
      });
    });
  }
}
