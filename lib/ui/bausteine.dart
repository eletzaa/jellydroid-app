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
export 'liquid.dart' show GlasGruppe;
import 'plattform.dart';
import 'theme.dart';

export 'icons.dart';
export 'plattform.dart' show istIos;
export 'theme.dart';

/// Druckgefühl aller Knöpfe: auf 0,96 verkleinern, beim Loslassen zurückfedern.
class Druck extends StatefulWidget {
  const Druck({super.key, required this.child, this.onTap, this.onLong, this.label, this.selected, this.toggled, this.licht = false, this.scale = .96, this.hit = HitTestBehavior.opaque});
  final Widget child;
  final VoidCallback? onTap, onLong;
  final String? label;
  final bool? selected, toggled;

  /// Ohne eigene Glasfläche: ab iOS 26 wächst der Knopf und leuchtet rund auf.
  final bool licht;
  final double scale;
  final HitTestBehavior hit;

  @override
  State<Druck> createState() => _DruckState();
}

class _DruckState extends State<Druck> {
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
            scale: !_down ? 1 : widget.licht && Native.glas ? 1.15 : widget.scale,
            duration: Zeit.von(context, _down ? Zeit.druck : Zeit.feder),
            curve: _down ? Zeit.weich : Zeit.federn,
            child: !widget.licht || !Native.glas ? widget.child : AnimatedContainer(duration: Zeit.von(context, Zeit.kurz), decoration: ShapeDecoration(shape: const CircleBorder(), color: Farben.of(context).a(_down ? .16 : 0)), child: widget.child),
          ),
        ),
      );
}

BoxDecoration _flaeche(Farben f, {double r = 24, double a = .10, double b = .16}) =>
    BoxDecoration(color: f.a(a), borderRadius: BorderRadius.circular(r), border: b == 0 ? null : Border.all(color: f.a(b)));

/// Fläche eines Bedienelements: ab iOS 26 Liquid Glass, sonst [flach]. [farbe] tönt das Glas.
class Griff extends StatelessWidget {
  const Griff({super.key, required this.child, required this.r, required this.flach, this.farbe, this.dunkel, this.clip = Clip.none});
  final Widget child;
  final double r;
  final BoxDecoration flach;
  final Color? farbe;
  final bool? dunkel;
  final Clip clip;

  @override
  Widget build(BuildContext context) => Native.glas
      ? Stack(fit: StackFit.passthrough, children: [
          Positioned.fill(child: Glasbild(r: r, dunkel: dunkel ?? Farben.of(context).dark, farbe: farbe)),
          clip == Clip.none ? child : ClipRRect(borderRadius: BorderRadius.circular(r), clipBehavior: clip, child: child),
        ])
      : AnimatedContainer(duration: Zeit.von(context, Zeit.kurz), decoration: flach, clipBehavior: clip, child: child);
}

/// Schwebende Flächen auf Bildern: Liquid Glass ab iOS 26, sonst Milchglas.
class Glas extends StatelessWidget {
  const Glas({super.key, required this.child, this.r = 24, this.blur = 14, this.color, this.border});
  final Widget child;
  final double r, blur;
  final Color? color, border;

  @override
  Widget build(BuildContext context) => Native.glas ? Stack(fit: StackFit.passthrough, children: [Positioned.fill(child: Glasbild(r: r, dunkel: true)), child]) : ClipRRect(
        borderRadius: BorderRadius.circular(r),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: DecoratedBox(
            position: DecorationPosition.background,
            decoration: BoxDecoration(color: color ?? Farben.bildglas, borderRadius: BorderRadius.circular(r), border: Border.all(color: border ?? Farben.bildrand)),
            child: child,
          ),
        ),
      );
}

/// Schwebende Leisten: Liquid Glass ab iOS 26, sonst Milchglas.
class Leistenglas extends StatelessWidget {
  const Leistenglas({super.key, required this.child, required this.r, this.deckung = .8});
  final Widget child;
  final double r, deckung;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    if (!Native.glas) return Glas(r: r, blur: 26, color: f.glas.withValues(alpha: deckung), border: f.rand, child: child);
    return Stack(fit: StackFit.passthrough, children: [Positioned.fill(child: Glasbild(r: r, dunkel: f.dark)), child]);
  }
}

/// Oberer Rand wie bei iOS 26: was unter Uhr und Dynamic Island rollt, wird weich und läuft nach unten aus.
/// Höhe und Verlauf sind am Original gemessen (tool/randvergleich.swift). Erst da, wenn die Seite gerollt ist.
class Randblur extends StatefulWidget {
  const Randblur({super.key, required this.child});
  final Widget child;
  @override
  State<Randblur> createState() => _RandblurState();
}

class _RandblurState extends State<Randblur> {
  final _t = ValueNotifier(0.0);
  static const _stufen = 12, _staerke = 6.0;
  static const _orte = [0.0, .1, .2, .28, .44, .54, .64, .74, .84, 1.0], _deckung = [.83, .81, .75, .68, .48, .33, .20, .10, .04, .0];

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  bool _rollt(int tiefe, ScrollMetrics m) {
    if (tiefe == 0 && m.axis == Axis.vertical) _t.value = (m.pixels / 24).clamp(0, 1);
    return false;
  }

  static double _an(double u) {
    final i = _orte.lastIndexWhere((o) => o <= u).clamp(0, _orte.length - 2);
    return _deckung[i] + (_deckung[i + 1] - _deckung[i]) * (u - _orte[i]) / (_orte[i + 1] - _orte[i]);
  }

  @override
  Widget build(BuildContext context) {
    final oben = MediaQuery.viewPaddingOf(context).top, h = oben + 44, bg = Farben.of(context).bg;
    return Stack(children: [
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _rollt(n.depth, n.metrics),
        child: NotificationListener<ScrollUpdateNotification>(onNotification: (n) => _rollt(n.depth, n.metrics), child: widget.child),
      ),
      if (oben > 0)
        Positioned(
          top: 0, left: 0, right: 0, height: h,
          child: IgnorePointer(
            child: ValueListenableBuilder(
              valueListenable: _t,
              builder: (_, t, _) => Native.glas
                  ? Glasrand(t, farbe: bg, orte: _orte, deckung: _deckung)
                  : t == 0
                  ? const SizedBox()
                  : BackdropGroup(
                      child: Stack(children: [
                        for (var i = 0; i < _stufen; i++)
                          Positioned(
                            left: 0, right: 0, top: h * i / _stufen, height: h / _stufen,
                            child: ClipRect(child: BackdropFilter.grouped(filter: ImageFilter.blur(sigmaX: _staerke * t * _an((i + .5) / _stufen), sigmaY: _staerke * t * _an((i + .5) / _stufen)), child: const SizedBox.expand())),
                          ),
                        Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: _orte, colors: [for (final d in _deckung) bg.withValues(alpha: d * t)])))),
                      ]),
                    ),
            ),
          ),
        ),
    ]);
  }
}

