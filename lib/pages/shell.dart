import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/app.dart';
import '../core/cast.dart';
import '../core/tv.dart';
import '../player/native.dart';
import '../player/play.dart';
import '../ui/components.dart';
import '../ui/liquid.dart';
import 'discover.dart';
import 'home.dart';
import 'library.dart';
import 'now_playing.dart';
import 'routes.dart';
import 'start_playback.dart';
import 'tv.dart';

/// Scrolling page with room for the status bar and the bar at the bottom.
class ScrollPage extends StatelessWidget {
  const ScrollPage({super.key, required this.children, this.onRefresh, this.topInset = true, this.bottomBar = true, this.narrow = false, this.controller});
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final bool topInset, bottomBar, narrow;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context), top = mq.viewPadding.top;
    return PageBackground(
      // With an open keyboard the page ends above it, otherwise it covers the text field
      child: EdgeBlur(child: Padding(padding: EdgeInsets.only(bottom: mq.viewInsets.bottom), child: CustomScrollView(
          controller: controller, primary: controller == null ? null : false,
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            if (topInset) SliverPadding(padding: EdgeInsets.only(top: top)),
            if (onRefresh != null) CupertinoSliverRefreshControl(onRefresh: onRefresh, builder: (c, _, h, _, _) => Center(child: Opacity(opacity: (h / 60).clamp(0, 1), child: const Spinner(size: 24)))),
            SliverPadding(padding: EdgeInsets.symmetric(horizontal: narrow ? math.max(0, (mq.size.width - Sizes.formWidth) / 2) : 0), sliver: SliverList.list(children: children)),
            SliverPadding(padding: EdgeInsets.only(bottom: BottomBar.heightOf(context) + 88)),
          ],
        ))),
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
          if (innerNavigator.currentState!.canPop()) {
            innerNavigator.currentState!.maybePop();
          } else if (currentTab.value != 0) {
            currentTab.value = 0;
          } else {
            SystemNavigator.pop();
          }
        },
        child: PageBackground(
          child: Stack(children: [
            Navigator(key: innerNavigator, observers: [HeroController()], onGenerateRoute: (_) => PageRouteBuilder(pageBuilder: (_, _, _) => const _Tabs())),
            const Positioned(left: 0, right: 0, bottom: 0, child: BottomBar()),
          ]),
        ),
      );
}

class _Tabs extends StatefulWidget {
  const _Tabs();
  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> {
  final _opened = <int>{0};
  static const _pages = [HomePage(), DiscoverPage(), LibraryPage(), TvPage()];
  final _scrolls = List.generate(4, (_) => ScrollController());

  @override
  void initState() {
    super.initState();
    BottomBar.scrollToTop = () {
      final c = _scrolls[currentTab.value];
      if (c.hasClients) c.animateTo(0, duration: const Duration(milliseconds: 400), curve: Motion.ease);
    };
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: currentTab,
        builder: (context, i, _) {
          _opened.add(i);
          return Stack(children: [
            for (var n = 0; n < 4; n++)
              if (_opened.contains(n))
                Offstage(
                  key: ValueKey(n), offstage: n != i,
                  child: TickerMode(
                    enabled: n == i,
                    child: PrimaryScrollController(controller: _scrolls[n], automaticallyInheritForPlatforms: TargetPlatform.values.toSet(), child: _pages[n]),
                  ),
                ),
          ]);
        },
      );
}

/// Bar at the bottom: a floating capsule on the iPhone, the full width on Android.
class BottomBar extends StatelessWidget {
  const BottomBar({super.key});

  static VoidCallback? scrollToTop;
  static const _t = [('Start', 'house'), ('Entdecken', 'compass'), ('Mediathek', 'lib'), ('Fernseher', 'remote')];

  static double _bottomInset(BuildContext c) => isIos ? (MediaQuery.viewPaddingOf(c).bottom - 8).clamp(12, 26).toDouble() : MediaQuery.viewPaddingOf(c).bottom;

  /// The tab bar of iOS 26 reaches down to the edge of the screen.
  static double _tabs(BuildContext c) => 49 + MediaQuery.viewPaddingOf(c).bottom.clamp(21, 60);
  static double heightOf(BuildContext c) => Native.glass ? _tabs(c) + 12 : isIos ? 66 + _bottomInset(c) + 12 : 76 + _bottomInset(c) + 12;

