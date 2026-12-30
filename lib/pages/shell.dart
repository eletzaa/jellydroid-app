import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/app.dart';
import '../core/cast.dart';
import '../core/tv.dart';
import '../player/native.dart';
import '../player/play.dart';
import '../ui/bausteine.dart';
import '../ui/liquid.dart';
import 'abspielen.dart';
import 'entdecken.dart';
import 'fernseher.dart';
import 'laeuft.dart';
import 'mediathek.dart';
import 'start.dart';
import 'wege.dart';

/// Rollende Seite mit Platz für Statusleiste und die Leiste unten.
class Seite extends StatelessWidget {
  const Seite({super.key, required this.children, this.onRefresh, this.oben = true, this.leiste = true, this.schmal = false, this.controller});
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final bool oben, leiste, schmal;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context), top = mq.viewPadding.top;
    return Grund(
      child: Stack(children: [
        // Mit offener Tastatur endet die Seite darüber, sonst verdeckt sie das Eingabefeld
        Padding(padding: EdgeInsets.only(bottom: mq.viewInsets.bottom), child: CustomScrollView(
          controller: controller, primary: controller == null ? null : false,
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            if (oben) SliverPadding(padding: EdgeInsets.only(top: top)),
            if (onRefresh != null) CupertinoSliverRefreshControl(onRefresh: onRefresh, builder: (c, _, h, _, _) => Center(child: Opacity(opacity: (h / 60).clamp(0, 1), child: const Dreher(size: 24)))),
            SliverPadding(padding: EdgeInsets.symmetric(horizontal: schmal ? math.max(0, (mq.size.width - Mass.schmal) / 2) : 0), sliver: SliverList.list(children: children)),
            SliverPadding(padding: EdgeInsets.only(bottom: Leiste.hoehe(context) + 88)),
          ],
        )),
        // Inhalt läuft unter der Uhr weich aus
        if (oben)
          Positioned(top: 0, left: 0, right: 0, height: top, child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Farben.of(context).bg.withValues(alpha: .9), Farben.of(context).bg.withValues(alpha: 0)]))))),
      ]),
    );
  }
}

class Shell extends StatelessWidget {
  const Shell({super.key});

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (did, _) {
          if (did) return;
          if (innen.currentState!.canPop()) {
            innen.currentState!.maybePop();
          } else if (reiter.value != 0) {
            reiter.value = 0;
          } else {
            SystemNavigator.pop();
          }
        },
        child: Grund(
          child: Stack(children: [
            Navigator(key: innen, observers: [HeroController()], onGenerateRoute: (_) => PageRouteBuilder(pageBuilder: (_, _, _) => const _Reiter())),
            const Positioned(left: 0, right: 0, bottom: 0, child: Leiste()),
          ]),
        ),
      );
}

class _Reiter extends StatefulWidget {
  const _Reiter();
  @override
  State<_Reiter> createState() => _ReiterState();
}

class _ReiterState extends State<_Reiter> {
  final _offen = <int>{0};
  static const _seiten = [StartSeite(), EntdeckenSeite(), MediathekSeite(), FernseherSeite()];
  final _rollen = List.generate(4, (_) => ScrollController());

  @override
  void initState() {
    super.initState();
    Leiste.nachOben = () {
      final c = _rollen[reiter.value];
      if (c.hasClients) c.animateTo(0, duration: const Duration(milliseconds: 400), curve: Zeit.weich);
    };
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: reiter,
        builder: (context, i, _) {
          _offen.add(i);
          return Stack(children: [
            for (var n = 0; n < 4; n++)
              if (_offen.contains(n))
                Offstage(
                  key: ValueKey(n), offstage: n != i,
                  child: TickerMode(
                    enabled: n == i,
                    child: PrimaryScrollController(controller: _rollen[n], automaticallyInheritForPlatforms: TargetPlatform.values.toSet(), child: _seiten[n]),
                  ),
                ),
          ]);
        },
      );
}

/// Leiste unten: auf dem iPhone eine schwebende Kapsel, auf Android über die ganze Breite.
class Leiste extends StatelessWidget {
  const Leiste({super.key});

  static VoidCallback? nachOben;
  static const _t = [('Start', 'house'), ('Entdecken', 'compass'), ('Mediathek', 'lib'), ('Fernseher', 'remote')];

  static double _rand(BuildContext c) => istIos ? (MediaQuery.viewPaddingOf(c).bottom - 8).clamp(12, 26).toDouble() : MediaQuery.viewPaddingOf(c).bottom;

  /// Die Tableiste von iOS 26 reicht bis zum unteren Bildschirmrand.
  static double _tabs(BuildContext c) => 49 + MediaQuery.viewPaddingOf(c).bottom.clamp(21, 60);
  static double hoehe(BuildContext c) => Native.glas ? _tabs(c) + 12 : istIos ? 66 + _rand(c) + 12 : 76 + _rand(c) + 12;