/// Textknopf: Kapsel mit eigenem Kreis fürs Symbol, überall 4 Abstand.
class Knopf extends StatelessWidget {
  const Knopf(this.text, {super.key, this.icon, this.onTap, this.primary = false, this.wide = false, this.h = 48, this.glas = false, this.busy = false});
  final String text;
  final String? icon;
  final VoidCallback? onTap;
  final bool primary, wide, glas, busy;
  final double h;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context), fg = primary ? f.inv : glas ? Farben.weiss : f.ink, slot = h - 8, small = h <= 40;
    final kreis = icon == null && !busy
        ? null
        : Container(
            width: slot, height: slot, alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: primary ? f.inv.withValues(alpha: .14) : fg.withValues(alpha: .12)),
            child: AnimatedSwitcher(
              duration: Zeit.von(context, Zeit.kurz),
              child: busy ? Dreher(key: const ValueKey(0), size: small ? 14 : 18, color: fg) : Ic(icon!, key: ValueKey(icon), size: small ? 16 : 20, color: fg),
            ),
          );
    final label = Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: disp(small ? 14 : 16, line: 20, color: fg));
    final inhalt = Row(mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
      ?kreis,
      if (kreis != null) const SizedBox(width: 10),
      if (wide) Expanded(child: Padding(padding: EdgeInsets.only(right: kreis == null ? 0 : slot * .7), child: label)) else Flexible(child: label),
    ]);
    final pad = EdgeInsets.only(left: kreis == null ? (small ? 16 : 22) : 4, right: small ? 16 : 22);
    final aus = onTap == null && !busy;
    Widget blass(Widget c) => AnimatedOpacity(opacity: aus ? .4 : 1, duration: Zeit.kurz, child: c);
    final kern = Container(constraints: BoxConstraints(minHeight: h), padding: pad, child: inhalt);
    Widget w = glas && !primary
        ? Glas(r: h / 2, child: kern)
        : Griff(
            r: h / 2,
            flach: primary ? BoxDecoration(color: f.ink, borderRadius: BorderRadius.circular(h / 2)) : _flaeche(f, r: h / 2),
            child: kern,
          );
    if (Native.glas) {
      w = GlasTaste(
        text, icon: icon, ic: small ? 16 : 20, kreis: kreis == null ? 0 : slot, text: text, groesse: small ? 14 : 16, links: pad.left, rechts: pad.right, abstand: kreis == null ? 0 : 10, mitte: wide,
        dunkel: glas || f.dark, farbe: primary ? f.ink : null, schriftfarbe: primary ? f.inv : null, busy: busy, onTap: onTap, child: kern,
      );
      return h < Mass.tipp ? Padding(padding: EdgeInsets.symmetric(vertical: (Mass.tipp - h) / 2), child: w) : w;
    }
    w = blass(w);
    if (h < Mass.tipp) w = Padding(padding: EdgeInsets.symmetric(vertical: (Mass.tipp - h) / 2), child: w);
    return Druck(onTap: busy ? null : onTap, label: text, scale: wide ? .98 : .96, child: w);
  }
}

/// Runder Symbolknopf.
class Rund extends StatelessWidget {
  const Rund(this.icon, this.label, {super.key, this.onTap, this.onLong, this.size = 44, this.ic, this.on = false, this.glas = false, this.leer = false, this.hell = false});
  final String icon, label;
  final VoidCallback? onTap, onLong;
  final double size;
  final double? ic;

  /// Aktiv = grün. [glas] auf Bildern, [leer] ohne Fläche, [hell] = großer weißer Abspielknopf.
  final bool on, glas, leer, hell;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context), fg = on || hell ? Farben.okInk : glas ? Farben.weiss : f.ink, g = ic ?? (size <= 40 ? 18 : size >= 70 ? 34 : size >= 50 ? 24 : 21);
    if (Native.glas && !leer) {
      final t = GlasTaste(
        label, icon: icon, ic: g, dunkel: glas || f.dark, farbe: on ? Farben.ok : hell ? Farben.weiss : null, schriftfarbe: on || hell ? Farben.okInk : null, gewaehlt: on, onTap: onTap, onLong: onLong,
        child: SizedBox.square(dimension: size),
      );
      return size >= Mass.tipp ? t : SizedBox.square(dimension: Mass.tipp, child: Center(child: t));
    }
    final kind = SizedBox.square(
      dimension: size,
      child: Center(
        child: AnimatedSwitcher(
          duration: Zeit.von(context, Zeit.kurz),
          transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .8, end: 1.0).animate(a), child: c)),
          child: Ic(icon, key: ValueKey('$icon$on'), size: g, color: fg),
        ),
      ),
    );
    final Widget w;
    if (glas && !on) {
      w = Glas(r: size / 2, child: kind);
    } else {
      w = AnimatedContainer(
        duration: Zeit.von(context, Zeit.kurz),
        decoration: on
            ? const ShapeDecoration(color: Farben.ok, shape: CircleBorder())
            : hell
                ? const ShapeDecoration(color: Farben.weiss, shape: CircleBorder())
                : leer
                    ? const ShapeDecoration(color: Color(0x00000000), shape: CircleBorder())
                    : ShapeDecoration(color: f.a(.10), shape: CircleBorder(side: BorderSide(color: f.a(.16)))),
        child: kind,
      );
    }
    return Druck(onTap: onTap, onLong: onLong, label: label, licht: true, child: size >= Mass.tipp ? w : SizedBox.square(dimension: Mass.tipp, child: Center(child: w)));
  }
}

class Chip2 extends StatelessWidget {
  const Chip2(this.text, {super.key, required this.sel, required this.onTap});
  final String text;
  final bool sel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    final kern = Container(height: 36, padding: const EdgeInsets.symmetric(horizontal: 16), alignment: Alignment.center, child: Text(text, style: disp(15, w: FontWeight.w500, line: 20, color: sel ? Farben.okInk : f.ink)));
    const rand = EdgeInsets.symmetric(vertical: 6);
    if (Native.glas) {
      return Padding(padding: rand, child: GlasTaste(
        text, text: text, groesse: 15, w: FontWeight.w500, links: 16, rechts: 16, dunkel: f.dark, farbe: sel ? Farben.ok : null, schriftfarbe: sel ? Farben.okInk : null, gewaehlt: sel, onTap: onTap, child: kern,
      ));
    }
    return Druck(
      onTap: onTap, label: text, selected: sel,
      child: Padding(padding: rand, child: AnimatedContainer(duration: Zeit.von(context, Zeit.kurz), decoration: BoxDecoration(color: sel ? Farben.ok : f.a(.10), borderRadius: BorderRadius.circular(18)), child: kern)),
    );
  }
}

/// Waagerechte Auswahl. Der gewählte Chip rückt ins Bild.
class Chips extends StatefulWidget {
  const Chips(this.names, this.current, this.onPick, {super.key, this.pad = const EdgeInsets.fromLTRB(Mass.rand, 0, Mass.rand, 12)});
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
        if (c != null && mounted) Scrollable.ensureVisible(c, alignment: .5, duration: Zeit.von(context, Zeit.kurz), curve: Zeit.weich);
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
        child: GlasGruppe(child: Row(spacing: 8, children: [
          for (final (i, n) in widget.names.indexed) Chip2(n, key: _keys[i] ??= GlobalKey(), sel: i == widget.current, onTap: () => widget.onPick(i)),
        ])),
      );
}

// ---------- Zeilen ----------

