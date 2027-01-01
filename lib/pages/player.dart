import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/app.dart';
import '../core/models.dart';
import '../player/native.dart';
import '../player/play.dart';
import '../ui/components.dart';
import '../ui/tiles.dart';
import 'now_playing.dart';
import 'routes.dart';
import 'start_playback.dart';

class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key});
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  bool _ui = true, _closing = false, _locked = false;

  /// Open panel on the right: set, eps or dev.
  String? _panel;
  String? _stayOn;
  Duration? _dragging;
  Timer? _hideTimer, _hudTimer, _jumpTimer;
  int _jump = 0;
  DateTime _lastTap = DateTime(0);
  bool _brightness = false, _hud = false;
  double _level = 0;

  static const _sideInset = 56.0;

  @override
  void initState() {
    super.initState();
    updateOrientation(landscape: true);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    play.addListener(_onChange);
    _showUi();
  }

  @override
  void dispose() {
    play.removeListener(_onChange);
    _hideTimer?.cancel();
    _hudTimer?.cancel();
    _jumpTimer?.cancel();
    updateOrientation();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _onChange() {
    if (_closing || !mounted) return;
    if (play.airplay && fullScreen == 'player') {
      _closing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => outerNavigator.currentState!.pushReplacement(FullScreenRoute('nowPlaying', const NowPlayingPage())));
    } else if (!play.active) {
      _close(stop: false);
    } else if (play.ended && play.neighbour(1) == null) {
      _close();
    }
  }

  void _close({bool stop = true}) {
    if (_closing) return;
    _closing = true;
    if (stop) play.stop();
    // Rotate before fading out, otherwise the page behind is still in landscape
    updateOrientation();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _showUi([bool visible = true]) {
    _hideTimer?.cancel();
    if (visible) {
      _hideTimer = Timer(const Duration(seconds: 5), () {
        if (mounted && play.playing && _panel == null && _dragging == null) setState(() => _ui = false);
      });
    }
    setState(() => _ui = visible);
  }

  void _openPanel(String? f) {
    setState(() => _panel = f);
    if (f == null) _showUi();
  }

  void _onTap(TapUpDetails d, double w) {
    if (_panel != null) return _openPanel(null);
    final x = d.localPosition.dx / w, now = DateTime.now(), doubleTap = now.difference(_lastTap) < const Duration(milliseconds: 300);
    _lastTap = now;
    if (!_locked && doubleTap && (x < .38 || x > .62)) {
      final s = x < .5 ? -10 : 10;
      play.jump(s);
      HapticFeedback.lightImpact();
      setState(() {
        _jump = _jump.sign == s.sign ? _jump + s : s;
        _ui = false;
      });
      _jumpTimer?.cancel();
      _jumpTimer = Timer(const Duration(milliseconds: 700), () => mounted ? setState(() => _jump = 0) : null);
      return;
    }
    _showUi(!_ui);
  }

  Future<void> _beginAdjust(double x) async {
    _brightness = x < .5;
    final v = _brightness ? await Native.brightness() : await Native.volume();
    if (mounted) setState(() => _level = v);
  }

  void _adjust(double d) {
    _hudTimer?.cancel();
    setState(() {
      _hud = true;
      _level = (_level - d).clamp(0, 1);
    });
    _brightness ? Native.setBrightness(_level) : Native.setVolume(_level);
  }

  Future<void> _pip() async {
    if (!await Native.pip()) {
      Notice.show('Bild in Bild ist auf diesem Gerät aus');
      return;
    }
    if (isIos && mounted) {
      _closing = true;
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (did, _) {
          if (did) {
            _closing = true;
          } else if (_panel != null) {
            _openPanel(null);
          } else if (!_locked) {
            _close();
          }
        },
        child: DarkPage(
          child: DefaultTextStyle(
            style: txt(15, line: 20, color: Palette.white),
            child: ColoredBox(
              color: Palette.black,
              child: ListenableBuilder(listenable: Listenable.merge([play, app]), builder: (context, _) => LayoutBuilder(builder: _layout)),
            ),
          ),
        ),
      );

  Widget _layout(BuildContext context, BoxConstraints b) {
    final m = play.item, mq = MediaQuery.of(context), w = b.maxWidth, h = b.maxHeight, zoom = Play.zooms[play.zoom] / 100;
    // While the device rotates the area is briefly upright
    final left = _sideInset.clamp(mq.viewPadding.left, 80).toDouble(), right = _sideInset.clamp(mq.viewPadding.right, 80).toDouble(), pos = _dragging ?? play.pos;
    final visible = _ui && !_locked && _panel == null && !play.pip, next = play.neighbour(1), credits = next != null && (play.inOutro || play.ended) && _stayOn != m?.id && !_locked && _panel == null && !play.pip;
    final line = _dragging == null ? play.line : null;
    return Stack(clipBehavior: Clip.hardEdge, children: [
      Positioned.fill(child: Transform.scale(scale: zoom, child: const VideoSurface())),
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _onTap(d, w),
          onVerticalDragStart: _locked || _panel != null ? null : (d) => _beginAdjust(d.localPosition.dx / w),
          onVerticalDragUpdate: _locked || _panel != null ? null : (d) => _adjust(d.delta.dy / (h * .8)),
          onVerticalDragEnd: (_) => _hudTimer = Timer(const Duration(milliseconds: 700), () => mounted ? setState(() => _hud = false) : null),
          child: Semantics(label: visible ? 'Bedienung ausblenden' : 'Bedienung einblenden', button: true),
        ),
      ),
      if (line != null && !play.pip)
        Positioned(
          left: left, right: _panel != null ? 390 : right, bottom: visible ? 96 : 26,
          child: IgnorePointer(child: _SubtitleText(line, const [16.0, 20.0, 26.0][app.prefs.i('subsize')])),
        ),
      if (_jump != 0)
        Positioned(
          top: 0, bottom: 0, width: w * .38, left: _jump < 0 ? 0 : null, right: _jump > 0 ? 0 : null,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(_jump < 0 ? -1 : 1, 0), radius: 1.1, colors: [Palette.white.withValues(alpha: .22), Palette.white.withValues(alpha: 0)])),
              child: Center(child: Text('${_jump > 0 ? '+' : '−'}${_jump.abs()} s', style: disp(24, w: FontWeight.w700, line: 30, color: Palette.white))),
            ),
          ),
        ),
      // Controls
      Positioned.fill(
        child: IgnorePointer(
          ignoring: !visible,
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0, duration: Motion.of(context, visible ? Motion.short : Motion.exit), curve: Motion.ease,
            child: Listener(
              onPointerDown: (_) => _showUi(),
              child: Stack(children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, .3, .62, 1], colors: [Palette.black.withValues(alpha: .6), Palette.black.withValues(alpha: .18), Palette.black.withValues(alpha: .18), Palette.black.withValues(alpha: .72)])),
                    ),
                  ),
                ),
                Positioned(
                  left: left - 2, right: right - 2, top: 18,
                  child: GlassGroup(child: Row(spacing: 12, children: [
                    RoundButton('back', 'Zurück', glass: true, ic: 20, onTap: _close),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m?.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(18, line: 23, color: Palette.white)),
                      if (play.subtitle.isNotEmpty) Text(play.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(13, line: 18, color: Palette.white.withValues(alpha: .85))),
                    ])),
                    Row(spacing: 6, children: [
                      if (!app.offline) RoundButton('cast', 'Abspielen auf', glass: true, onTap: () => _openPanel('dev')),
                      RoundButton('pip', 'Bild in Bild', glass: true, onTap: _pip),
                      RoundButton('lock', 'Sperren', glass: true, onTap: () {
                        setState(() => _locked = true);
                        _showUi();
                      }),
                      if (play.episodes.length > 1 && (m?.isEpisode ?? false)) RoundButton('list', 'Folgen', glass: true, onTap: () => _openPanel('eps')),
                      RoundButton('gear', 'Einstellungen', glass: true, onTap: () => _openPanel('set')),
                    ]),
                  ])),
                ),
                if (play.error == null)
                  Center(
                    child: GlassGroup(child: Row(mainAxisSize: MainAxisSize.min, spacing: 22, children: [
                      if (m?.isEpisode ?? false) RoundButton('prev', 'Vorige Folge', glass: true, onTap: play.neighbour(-1) == null ? null : () => play.go(-1)),
                      RoundButton('rw', '10 Sekunden zurück', size: 56, ic: 28, glass: true, onTap: () => play.jump(-10)),
                      SizedBox.square(
                        dimension: 76,
                        child: play.loading && _dragging == null
                            ? const FrostedGlass(r: 38, child: Center(child: Spinner(size: 34)))
                            : RoundButton(play.playing ? 'pause' : 'play', play.playing ? 'Pause' : 'Abspielen', size: 76, ic: 36, glass: true, onTap: () => play.toggle()),
                      ),
                      RoundButton('ff', '10 Sekunden vor', size: 56, ic: 28, glass: true, onTap: () => play.jump(10)),
                      if (m?.isEpisode ?? false) RoundButton('next', 'Nächste Folge', glass: true, onTap: next == null ? null : () => play.go(1)),
                    ])),
                  ),
                Positioned(left: left, right: right, bottom: 22, child: _bar(pos, w - left - right)),
              ]),
            ),
          ),
        ),
      ),
      if (play.loading && !visible && play.error == null && !play.pip) const IgnorePointer(child: Center(child: Spinner(size: 40))),
      if (play.error != null && _panel == null)
        Center(child: Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 16, children: [
            Text(play.error!, style: disp(18, line: 24, color: Palette.white)),
            PillButton('Erneut versuchen', icon: 'reset', glass: true, onTap: () => play.start(m!, from: play.pos)),
          ]),
        )),
      if (_locked)
        Positioned(
          left: 0, right: 0, bottom: 40,
          child: IgnorePointer(ignoring: !_ui, child: AnimatedOpacity(opacity: _ui ? 1 : 0, duration: Motion.short, child: Center(child: PillButton('Entsperren', icon: 'lock', glass: true, onTap: () {
            _locked = false;
            _showUi();
          })))),
        ),
      if (play.inIntro && !play.introDone && !_locked && _panel == null && !play.pip) Positioned(right: right, bottom: 92, child: Entrance(0, child: PillButton('Intro überspringen', icon: 'next', glass: true, onTap: play.skipIntro))),
      if (credits) Positioned(right: right, bottom: 26, child: _nextId(next)),
      Positioned(
        top: 0, bottom: 0, left: _brightness ? left : null, right: _brightness ? null : right,
        child: IgnorePointer(child: AnimatedOpacity(opacity: _hud ? 1 : 0, duration: Motion.press, child: Center(child: _hudView()))),
      ),
      Positioned(
        top: 12, bottom: 12, right: 12 + (mq.viewPadding.right > 20 ? mq.viewPadding.right - 20 : 0), width: 370,
        child: AnimatedSwitcher(
          duration: Motion.of(context, Motion.spring), reverseDuration: Motion.exit, switchInCurve: Motion.ease,
          transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(.12, 0), end: Offset.zero).animate(a), child: c)),
          child: _panel == null ? const SizedBox() : _panelView(_panel!),
        ),
      ),
    ]);
  }

  Widget _bar(Duration pos, double w) {
    final d = play.dur, v = d == Duration.zero ? 0.0 : (pos.inMilliseconds / d.inMilliseconds).clamp(0.0, 1.0), rest = d - pos, endsAt = DateTime.now().add(rest * (1 / Play.speeds[play.tempo]));
    final t = txt(13, line: 18, color: Palette.white.withValues(alpha: .9), tabular: true);
    final marks = [for (final s in [play.intro?.end, play.outro?.start]) if (s != null && d > Duration.zero) s.inMilliseconds / d.inMilliseconds];
    return Stack(clipBehavior: Clip.none, children: [
      Column(children: [
        TrackSlider(v, marks: marks, buffer: d == Duration.zero ? 0 : play.buf.inMilliseconds / d.inMilliseconds, onChange: (x) {
          _hideTimer?.cancel();
          setState(() => _dragging = d * x);
        }, onEnd: (x) {
          play.seek(d * x);
          setState(() => _dragging = null);
          _showUi();
        }),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(clock(pos), style: t),
          if (d > Duration.zero) Text('Endet um ${endsAt.hour.toString().padLeft(2, '0')}:${endsAt.minute.toString().padLeft(2, '0')} · −${clock(rest)}', style: t),
        ]),
      ]),
      if (_dragging != null) Positioned(left: (w * v - 84).clamp(0, w - 168), bottom: 62, child: IgnorePointer(child: _PreviewImage(pos))),
    ]);
  }

  Widget _hudView() => ControlSurface(
        r: 24, flat: BoxDecoration(color: const Color(0xB3141821), borderRadius: BorderRadius.circular(24)),
        child: Container(width: 48, height: 170, padding: const EdgeInsets.symmetric(vertical: 14), child: Column(spacing: 10, children: [
          Expanded(
            child: Container(
              width: 6, alignment: Alignment.bottomCenter, decoration: BoxDecoration(color: Palette.white.withValues(alpha: .25), borderRadius: BorderRadius.circular(3)),
              child: FractionallySizedBox(heightFactor: _level, child: Container(decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(3)))),
            ),
          ),
          Ic(_brightness ? 'sun' : 'speaker', size: 20, color: Palette.white),
        ])),
      );

  Widget _nextId(Media n) => Entrance(
        0, key: ValueKey(n.id),
        child: ControlSurface(
          r: 32, flat: BoxDecoration(color: const Color(0xEB161A24), borderRadius: BorderRadius.circular(32), border: Border.all(color: Palette.imageBorder)),
          child: Container(width: 330, padding: const EdgeInsets.fromLTRB(12, 12, 12, 8), child: Column(spacing: 8, children: [
            Row(spacing: 12, children: [
              SizedBox(width: 112, child: PictureTile(n.image, r: 20)),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Nächste Folge', style: txt(13, line: 18, color: Palette.night.dim)),
                Text('${n.episode ?? ''}. ${n.name}', maxLines: 2, overflow: TextOverflow.ellipsis, style: disp(16, line: 21, color: Palette.white)),
              ])),
            ]),
            GlassGroup(child: Row(spacing: 8, children: [
              Expanded(child: PillButton(play.ended ? 'Schließen' : 'Abspann', h: 40, wide: true, onTap: () => play.ended ? _close() : setState(() => _stayOn = play.item?.id))),
              Expanded(child: PillButton('Abspielen', icon: 'play', primary: true, h: 40, wide: true, onTap: () => play.go(1))),
            ])),
          ])),
        ),
      );

  Widget _panelView(String k) {
    final m = play.item, r = isIos ? 42.0 : 32.0;
    return ControlSurface(
      key: ValueKey(k), r: r, clip: Clip.antiAlias, flat: BoxDecoration(color: Palette.panel, borderRadius: BorderRadius.circular(r), border: Border.all(color: Palette.imageBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 10, 6),
          child: Row(children: [
            Expanded(child: Text(switch (k) { 'dev' => 'Abspielen auf', 'eps' => m?.season == null || m!.season == 0 ? 'Extras' : 'Staffel ${m.season}', _ => 'Einstellungen' }, style: disp(20, line: 26, color: Palette.white))),
            RoundButton('close', 'Schließen', size: 40, ic: 16, onTap: () => _openPanel(null)),
          ]),
        ),
        Expanded(
          child: switch (k) {
            'eps' => _EpisodeList(onPick: (e) {
                _openPanel(null);
                play.start(e, from: e.played ? Duration.zero : null);
              }),
            'dev' => SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), child: DeviceList(onPick: (z) {
                _openPanel(null);
                if (z != 'phone') switchDevice(z);
              })),
            _ => SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), child: _settingsPanel()),
          },
        ),
      ]),
    );
  }

  Widget _settingsPanel() => RowBox([
        if (play.local == null) Dropdown('Qualität', play.qualities, play.quality, play.setQuality),
        if (play.audios.isNotEmpty) Dropdown('Tonspur', [for (final a in play.audios) a.label], play.audios.indexWhere((a) => a.index == play.audio), (i) => play.setAudio(play.audios[i].index)),
        Dropdown('Untertitel', ['Aus', for (final s in play.subs) s.label], play.subs.indexWhere((s) => s.index == play.sub) + 1, (i) => play.setSub(i == 0 ? -1 : play.subs[i - 1].index)),
        StepperRow('Untertitelgröße', const ['Klein', 'Mittel', 'Groß'][app.prefs.i('subsize')], (d) => app.prefs.set('subsize', (app.prefs.i('subsize') + d).clamp(0, 2))),
        StepperRow('Tempo', '${Play.speeds[play.tempo]}×'.replaceAll('.0×', '×').replaceAll('.', ','), play.setTempo),
        StepperRow('Ton-Verzögerung', '${play.delay} ms', play.setDelay),
        StepperRow('Zoom', Play.zooms[play.zoom] == 100 ? 'Original' : '${Play.zooms[play.zoom]} %', play.setZoom),
        Dropdown('Sleeptimer', Play.sleeps, play.sleep, play.setSleep),
      ], pad: EdgeInsets.zero);
}