  static void _tipp(int i) {
    HapticFeedback.selectionClick();
    if (reiter.value == i && !innen.currentState!.canPop()) return nachOben?.call();
    zuReiter(i);
  }

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context), rand = _rand(context);
    if (MediaQuery.viewInsetsOf(context).bottom > 80) return const SizedBox();
    final tabs = ValueListenableBuilder(
      valueListenable: reiter,
      builder: (context, cur, _) => Row(children: [
        for (final (i, (l, ic)) in _t.indexed)
          Expanded(
            child: Druck(
              label: l, selected: i == cur,
              onTap: () => _tipp(i),
              child: istIos
                  ? AnimatedContainer(
                      duration: Zeit.von(context, Zeit.kurz), decoration: BoxDecoration(color: f.a(i == cur ? .14 : 0), borderRadius: BorderRadius.circular(28)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 2, children: [Ic(ic, size: 23, color: f.a(i == cur ? 1 : .66)), _name(f, l, i == cur, 11, 13)]),
                    )
                  : Column(spacing: 2, children: [
                      AnimatedContainer(duration: Zeit.von(context, Zeit.kurz), width: 60, height: 32, alignment: Alignment.center, decoration: BoxDecoration(color: f.a(i == cur ? .16 : 0), borderRadius: BorderRadius.circular(16)), child: Ic(ic, size: 23, color: f.a(i == cur ? 1 : .66))),
                      _name(f, l, i == cur, 12, 16),
                    ]),
            ),
          ),
      ]),
    );
    return Stack(children: [
      Positioned.fill(child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [f.bg.withValues(alpha: 0), f.bg.withValues(alpha: Native.glas ? .3 : 1)], stops: const [0, .82]))))),
      Padding(
        padding: const EdgeInsets.only(top: 40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Mini(),
          const SizedBox(height: 8),
          if (Native.glas)
            SizedBox(height: _tabs(context), child: ValueListenableBuilder(valueListenable: reiter, builder: (_, cur, _) => GlasTabs(_t, cur: cur, onTap: _tipp, dunkel: f.dark, farbe: f.ink)))
          else if (istIos)
            Container(
              margin: EdgeInsets.fromLTRB(16, 0, 16, rand), height: 66, constraints: const BoxConstraints(maxWidth: 480),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(33), boxShadow: [BoxShadow(color: f.schatten.withValues(alpha: .35), blurRadius: 30, spreadRadius: -14, offset: const Offset(0, 14))]),
              child: Leistenglas(r: 33, child: Padding(padding: const EdgeInsets.all(5), child: tabs)),
            )
          else
            ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
                child: Container(
                  height: 76 + rand, padding: EdgeInsets.fromLTRB(4, 10, 4, rand), decoration: BoxDecoration(color: f.glas.withValues(alpha: .94), border: Border(top: BorderSide(color: f.a(.08)))),
                  child: Schmal(child: tabs),
                ),
              ),
            ),
        ]),
      ),
    ]);
  }

  Widget _name(Farben f, String l, bool on, double s, double h) => Text(l, maxLines: 1, textScaler: TextScaler.noScaling, style: disp(s, w: on ? FontWeight.w600 : FontWeight.w500, line: h, color: f.a(on ? 1 : .66)));
}

/// Zeigt, was am Fernseher, über AirPlay oder auf einem Chromecast läuft.
class Mini extends StatelessWidget {
  const Mini({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([tv, play, cast]),
        builder: (context, _) {
          final s = Fern.jetzt();
          return AnimatedSwitcher(
            duration: Zeit.von(context, Zeit.feder), reverseDuration: Zeit.raus, switchInCurve: Zeit.weich,
            transitionBuilder: (c, a) => SizeTransition(sizeFactor: a, alignment: Alignment.topCenter, child: FadeTransition(opacity: a, child: c)),
            child: s == null ? const SizedBox(width: double.infinity) : _bau(context, s),
          );
        },
      );

  Widget _bau(BuildContext context, Fern s) {
    final f = Farben.of(context);
    return Container(
      key: ValueKey(s.tv), height: 60, margin: const EdgeInsets.symmetric(horizontal: 16), constraints: const BoxConstraints(maxWidth: 480),
      child: Leistenglas(
        r: 30, deckung: .86,
        child: Stack(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(7, 5, 5, 5),
            child: Row( children: [
              Expanded(
                child: Druck(
                  label: 'Wiedergabe auf ${s.geraet}', onTap: oeffneLaeuft,
                  child: Row(spacing: 12, children: [
                    ClipOval(child: SizedBox.square(dimension: 44, child: Bild(s.image))),
                    Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(15, line: 19, color: f.ink)),
                      Zeitgeber(builder: (_) => Text([s.geraet, if (s.dur > Duration.zero) 'noch ${((s.dur - s.pos).inSeconds / 60).ceil()} Min'].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(13, line: 18, color: Native.glas ? f.ink : f.dim, ziffern: true))),
                    ])),
                  ]),
                ),
              ),
              if (s.tv) Rund('remote', 'Fernbedienung', leer: true, ic: 20, onTap: () => zuReiter(3)),
              Rund(s.playing ? 'pause' : 'play', s.playing ? 'Pause' : 'Abspielen', leer: true, ic: 20, onTap: s.toggle),
            ]),
          ),
          Positioned(left: 30, right: 30, bottom: 0, child: Zeitgeber(builder: (_) => Balken(s.dur == Duration.zero ? 0 : s.pos.inMilliseconds / s.dur.inMilliseconds, h: 2, color: f.a(.7), back: const Color(0x00000000)))),
        ]),
      ),
    );
  }
}

/// Zeichnet seinen Inhalt zweimal je Sekunde neu, für laufende Zeiten.
class Zeitgeber extends StatefulWidget {
  const Zeitgeber({super.key, required this.builder});
  final WidgetBuilder builder;
  @override
  State<Zeitgeber> createState() => _ZeitgeberState();
}

class _ZeitgeberState extends State<Zeitgeber> with SingleTickerProviderStateMixin {
  int _n = 0;
  late final _t = createTicker((d) {
    final n = d.inMilliseconds ~/ 500;
    if (n != _n) setState(() => _n = n);
  })..start();

  @override
  void initState() {
    super.initState();
    _t;
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// Meldet Fehler der Fernbedienung als kurze Meldung.
Future<void> sende(Future<dynamic> f) async {
  try {
    await f;
  } catch (e) {
    Meldung.zeige(App.fehler(e));
  }
}