/// Radius für Kästen in einem Blatt, damit sie dessen Ecken folgen.
class _Innen extends InheritedWidget {
  const _Innen({required this.r, required super.child});
  final double r;
  static double of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<_Innen>()?.r ?? Mass.kasten;
  @override
  bool updateShouldNotify(_Innen o) => o.r != r;
}

/// Kasten mit Zeilen, Radius 26. In einem Blatt folgt er dessen Ecken.
class Kasten extends StatelessWidget {
  const Kasten(this.children, {super.key, this.title, this.pad = const EdgeInsets.fromLTRB(Mass.rand, 0, Mass.rand, 26), this.linien = true});
  final List<Widget> children;
  final String? title;
  final EdgeInsets pad;
  final bool linien;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    return Padding(
      padding: pad,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (title != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(title!, style: disp(17, line: 22, color: f.ink))),
        Container(
          decoration: _flaeche(f, r: _Innen.of(context), a: .07, b: .08),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, c) in children.indexed) ...[
              if (i > 0 && linien) Container(height: 1, margin: const EdgeInsets.symmetric(horizontal: 18), color: f.a(.08)),
              c,
            ],
          ]),
        ),
      ]),
    );
  }
}

class Zeile extends StatelessWidget {
  const Zeile(this.text, {super.key, this.value, this.icon, this.onTap, this.right, this.pfeil = true, this.selected, this.toggled});
  final String text;
  final String? value, icon;
  final VoidCallback? onTap;
  final Widget? right;
  final bool pfeil;
  final bool? selected, toggled;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    final w = Container(
      constraints: const BoxConstraints(minHeight: Mass.zeile), padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 3),
      child: Row(spacing: 12, children: [
        if (icon != null) Ic(icon!, color: f.dim),
        Expanded(child: Text(text, style: txt(16, line: 21, color: f.ink))),
        if (value != null) Flexible(flex: 0, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 190), child: Text(value!, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(15, line: 20, color: f.dim, ziffern: true)))),
        ?right,
        if (right == null && pfeil && onTap != null) Ic('chevR', size: 14, color: f.a(.5)),
      ]),
    );
    return onTap == null ? w : Druck(onTap: onTap, scale: .985, selected: selected, toggled: toggled, child: w);
  }
}

class Schalter extends StatelessWidget {
  const Schalter(this.text, this.on, this.onChange, {super.key, this.icon});
  final String text;
  final String? icon;
  final bool on;
  final ValueChanged<bool> onChange;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    return Zeile(
      text, icon: icon, toggled: on,
      onTap: () {
        HapticFeedback.selectionClick();
        onChange(!on);
      },
      right: Native.glas ? GlasSchalter(on, dunkel: f.dark, farbe: Farben.schalter, onChange: onChange) : AnimatedContainer(
        duration: Zeit.von(context, Zeit.kurz), width: 52, height: 32, padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: on ? Farben.schalter : f.a(.18), borderRadius: BorderRadius.circular(16)),
        child: AnimatedAlign(
          duration: Zeit.von(context, Zeit.feder), curve: Zeit.federn, alignment: on ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(width: 26, height: 26, decoration: const BoxDecoration(shape: BoxShape.circle, color: Farben.weiss, boxShadow: [BoxShadow(color: Color(0x4D000000), blurRadius: 3, offset: Offset(0, 1))])),
        ),
      ),
    );
  }
}

/// Zeile mit Wertpille. Die Liste legt sich über den Inhalt, die Auswahl ist grün.
class Auswahl extends StatelessWidget {
  const Auswahl(this.text, this.options, this.current, this.onPick, {super.key});
  final String text;
  final List<String> options;
  final int current;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final i = current.clamp(0, math.max(0, options.length - 1)).toInt();
    return Liste(
      options: options, current: i, onPick: onPick,
      builder: (context, open, toggle) => Zeile(
        text, onTap: options.isEmpty ? null : toggle,
        right: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220),
          child: Klappknopf(options.isEmpty ? 'Keine' : options[i], open: open, onTap: options.isEmpty ? null : toggle, h: 36, groesse: 14, w: FontWeight.w500, links: 14, abstand: 8),
        ),
      ),
    );
  }
}

/// Kapsel mit Text und Pfeil, öffnet eine [Liste].
class Klappknopf extends StatelessWidget {
  const Klappknopf(this.text, {super.key, required this.open, required this.onTap, this.h = 48, this.groesse = 18, this.w = FontWeight.w600, this.links = 20, this.abstand = 16, this.pfeil = true});
  final String text;
  final bool open, pfeil;
  final VoidCallback? onTap;
  final double h, groesse, links, abstand;
  final FontWeight w;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context), k = h - (h > 40 ? 16 : 8), rechts = pfeil ? (h - k) / 2 : links;
    final kern = Container(height: h, padding: EdgeInsets.fromLTRB(links, 0, rechts, 0), child: Row(mainAxisSize: MainAxisSize.min, spacing: abstand, children: [
      Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(groesse, w: w, line: groesse + 4, color: f.ink))),
      if (pfeil) Winkel(open, size: k),
    ]));
    if (Native.glas) {
      return GlasTaste(text, text: text, groesse: groesse, w: w, icon: pfeil ? 'chevD' : null, ic: k * .44, kreis: pfeil ? k : 0, um: open, hinten: true, links: links, rechts: rechts, abstand: pfeil ? abstand : 0, dunkel: f.dark, onTap: onTap, child: kern);
    }
    return Druck(onTap: onTap, label: text, child: DecoratedBox(decoration: BoxDecoration(color: f.a(.11), borderRadius: BorderRadius.circular(h / 2)), child: kern));
  }
}

/// Pfeil im Kreis, dreht sich beim Öffnen.
class Winkel extends StatelessWidget {
  const Winkel(this.open, {super.key, this.size = 28});
  final bool open;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedRotation(
        turns: open ? .5 : 0, duration: Zeit.von(context, Zeit.kurz), curve: Zeit.weich,
        child: Container(width: size, height: size, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: Farben.of(context).a(.12)), child: Ic('chevD', size: size * .44)),
      );
}

/// Aufklappliste, die aus ihrem Auslöser wächst.
class Liste extends StatefulWidget {
  const Liste({super.key, required this.options, required this.current, required this.onPick, required this.builder, this.links = false});
  final List<String> options;
  final int current;
  final ValueChanged<int> onPick;
  final Widget Function(BuildContext, bool open, VoidCallback toggle) builder;
  final bool links;

  @override
  State<Liste> createState() => _ListeState();
}