class _SubtitleText extends StatelessWidget {
  const _SubtitleText(this.text, this.size);
  final String text;
  final double size;
  @override
  Widget build(BuildContext context) {
    final s = txt(size, w: FontWeight.w500, line: size * 1.3);
    return Stack(alignment: Alignment.bottomCenter, children: [
      Text(text, textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: s.fontFamily, fontSize: s.fontSize, height: s.height, fontWeight: s.fontWeight, foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size * .16
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xD9000000))),
      Text(text, textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: s.copyWith(color: Palette.white)),
    ]);
  }
}

/// Picture at the dragged position if the server has preview images, otherwise only the time.
class _PreviewImage extends StatelessWidget {
  const _PreviewImage(this.pos);
  final Duration pos;
  @override
  Widget build(BuildContext context) {
    final v = PreviewTile.at(pos);
    final time = Text(clock(pos), style: disp(14, line: 18, color: Palette.white));
    if (v == null) return SizedBox(width: 168, child: Center(child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6), decoration: BoxDecoration(color: Palette.panel, borderRadius: BorderRadius.circular(15)), child: time)));
    final h = 168 * v.t.height / v.t.width;
    return Container(
      width: 168, height: h, clipBehavior: Clip.antiAlias, foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(width: 2, color: Palette.white)), decoration: BoxDecoration(color: Palette.night.ph, borderRadius: BorderRadius.circular(14)),
      child: Stack(children: [
        Positioned(left: -168.0 * v.x, top: -h * v.y, width: 168.0 * v.t.cols, height: h * v.t.rows, child: CachedNetworkImage(imageUrl: v.url, httpHeaders: app.jf.headers, fit: BoxFit.fill, fadeInDuration: Duration.zero, errorWidget: (_, _, _) => const SizedBox())),
        Positioned(left: 0, right: 0, bottom: 6, child: Center(child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1), decoration: BoxDecoration(color: Palette.imageGlass, borderRadius: BorderRadius.circular(10)), child: time))),
      ]),
    );
  }
}

class _EpisodeList extends StatefulWidget {
  const _EpisodeList({required this.onPick});
  final ValueChanged<Media> onPick;
  @override
  State<_EpisodeList> createState() => _EpisodeListState();
}

class _EpisodeListState extends State<_EpisodeList> {
  late final _l = play.episodes.where((e) => e.season == play.item?.season).toList();
  late final _c = ScrollController(initialScrollOffset: (_l.indexWhere((e) => e.id == play.item?.id) * 80.0 - 40).clamp(0, double.infinity));
  @override
  Widget build(BuildContext context) => ListView(
        controller: _c, padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        children: [
          for (final e in _l)
            ImageRow(
              image: e.image, title: '${e.episode ?? ''}. ${e.name}', sub: [if (e.runtime.inMinutes > 0) '${e.runtime.inMinutes} Min'].join(), current: e.id == play.item?.id, onTap: () => widget.onPick(e),
              overlays: [if (e.played) const Positioned(right: 6, top: 6, child: WatchedMark())],
            ),
        ],
      );
}