  static void _onTap(int i) {
    HapticFeedback.selectionClick();
    if (currentTab.value == i && !innerNavigator.currentState!.canPop()) return scrollToTop?.call();
    goToTab(i);
  }

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context), inset = _bottomInset(context);
    if (MediaQuery.viewInsetsOf(context).bottom > 80) return const SizedBox();
    final tabs = ValueListenableBuilder(
      valueListenable: currentTab,
      builder: (context, cur, _) => Row(children: [
        for (final (i, (l, ic)) in _t.indexed)
          Expanded(
            child: Pressable(
              label: l, selected: i == cur,
              onTap: () => _onTap(i),
              child: isIos
                  ? AnimatedContainer(
                      duration: Motion.of(context, Motion.short), decoration: BoxDecoration(color: f.a(i == cur ? .14 : 0), borderRadius: BorderRadius.circular(28)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 2, children: [Ic(ic, size: 23, color: f.a(i == cur ? 1 : .66)), _name(f, l, i == cur, 11, 13)]),
                    )
                  : Column(spacing: 2, children: [
                      AnimatedContainer(duration: Motion.of(context, Motion.short), width: 60, height: 32, alignment: Alignment.center, decoration: BoxDecoration(color: f.a(i == cur ? .16 : 0), borderRadius: BorderRadius.circular(16)), child: Ic(ic, size: 23, color: f.a(i == cur ? 1 : .66))),
                      _name(f, l, i == cur, 12, 16),
                    ]),
            ),
          ),
      ]),
    );
    return Stack(children: [
      Positioned.fill(child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [f.bg.withValues(alpha: 0), f.bg.withValues(alpha: Native.glass ? .3 : 1)], stops: const [0, .82]))))),
      Padding(
        padding: const EdgeInsets.only(top: 40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const MiniPlayer(),
          const SizedBox(height: 8),
          if (Native.glass)
            SizedBox(height: _tabs(context), child: ValueListenableBuilder(valueListenable: currentTab, builder: (_, cur, _) => GlassTabs(_t, standIn: tabs, cur: cur, onTap: _onTap, dark: f.dark, color: f.ink)))
          else if (isIos)
            Container(
              margin: EdgeInsets.fromLTRB(16, 0, 16, inset), height: 66, constraints: const BoxConstraints(maxWidth: 480),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(33), boxShadow: [BoxShadow(color: f.shadow.withValues(alpha: .35), blurRadius: 30, spreadRadius: -14, offset: const Offset(0, 14))]),
              child: BarGlass(r: 33, child: Padding(padding: const EdgeInsets.all(5), child: tabs)),
            )
          else
            ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
                child: Container(
                  height: 76 + inset, padding: EdgeInsets.fromLTRB(4, 10, 4, inset), decoration: BoxDecoration(color: f.glass.withValues(alpha: .94), border: Border(top: BorderSide(color: f.a(.08)))),
                  child: FormWidth(child: tabs),
                ),
              ),
            ),
        ]),
      ),
    ]);
  }

  Widget _name(Palette f, String l, bool on, double s, double h) => Text(l, maxLines: 1, textScaler: TextScaler.noScaling, style: disp(s, w: on ? FontWeight.w600 : FontWeight.w500, line: h, color: f.a(on ? 1 : .66)));
}

/// Shows what is playing on the TV, via AirPlay or on a Chromecast.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([tv, play, cast]),
        builder: (context, _) {
          final s = RemotePlayback.current();
          return AnimatedSwitcher(
            duration: Motion.of(context, Motion.spring), reverseDuration: Motion.exit, switchInCurve: Motion.ease,
            transitionBuilder: (c, a) => SizeTransition(sizeFactor: a, alignment: Alignment.topCenter, child: FadeTransition(opacity: a, child: c)),
            child: s == null ? const SizedBox(width: double.infinity) : _layout(context, s),
          );
        },
      );

  Widget _layout(BuildContext context, RemotePlayback s) {
    final f = Palette.of(context);
    return Container(
      key: ValueKey(s.tv), height: 60, margin: const EdgeInsets.symmetric(horizontal: 16), constraints: const BoxConstraints(maxWidth: 480),
      child: BarGlass(
        r: 30, opacity: .86,
        child: Stack(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(7, 5, 5, 5),
            child: Row( children: [
              Expanded(
                child: Pressable(
                  label: 'Wiedergabe auf ${s.deviceName}', onTap: openNowPlaying,
                  child: Row(spacing: 12, children: [
                    ClipOval(child: SizedBox.square(dimension: 44, child: RemoteImage(s.image))),
                    Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(15, line: 19, color: f.ink)),
                      SecondsTicker(builder: (_) => Text([s.deviceName, if (s.dur > Duration.zero) 'noch ${((s.dur - s.pos).inSeconds / 60).ceil()} Min'].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(13, line: 18, color: Native.glass ? f.ink : f.dim, tabular: true))),
                    ])),
                  ]),
                ),
              ),
              if (s.tv) RoundButton('remote', 'Fernbedienung', bare: true, ic: 20, onTap: () => goToTab(3)),
              RoundButton(s.playing ? 'pause' : 'play', s.playing ? 'Pause' : 'Abspielen', bare: true, ic: 20, onTap: s.toggle),
            ]),
          ),
          Positioned(left: 30, right: 30, bottom: 0, child: SecondsTicker(builder: (_) => ProgressLine(s.dur == Duration.zero ? 0 : s.pos.inMilliseconds / s.dur.inMilliseconds, h: 2, color: f.a(.7), back: const Color(0x00000000)))),
        ]),
      ),
    );
  }
}

/// Redraws its content twice a second, for running times.
class SecondsTicker extends StatefulWidget {
  const SecondsTicker({super.key, required this.builder});
  final WidgetBuilder builder;
  @override
  State<SecondsTicker> createState() => _SecondsTickerState();
}

class _SecondsTickerState extends State<SecondsTicker> with SingleTickerProviderStateMixin {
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

/// Shows errors of the remote control as a short notice.
Future<void> runRemote(Future<dynamic> f) async {
  try {
    await f;
  } catch (e) {
    Notice.show(App.errorText(e));
  }
}