class _ListeState extends State<Liste> with SingleTickerProviderStateMixin {
  final _portal = OverlayPortalController(), _link = LayerLink();
  late final _a = AnimationController(vsync: this, duration: Zeit.kurz, reverseDuration: const Duration(milliseconds: 150));
  bool _open = false, _hoch = false;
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
    final unten = over.size.height - y - box.size.height - math.max(12, pad.bottom), oben = y - math.max(12, pad.top);
    final want = widget.options.length * Mass.tipp + 16;
    _hoch = want > unten && oben > unten;
    _max = math.max(110, math.min(want, _hoch ? oben : unten));
    setState(() => _open = true);
    _portal.show();
    Zeit.ruhig(context) ? _a.value = 1 : _a.forward(from: 0);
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
    final f = Farben.of(context);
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
            farben: f,
            child: Stack(children: [
              Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _close, excludeFromSemantics: true)),
              CompositedTransformFollower(
                link: _link, showWhenUnlinked: false,
                targetAnchor: _hoch ? (widget.links ? Alignment.topLeft : Alignment.topRight) : (widget.links ? Alignment.bottomLeft : Alignment.bottomRight),
                followerAnchor: _hoch ? (widget.links ? Alignment.bottomLeft : Alignment.bottomRight) : (widget.links ? Alignment.topLeft : Alignment.topRight),
                offset: Offset(widget.links ? 0 : -8, _hoch ? -4 : 4),
                child: Align(
                  alignment: _hoch ? (widget.links ? Alignment.bottomLeft : Alignment.bottomRight) : (widget.links ? Alignment.topLeft : Alignment.topRight),
                  child: FadeTransition(
                    opacity: _a,
                    child: ScaleTransition(
                      scale: Tween(begin: .95, end: 1.0).animate(CurvedAnimation(parent: _a, curve: Zeit.weich)),
                      alignment: Alignment(widget.links ? -1 : 1, _hoch ? 1 : -1),
                      child: Griff(
                        r: 26, flach: BoxDecoration(color: f.blatt, borderRadius: BorderRadius.circular(26), border: Border.all(color: f.a(.14)), boxShadow: [BoxShadow(color: f.schatten, blurRadius: 50, spreadRadius: -12, offset: const Offset(0, 20))]),
                        child: Container(constraints: BoxConstraints(minWidth: 210, maxWidth: 320, maxHeight: _max), padding: const EdgeInsets.all(8), child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: SingleChildScrollView(
                            controller: ScrollController(initialScrollOffset: math.max(0, math.min(widget.current * Mass.tipp - _max / 2 + 30, widget.options.length * Mass.tipp + 16 - _max))),
                            child: IntrinsicWidth(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                for (final (i, o) in widget.options.indexed)
                                  Druck(
                                    onTap: () => _close(i), label: o, selected: i == widget.current, scale: .98,
                                    child: Container(
                                      height: Mass.tipp, padding: const EdgeInsets.symmetric(horizontal: 16), alignment: Alignment.centerLeft,
                                      decoration: BoxDecoration(color: i == widget.current ? Farben.ok : null, borderRadius: BorderRadius.circular(18)),
                                      child: Text(o, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(15, line: 20, color: i == widget.current ? Farben.okInk : f.ink)),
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

/// Zeile mit Minus und Plus.
class Stufen extends StatelessWidget {
  const Stufen(this.text, this.value, this.onStep, {super.key});
  final String text, value;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    Widget k(String i, String l, int d) => Native.glas ? _Halten(onStep: () => onStep(d), label: '$text $l', icon: i, child: const SizedBox.square(dimension: 36)) : _Halten(
          onStep: () => onStep(d), label: '$text $l',
          child: SizedBox.square(dimension: Mass.tipp, child: Center(child: Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: f.a(.12)), child: Ic(i, size: 14, color: f.ink)))),
        );
    // Die Kapsel ist 44 hoch, die Tippflächen reichen 2 darüber hinaus
    return Zeile(text, right: Stack(children: [
      Positioned.fill(child: Padding(padding: const EdgeInsets.all(2), child: DecoratedBox(decoration: BoxDecoration(color: f.a(.10), borderRadius: BorderRadius.circular(22))))),
      Row(mainAxisSize: MainAxisSize.min, children: [
        k('minus', 'weniger', -1),
        ConstrainedBox(constraints: const BoxConstraints(minWidth: 54), child: Text(value, textAlign: TextAlign.center, style: disp(14, w: FontWeight.w500, line: 18, color: f.ink, ziffern: true))),
        k('plus', 'mehr', 1),
      ]),
    ]));
  }
}

/// Knopf, der beim Halten weiterzählt.
class _Halten extends StatefulWidget {
  const _Halten({required this.onStep, required this.label, required this.child, this.icon});
  final String? icon;
  final VoidCallback onStep;
  final String label;
  final Widget child;
  @override
  State<_Halten> createState() => _HaltenState();
}

class _HaltenState extends State<_Halten> {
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

  void _los() => _t = Timer.periodic(const Duration(milliseconds: 90), (_) => widget.onStep());

  @override
  Widget build(BuildContext context) => Listener(
        onPointerUp: (_) => _stop(), onPointerCancel: (_) => _stop(),
        child: widget.icon != null
            ? SizedBox.square(dimension: Mass.tipp, child: Center(child: GlasTaste(widget.label, icon: widget.icon, ic: 14, dunkel: Farben.of(context).dark, onTap: widget.onStep, onLong: _los, child: widget.child)))
            : Druck(onTap: widget.onStep, label: widget.label, onLong: _los, child: widget.child),
      );
}

/// Zeile, die als Ganzes ausgewählt wird (Geräte, Staffeln, Sortierung).
class Wahl extends StatelessWidget {
  const Wahl(this.text, {super.key, required this.sel, this.onTap, this.icon, this.value, this.weiter = false});
  final String text;
  final String? icon, value;

  /// Führt in eine weitere Ansicht.
  final bool sel, weiter;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context), fg = sel ? Farben.okInk : f.ink, d = sel ? Farben.okInk.withValues(alpha: .7) : f.dim;
    return Druck(
      onTap: onTap, scale: .985, selected: sel,
      child: AnimatedOpacity(
        opacity: onTap == null ? .45 : 1, duration: Zeit.kurz,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: _markiert(math.min(_Innen.of(context) - 6, 25), Container(
          constraints: const BoxConstraints(minHeight: 50), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          child: Row(spacing: 12, children: [
            if (icon != null) Ic(icon!, size: 22, color: d),
            Expanded(child: Text(text, style: txt(16, line: 21, color: fg))),
            if (value != null) Text(value!, style: txt(15, line: 20, color: d, ziffern: true)),
            if (weiter) Ic('chevR', size: 14, color: d),
          ]),
        ))),
      ),
    );
  }

  Widget _markiert(double r, Widget w) => Native.glas && !sel ? w : Griff(r: r, farbe: Farben.ok, flach: BoxDecoration(color: sel ? Farben.ok : Farben.ok.withValues(alpha: 0), borderRadius: BorderRadius.circular(r)), child: w);
}

/// Runder Haken für Mehrfachauswahl.
class Haken extends StatelessWidget {
  const Haken(this.on, {super.key});
  final bool on;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: Zeit.von(context, Zeit.kurz), width: 28, height: 28, alignment: Alignment.center,
        decoration: ShapeDecoration(color: on ? Farben.ok : Farben.ok.withValues(alpha: 0), shape: CircleBorder(side: BorderSide(width: 2, color: on ? Farben.ok : Farben.of(context).a(.28)))),
        child: on ? const Ic('check', size: 16, color: Farben.okInk) : null,
      );
}

/// Kasten um [Wahl]-Zeilen, 6 Abstand zur Markierung.
class WahlKasten extends StatelessWidget {
  const WahlKasten(this.children, {super.key, this.unten = 14});
  final List<Widget> children;
  final double unten;
  @override
  Widget build(BuildContext context) => Kasten([Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Column(children: children))], pad: EdgeInsets.only(bottom: unten));
}

/// Zwei Hälften mit gleitender Markierung.
class Umschalter extends StatelessWidget {
  const Umschalter(this.names, this.current, this.onPick, {super.key});
  final List<String> names;
  final int current;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    if (Native.glas) return SizedBox(height: Mass.tipp, child: Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: GlasWahl(names, cur: current, onTap: onPick, dunkel: f.dark)));
    return SizedBox(
      height: Mass.tipp,
      child: Stack(children: [
        Container(
          margin: const EdgeInsets.symmetric(vertical: 2), padding: const EdgeInsets.all(4), decoration: BoxDecoration(color: f.a(.08), borderRadius: BorderRadius.circular(22)),
          child: AnimatedAlign(
            duration: Zeit.von(context, Zeit.feder), curve: Zeit.federn, alignment: Alignment(names.length < 2 ? 0 : current * 2 / (names.length - 1) - 1, 0),
            child: FractionallySizedBox(widthFactor: 1 / names.length, child: DecoratedBox(decoration: BoxDecoration(color: f.a(.18), borderRadius: BorderRadius.circular(18)), child: const SizedBox.expand())),
          ),
        ),
        Row(children: [
          for (final (i, n) in names.indexed)
            Expanded(child: Druck(onTap: () => onPick(i), label: n, selected: i == current, child: Center(child: Text(n, style: disp(15, w: FontWeight.w500, line: 20, color: f.ink))))),
        ]),
      ]),
    );
  }
}

/// Taste einer Zeichentastatur: ein Zeichen oder ein Symbol.
class Zeichentaste extends StatelessWidget {
  const Zeichentaste(this.text, {super.key, required this.label, this.icon, this.h = 58, required this.onTap});
  final String? text, icon;
  final String label;
  final double h;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    final kern = Container(height: h, alignment: Alignment.center, child: text == null ? Ic(icon!, size: 18, color: f.ink) : Text(text!, style: disp(22, line: 28, color: f.ink)));
    if (Native.glas) return GlasTaste(label, icon: text == null ? icon : null, ic: 18, text: text, groesse: 22, dunkel: f.dark, onTap: onTap, child: kern);
    return Druck(onTap: onTap, label: label, child: DecoratedBox(decoration: BoxDecoration(color: f.a(.09), borderRadius: BorderRadius.circular(h / 2)), child: kern));
  }
}

/// Große runde Taste in der Mitte des Tastenkreuzes.
class Okknopf extends StatelessWidget {
  const Okknopf({super.key, required this.onTap, required this.onLong});
  final VoidCallback onTap, onLong;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    if (Native.glas) return GlasTaste('OK', text: 'OK', groesse: 20, dunkel: f.dark, onTap: onTap, onLong: onLong, child: const SizedBox.square(dimension: 100));
    return Druck(onTap: onTap, onLong: onLong, label: 'OK', child: Container(width: 100, height: 100, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: f.a(.16)), child: Text('OK', style: disp(20, line: 25, color: f.ink))));
  }
}

/// Taste in Größe einer App-Kachel.
class Kacheltaste extends StatelessWidget {
  const Kacheltaste(this.text, {super.key, required this.icon, required this.size, required this.onTap});
  final String text, icon;
  final Size size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context), kern = SizedBox.fromSize(size: size, child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 8, children: [Ic(icon, size: 20, color: f.ink), Text(text, style: disp(14, line: 17, color: f.ink))]));
    if (Native.glas) return GlasTaste(text, icon: icon, text: text, groesse: 14, links: 12, rechts: 12, abstand: 8, r: Mass.bild, dunkel: f.dark, onTap: onTap, child: kern);
    return Druck(onTap: onTap, label: text, child: DecoratedBox(decoration: _flaeche(f, r: Mass.bild), child: kern));
  }
}

/// Sieht aus wie ein Suchfeld und öffnet die Suche.
class Suchknopf extends StatelessWidget {
  const Suchknopf(this.text, {super.key, required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    final kern = Container(height: 48, padding: const EdgeInsets.symmetric(horizontal: 18), child: Row(spacing: 12, children: [Ic('search', size: 20, color: f.ink), Text(text, style: txt(16, line: 21, color: f.dim))]));
    if (Native.glas) return GlasTaste('Suchen', icon: 'search', text: text, w: FontWeight.w500, links: 18, rechts: 18, abstand: 12, anfang: true, dunkel: f.dark, onTap: onTap, child: kern);
    return Druck(onTap: onTap, scale: .985, label: 'Suchen', child: DecoratedBox(decoration: BoxDecoration(color: f.a(.08), borderRadius: BorderRadius.circular(24), border: Border.all(color: f.a(.2))), child: kern));
  }
}

class Feld extends StatelessWidget {
  const Feld({super.key, this.label, required this.controller, this.hint, this.onChanged, this.onDone, this.passwort = false, this.auto = false, this.adresse = false, this.lead, this.trail, this.h = 52, this.focus, this.action, this.fill, this.unten = 20});
  final String? label, hint;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged, onDone;
  final bool passwort, auto, adresse;
  final Widget? lead, trail;

  /// [unten]: so viel bleibt unter dem Feld sichtbar, wenn die Tastatur aufgeht.
  final double h, unten;
  final FocusNode? focus;
  final TextInputAction? action;
  final Iterable<String>? fill;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    final feld = Semantics(
      label: label ?? hint,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: h),
        child: Griff(r: h / 2, flach: BoxDecoration(color: f.a(.08), borderRadius: BorderRadius.circular(h / 2), border: Border.all(color: f.a(.2))), child: CupertinoTextField(
          scrollPadding: EdgeInsets.fromLTRB(20, 20, 20, unten),
          controller: controller, focusNode: focus, autofocus: auto, obscureText: passwort, onChanged: onChanged, onSubmitted: onDone, placeholder: hint, prefix: lead, suffix: trail,
          autocorrect: false, enableSuggestions: !adresse && !passwort, textCapitalization: TextCapitalization.none, keyboardType: adresse ? TextInputType.url : TextInputType.text, textInputAction: action, autofillHints: fill,
          padding: EdgeInsets.fromLTRB(lead == null ? 20 : 10, (h - 23) / 2, trail == null ? 20 : 8, (h - 23) / 2), cursorColor: f.ink, keyboardAppearance: f.dark ? Brightness.dark : Brightness.light,
          style: txt(16, line: 21, color: f.ink), placeholderStyle: txt(16, line: 21, color: f.a(.5)),
          decoration: null,
        )),
      ),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (label != null) Padding(padding: const EdgeInsets.fromLTRB(20, 0, 0, 8), child: ExcludeSemantics(child: Text(label!, style: txt(14, line: 20, color: f.dim)))),
      // Mit Knopf im Feld bleiben beide für Screenreader getrennt
      trail == null ? MergeSemantics(child: feld) : feld,
    ]);
  }
}

// ---------- Anzeigen ----------

class Verbunden extends StatelessWidget {
  const Verbunden(this.ok, {super.key});
  final bool ok;
  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context), c = ok ? f.okText : f.erText;
    return Container(
      height: 28, padding: const EdgeInsets.symmetric(horizontal: 11), decoration: BoxDecoration(color: ok ? Farben.okFlaeche : Farben.erFlaeche, borderRadius: BorderRadius.circular(14)),
      child: Row(mainAxisSize: MainAxisSize.min, spacing: 7, children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: c)),
        Text(ok ? 'Verbunden' : 'Getrennt', style: txt(13, w: FontWeight.w500, line: 17, color: c)),
      ]),
    );
  }
}

class Leer extends StatelessWidget {
  const Leer(this.icon, this.title, {super.key, this.children = const []});
  final String icon, title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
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

class Dreher extends StatefulWidget {
  const Dreher({super.key, this.size = 28, this.color});
  final double size;
  final Color? color;
  @override
  State<Dreher> createState() => _DreherState();
}

class _DreherState extends State<Dreher> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat();
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(turns: _a, child: CustomPaint(size: Size.square(widget.size), painter: _Bogen(widget.color ?? Farben.of(context).ink)));
}

class _Bogen extends CustomPainter {
  _Bogen(this.c);
  final Color c;
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width * .11;
    canvas.drawArc((Offset.zero & s).deflate(w / 2), -math.pi / 2, math.pi * 1.5, false, Paint()..color = c..strokeWidth = w..strokeCap = StrokeCap.round..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_Bogen o) => o.c != c;
}

Color namensfarbe(String name) {
  var h = 0;
  for (final c in name.trim().toLowerCase().runes) {
    h = (h * 31 + c) & 0xFFFFFFFF;
  }
  return Farben.avatare[h % 8];
}

/// Kreis mit Anfangsbuchstaben in fester Farbe, darüber das Foto, wenn es eins gibt.
class Avatar extends StatelessWidget {
  const Avatar(this.name, this.size, {super.key, this.image, this.zwei = false});
  final String name;
  final double size;
  final String? image;
  final bool zwei;

  @override
  Widget build(BuildContext context) {
    final w = name.trim().split(RegExp(r'\s+')), t = name.trim().isEmpty ? '?' : zwei && w.length > 1 ? '${w.first.characters.first}${w.last.characters.first}' : w.first.characters.first;
    return ClipOval(
      child: Container(
        width: size, height: size, color: namensfarbe(name), alignment: Alignment.center,
        child: Stack(alignment: Alignment.center, fit: StackFit.expand, children: [
          Center(child: Text(t.toUpperCase(), style: disp(size * .4, line: size * .4, color: Farben.weiss))),
          if (image != null) CachedNetworkImage(imageUrl: image!, fit: BoxFit.cover, errorWidget: (_, _, _) => const SizedBox(), fadeInDuration: Zeit.kurz),
        ]),
      ),
    );
  }
}

/// Bild aus dem Netz oder aus einem Download, weich eingeblendet.
class Bild extends StatelessWidget {
  const Bild(this.url, {super.key, this.fit = BoxFit.cover, this.ersatz, this.align = Alignment.center});
  final String? url, ersatz;
  final BoxFit fit;
  final Alignment align;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context), leer = ColoredBox(color: f.ph, child: const SizedBox.expand());
    if (url == null) return leer;
    if (url!.startsWith('/')) return Image.file(datei(url!), fit: fit, alignment: align, width: double.infinity, height: double.infinity, errorBuilder: (_, _, _) => leer);
    return CachedNetworkImage(
      imageUrl: url!, fit: fit, alignment: align, width: double.infinity, height: double.infinity, fadeInDuration: Zeit.kurz, fadeOutDuration: Duration.zero,
      placeholder: (_, _) => leer, errorWidget: (_, _, _) => ersatz == null ? leer : Bild(ersatz, fit: fit, align: align),
    );
  }
}

/// 16:9 mit Radius 16.
class Bildkachel extends StatelessWidget {
  const Bildkachel(this.url, {super.key, this.r = Mass.bild, this.children = const [], this.ersatz});
  final String? url, ersatz;
  final double r;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 16 / 9,
        child: ClipRRect(borderRadius: BorderRadius.circular(r), child: Stack(fit: StackFit.expand, children: [Bild(url, ersatz: ersatz), ...children])),
      );
}

/// Dünner Fortschritt, z. B. unter "Weiterschauen".
class Balken extends StatelessWidget {
  const Balken(this.value, {super.key, this.color, this.back, this.h = 4});
  final double value, h;
  final Color? color, back;
  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(h / 2),
      child: Container(
        height: h, color: back ?? f.a(.22), alignment: Alignment.centerLeft,
        child: FractionallySizedBox(widthFactor: value.clamp(0, 1), child: DecoratedBox(decoration: BoxDecoration(color: color ?? f.ink, borderRadius: BorderRadius.circular(h / 2)), child: const SizedBox.expand())),
      ),
    );
  }
}

class Marke extends StatelessWidget {
  const Marke(this.text, {super.key, this.stern = false});
  final String text;
  final bool stern;
  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    return Container(
      height: 24, padding: const EdgeInsets.symmetric(horizontal: 9), decoration: BoxDecoration(color: f.a(.12), borderRadius: BorderRadius.circular(12)),
      child: Center(widthFactor: 1, child: Text(stern ? '★ $text' : text, style: txt(12.5, w: FontWeight.w500, line: 16, color: stern ? f.warm : f.ink))),
    );
  }
}

/// Platzhalter in der Größe dessen, was noch lädt. In [Schimmer] setzen.
class Block extends StatelessWidget {
  const Block({super.key, this.w, required this.h, this.r = 7});
  final double? w;
  final double h, r;
  @override
  Widget build(BuildContext context) => Container(width: w, height: h, decoration: BoxDecoration(color: Farben.of(context).a(.12), borderRadius: BorderRadius.circular(r)));
}

/// Lässt einen hellen Streifen über Platzhalter laufen.
class Schimmer extends StatefulWidget {
  const Schimmer({super.key, required this.child});
  final Widget child;
  @override
  State<Schimmer> createState() => _SchimmerState();
}

class _SchimmerState extends State<Schimmer> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Zeit.ruhig(context) ? _a.stop() : _a.repeat();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Farben.of(context).ink;
    return Semantics(
      label: 'Wird geladen', excludeSemantics: true,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _a, child: widget.child,
          builder: (_, w) => ShaderMask(
            blendMode: BlendMode.srcATop,
            // Bei 0 und 1 liegt der Streifen neben der Fläche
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

/// Schieber für Position und Lautstärke. [dick] = ohne Knauf.
class Schieber extends StatefulWidget {
  const Schieber(this.value, {super.key, required this.onChange, this.onEnd, this.label = 'Position', this.dick = false, this.marks = const [], this.buffer = 0, this.track});
  final double value, buffer;
  final ValueChanged<double> onChange;
  final ValueChanged<double>? onEnd;
  final String label;
  final bool dick;
  final List<double> marks;
  final Color? track;

  @override
  State<Schieber> createState() => _SchieberState();
}

class _SchieberState extends State<Schieber> {
  double? _v;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context), v = (_v ?? widget.value).clamp(0.0, 1.0), h = widget.dick ? 10.0 : 6.0;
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
              // Wie bei iOS 26: ruhend ein weißer Knauf, beim Ziehen eine Linse aus Glas
              if (Native.glas && (!widget.dick || _v != null))
                Positioned(
                  left: (w * v - 18).clamp(-6, math.max(-6, w - 30)),
                  child: AnimatedScale(
                    scale: _v == null ? 1 : 1.35, duration: Zeit.von(context, Zeit.kurz), curve: Zeit.federn,
                    child: SizedBox(width: 36, height: 22, child: _v == null ? const DecoratedBox(decoration: BoxDecoration(color: Farben.weiss, borderRadius: BorderRadius.all(Radius.circular(11)), boxShadow: [BoxShadow(color: Color(0x4D000000), blurRadius: 4, offset: Offset(0, 1))])) : Glasbild(r: 11, dunkel: f.dark, klar: true)),
                  ),
                )
              else if (!widget.dick)
                Positioned(
                  left: w * v - 8,
                  child: AnimatedScale(scale: _v == null ? 1 : 1.4, duration: Zeit.von(context, Zeit.kurz), curve: Zeit.federn, child: Container(width: 16, height: 16, decoration: BoxDecoration(shape: BoxShape.circle, color: f.ink))),
                ),
            ]),
          ),
        ),
      );
    });
  }
}

/// Zahl, deren Ziffern beim Ändern rollen.
class Rollzahl extends StatelessWidget {
  const Rollzahl(this.text, this.style, {super.key});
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
                    key: ValueKey(text.length - i), tween: Tween(end: d.toDouble()), duration: Zeit.von(context, const Duration(milliseconds: 500)), curve: Zeit.weich,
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

/// Höhe, die weich auf- und zugeht.
class Aufklapp extends StatelessWidget {
  const Aufklapp({super.key, required this.open, required this.child});
  final bool open;
  final Widget child;
  @override
  Widget build(BuildContext context) => ClipRect(
        child: AnimatedAlign(
          duration: Zeit.von(context, const Duration(milliseconds: 420)), curve: Zeit.weich, alignment: Alignment.topCenter, heightFactor: open ? 1 : 0,
          child: ExcludeSemantics(excluding: !open, child: IgnorePointer(ignoring: !open, child: child)),
        ),
      );
}

/// Lässt Listeneinträge gestaffelt von unten erscheinen.
class Auftritt extends StatelessWidget {
  const Auftritt(this.index, {super.key, required this.child});
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (Zeit.ruhig(context)) return child;
    final wait = math.min(index, 8) * 40;
    return TweenAnimationBuilder(
      tween: Tween(begin: 0.0, end: 1.0), duration: Duration(milliseconds: 240 + wait), curve: Interval(wait / (240 + wait), 1, curve: Zeit.weich),
      builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 8 * (1 - v)), child: c)), child: child,
    );
  }
}

// ---------- Seiten ----------

/// Begrenzt Formulare und Bedienung auf breiten Geräten.
class Schmal extends StatelessWidget {
  const Schmal({super.key, required this.child, this.links = false});
  final Widget child;
  final bool links;
  @override
  Widget build(BuildContext context) => Align(alignment: links ? Alignment.topLeft : Alignment.topCenter, heightFactor: 1, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: Mass.schmal), child: child));
}

/// Grund jeder Seite: Hintergrundfarbe mit warmem Schein links.
class Grund extends StatelessWidget {
  const Grund({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: f.bg),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(-1, -.56), radius: .9, colors: [f.schein, f.schein.withValues(alpha: 0)], stops: const [0, .8], transform: const _Oval())),
        child: DefaultTextStyle(style: txt(15, line: 20, color: f.ink), child: IconTheme(data: IconThemeData(color: f.ink), child: child)),
      ),
    );
  }
}

class _Oval extends GradientTransform {
  const _Oval();
  @override
  Matrix4? transform(Rect b, {TextDirection? textDirection}) {
    final y = b.top + b.height * .22;
    return Matrix4.identity()..translateByDouble(0, y, 0, 1)..scaleByDouble(1, b.height * .46 / (b.width * .9), 1, 1)..translateByDouble(0, -y, 0, 1);
  }
}

/// Kopf der vier Hauptseiten.
class Kopf extends StatelessWidget {
  const Kopf(this.title, {super.key, this.actions = const []});
  final String title;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 14, 12),
        child: GlasGruppe(child: SizedBox(height: 48, child: Row(spacing: Native.glas ? 8 : 4, children: [
          Expanded(child: Semantics(header: true, child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(32, w: FontWeight.w700, line: 38, spacing: -.028, color: Farben.of(context).ink)))),
          for (final a in actions) a,
        ]))),
      );
}

/// Kopf einer Unterseite mit Zurück.
class Unterkopf extends StatelessWidget {
  const Unterkopf(this.title, {super.key, this.right, this.onBack});
  final String title;
  final Widget? right;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 18),
        child: GlasGruppe(child: Row(spacing: 10, children: [
          Rund('back', 'Zurück', ic: 20, onTap: onBack ?? () => Navigator.of(context).maybePop()),
          Expanded(child: Semantics(header: true, child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(22, w: FontWeight.w700, line: 28, spacing: -.02, color: Farben.of(context).ink)))),
          ?right,
        ])),
      );
}

class Titelzeile extends StatelessWidget {
  const Titelzeile(this.title, {super.key, this.onTap});
  final String title;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    final t = Padding(
      padding: const EdgeInsets.fromLTRB(Mass.rand, 0, Mass.rand, 10),
      child: Row(spacing: 6, children: [
        Flexible(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(20, w: FontWeight.w700, line: 26, spacing: -.015, color: f.ink))),
        if (onTap != null) Ic('chevR', size: 14, color: f.a(.5)),
      ]),
    );
    return onTap == null ? Semantics(header: true, child: t) : Druck(onTap: onTap, scale: .98, child: t);
  }
}

/// Waagerechte Reihe mit Überschrift. Die letzte Kachel ist angeschnitten.
class Reihe extends StatelessWidget {
  const Reihe(this.title, {super.key, required this.children, required this.h, this.onTap, this.gap = Mass.luecke, this.unten = 26});
  final String title;
  final List<Widget> children;
  final double h, gap, unten;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: unten),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title.isNotEmpty) Titelzeile(title, onTap: onTap),
          SizedBox(
            height: h,
            child: ListView.separated(
              scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: Mass.rand), itemCount: children.length,
              separatorBuilder: (_, _) => SizedBox(width: gap), itemBuilder: (_, i) => children[i],
            ),
          ),
        ]),
      );
}

/// Blatt von unten. iPhone: schwebend mit 8 Abstand, die Ecken laufen gleichmäßig neben denen des Bildschirms, Android: bündig mit Radius 28.
/// Kopf eines Blatts mit mehreren Ansichten. [fest] bleibt beim Rollen stehen, [stelle] rollt bei einem Wechsel nach oben.
class Blattkopf {
  const Blattkopf(this.title, {this.zurueck, this.fest, this.stelle});
  final String title;
  final VoidCallback? zurueck;
  final WidgetBuilder? fest;
  final Object? stelle;
}

Future<T?> zeigeBlatt<T>(BuildContext context, String title, WidgetBuilder body, {WidgetBuilder? footer, ValueListenable<Blattkopf>? kopf}) =>
    Navigator.of(context, rootNavigator: true).push(_Blattweg<T>(kopf ?? ValueNotifier(Blattkopf(title)), body, footer, Farben.of(context)));

class _Blattweg<T> extends PopupRoute<T> {
  _Blattweg(this.kopf, this.body, this.footer, this.farben);
  final ValueListenable<Blattkopf> kopf;
  final WidgetBuilder body;
  final WidgetBuilder? footer;
  final Farben farben;

  @override
  Color? get barrierColor => Farben.abdunkeln;
  @override
  bool get barrierDismissible => true;
  @override
  String? get barrierLabel => 'Schließen';
  @override
  Duration get transitionDuration => Zeit.feder;
  @override
  Duration get reverseTransitionDuration => Zeit.raus;

  @override
  Widget buildPage(BuildContext context, Animation<double> a, Animation<double> b) => _Blatt(this);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> a, Animation<double> b, Widget child) {
    if (Zeit.ruhig(context)) return FadeTransition(opacity: a, child: child);
    return AnimatedBuilder(
      animation: a, child: child,
      builder: (_, c) => FractionalTranslation(translation: Offset(0, 1 - (a.status == AnimationStatus.reverse ? Zeit.weich.flipped.transform(a.value) : Zeit.federn.transform(a.value))), child: c),
    );
  }
}

class _Blatt extends StatefulWidget {
  const _Blatt(this.r);
  final _Blattweg r;
  @override
  State<_Blatt> createState() => _BlattState();
}

class _BlattState extends State<_Blatt> {
  double _drag = 0;

  static const _abstand = 8.0, _innen = 16.0;

  Widget _grund(Farben f, double r, Widget w) => Native.glas ? Stack(fit: StackFit.passthrough, children: [Positioned.fill(child: Glasbild(r: r, dunkel: f.dark)), w]) : w;

  @override
  Widget build(BuildContext context) {
    final f = widget.r.farben, mq = MediaQuery.of(context), ios = istIos;
    final r = Mass.ecke(mq.size) - _abstand;
    final ecke = ios ? BorderRadius.circular(r) : const BorderRadius.vertical(top: Radius.circular(28));
    final unten = ios ? 0.0 : mq.viewPadding.bottom, breit = mq.size.width > 560;
    void ziehen(DragUpdateDetails d) => setState(() => _drag = math.max(-24, _drag + d.delta.dy * (_drag < 0 ? .3 : 1)));
    void los(DragEndDetails d) {
      if (_drag > 110 || d.velocity.pixelsPerSecond.dy > 700) {
        Navigator.of(context).pop();
      } else {
        setState(() => _drag = 0);
      }
    }

    return Design(
      farben: f,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: AnimatedPadding(
          duration: Zeit.kurz, curve: Zeit.weich, padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
          child: Transform.translate(
            offset: Offset(0, _drag),
            child: Container(
              width: breit ? 520 : null, margin: ios ? const EdgeInsets.all(_abstand) : null,
              constraints: BoxConstraints(maxHeight: (mq.size.height - mq.viewInsets.bottom) * .8),
              // Nach unten verlängert, damit beim Einfedern keine Lücke aufblitzt
              decoration: Native.glas ? null : BoxDecoration(color: f.blatt, borderRadius: ecke, border: ios ? Border.all(color: f.a(.10)) : null, boxShadow: ios ? null : [BoxShadow(color: f.blatt, offset: const Offset(0, 40))]),
              child: _grund(f, r, ClipRRect(
                borderRadius: ecke,
                child: DefaultTextStyle(
                  style: txt(15, line: 20, color: f.ink),
                  child: ValueListenableBuilder(valueListenable: widget.r.kopf, builder: (context, kopf, _) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque, onVerticalDragUpdate: ziehen, onVerticalDragEnd: los,
                      child: Column(children: [
                        Container(width: 36, height: 5, margin: EdgeInsets.only(top: ios ? 8 : 14), decoration: BoxDecoration(color: f.a(.28), borderRadius: BorderRadius.circular(3))),
                        Padding(
                          padding: EdgeInsets.fromLTRB(kopf.zurueck == null ? 24 : 12, 4, 12, 4),
                          child: Row(children: [
                            if (kopf.zurueck != null) Padding(padding: const EdgeInsets.only(right: 8), child: Rund('back', 'Zurück', size: 40, onTap: kopf.zurueck)),
                            Expanded(child: Semantics(header: true, child: Text(kopf.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: disp(22, w: FontWeight.w700, line: 28, spacing: -.02, color: f.ink)))),
                            Rund('close', 'Schließen', size: 40, ic: 16, onTap: () => Navigator.of(context).pop()),
                          ]),
                        ),
                      ]),
                    ),
                    if (kopf.fest != null) Builder(builder: kopf.fest!),
                    Flexible(child: SingleChildScrollView(key: ValueKey((kopf.title, kopf.stelle)), padding: EdgeInsets.fromLTRB(_innen, 4, _innen, widget.r.footer == null ? (ios ? _innen : 20) + unten : 6), child: _Innen(r: ios ? math.max(Mass.kasten, r - _innen) : Mass.kasten, child: Builder(builder: widget.r.body)))),
                    if (widget.r.footer != null) Padding(padding: EdgeInsets.fromLTRB(_innen, 8, _innen, (ios ? _innen : 20) + unten), child: Builder(builder: widget.r.footer!)),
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

/// Kurze Meldung über der Leiste.
class Meldung {
  static final wurzel = GlobalKey<NavigatorState>();
  static OverlayEntry? _e;
  static Timer? _t;

  static void zeige(String text) {
    final o = wurzel.currentState?.overlay;
    if (o == null) return;
    _t?.cancel();
    _e?.remove();
    final weg = ValueNotifier(false);
    late final OverlayEntry e;
    e = _e = OverlayEntry(builder: (c) {
      final quer = MediaQuery.sizeOf(c).height < 500;
      return Positioned(
        left: 24, right: 24, bottom: (quer ? 90 : 182) + MediaQuery.viewInsetsOf(c).bottom,
        child: IgnorePointer(
          child: Center(
            child: ValueListenableBuilder(
              valueListenable: weg,
              builder: (_, w, child) => TweenAnimationBuilder(
                tween: Tween(begin: 0.0, end: w ? 0.0 : 1.0), duration: w ? Zeit.raus : Zeit.kurz, curve: Zeit.weich,
                builder: (_, v, _) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child)),
              ),
              child: Semantics(
                liveRegion: true,
                child: Griff(
                  r: 22, dunkel: true, flach: BoxDecoration(color: Farben.meldung, borderRadius: BorderRadius.circular(22)),
                  child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12), child: Text(text, textAlign: TextAlign.center, style: txt(14, line: 19, color: Farben.weiss))),
                ),
              ),
            ),
          ),
        ),
      );
    });
    o.insert(e);
    _t = Timer(const Duration(milliseconds: 2600), () {
      weg.value = true;
      _t = Timer(const Duration(milliseconds: 200), () {
        if (_e == e) {
          e.remove();
          _e = null;
        }
      });
    });
  }
}
