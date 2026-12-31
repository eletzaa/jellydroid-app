import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/app.dart';
import '../core/models.dart';
import '../player/native.dart';
import '../player/play.dart';
import '../ui/bausteine.dart';
import '../ui/kacheln.dart';
import 'abspielen.dart';
import 'laeuft.dart';
import 'wege.dart';

class PlayerSeite extends StatefulWidget {
  const PlayerSeite({super.key});
  @override
  State<PlayerSeite> createState() => _PlayerSeiteState();
}

class _PlayerSeiteState extends State<PlayerSeite> {
  bool _ui = true, _zu = false, _schloss = false;

  /// Offenes Feld rechts: set, eps oder dev.
  String? _feld;
  String? _bleibt;
  Duration? _zieht;
  Timer? _weg, _hudWeg, _sprungWeg;
  int _sprung = 0;
  DateTime _tipp = DateTime(0);
  bool _hell = false, _hud = false;
  double _wert = 0;

  static const _seite = 56.0;

  @override
  void initState() {
    super.initState();
    ausrichten(quer: true);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    play.addListener(_wechsel);
    _zeige();
  }

  @override
  void dispose() {
    play.removeListener(_wechsel);
    _weg?.cancel();
    _hudWeg?.cancel();
    _sprungWeg?.cancel();
    ausrichten();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _wechsel() {
    if (_zu || !mounted) return;
    if (play.airplay && vollbild == 'player') {
      _zu = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => aussen.currentState!.pushReplacement(Vollbild('laeuft', const LaeuftSeite())));
    } else if (!play.active) {
      _schliesse(stopp: false);
    } else if (play.ended && play.neighbour(1) == null) {
      _schliesse();
    }
  }

  void _schliesse({bool stopp = true}) {
    if (_zu) return;
    _zu = true;
    if (stopp) play.stop();
    // Vor dem Ausblenden drehen, sonst liegt die Seite dahinter noch quer
    ausrichten();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _zeige([bool an = true]) {
    _weg?.cancel();
    if (an) {
      _weg = Timer(const Duration(seconds: 5), () {
        if (mounted && play.playing && _feld == null && _zieht == null) setState(() => _ui = false);
      });
    }
    setState(() => _ui = an);
  }

  void _oeffne(String? f) {
    setState(() => _feld = f);
    if (f == null) _zeige();
  }

  void _getippt(TapUpDetails d, double w) {
    if (_feld != null) return _oeffne(null);
    final x = d.localPosition.dx / w, jetzt = DateTime.now(), doppelt = jetzt.difference(_tipp) < const Duration(milliseconds: 300);
    _tipp = jetzt;
    if (!_schloss && doppelt && (x < .38 || x > .62)) {
      final s = x < .5 ? -10 : 10;
      play.jump(s);
      HapticFeedback.lightImpact();
      setState(() {
        _sprung = _sprung.sign == s.sign ? _sprung + s : s;
        _ui = false;
      });
      _sprungWeg?.cancel();
      _sprungWeg = Timer(const Duration(milliseconds: 700), () => mounted ? setState(() => _sprung = 0) : null);
      return;
    }
    _zeige(!_ui);
  }

  Future<void> _regle(double x) async {
    _hell = x < .5;
    final v = _hell ? await Native.brightness() : await Native.volume();
    if (mounted) setState(() => _wert = v);
  }

  void _regler(double d) {
    _hudWeg?.cancel();
    setState(() {
      _hud = true;
      _wert = (_wert - d).clamp(0, 1);
    });
    _hell ? Native.setBrightness(_wert) : Native.setVolume(_wert);
  }

  Future<void> _pip() async {
    if (!await Native.pip()) {
      Meldung.zeige('Bild in Bild ist auf diesem Gerät aus');
      return;
    }
    if (istIos && mounted) {
      _zu = true;
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (did, _) {
          if (did) {
            _zu = true;
          } else if (_feld != null) {
            _oeffne(null);
          } else if (!_schloss) {
            _schliesse();
          }
        },
        child: Nacht(
          child: DefaultTextStyle(
            style: txt(15, line: 20, color: Farben.weiss),
            child: ColoredBox(
              color: Farben.schwarz,
              child: ListenableBuilder(listenable: Listenable.merge([play, app]), builder: (context, _) => LayoutBuilder(builder: _bau)),
            ),
          ),
        ),
      );

  Widget _bau(BuildContext context, BoxConstraints b) {
    final m = play.item, mq = MediaQuery.of(context), w = b.maxWidth, h = b.maxHeight, zoom = Play.zooms[play.zoom] / 100;
    // Während sich das Gerät dreht, ist die Fläche kurz hochkant
    final links = _seite.clamp(mq.viewPadding.left, 80).toDouble(), rechts = _seite.clamp(mq.viewPadding.right, 80).toDouble(), pos = _zieht ?? play.pos;
    final an = _ui && !_schloss && _feld == null && !play.pip, next = play.neighbour(1), abspann = next != null && (play.inOutro || play.ended) && _bleibt != m?.id && !_schloss && _feld == null && !play.pip;
    final zeile = _zieht == null ? play.line : null;
    return Stack(clipBehavior: Clip.hardEdge, children: [
      Positioned.fill(child: Transform.scale(scale: zoom, child: const Videobild())),
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _getippt(d, w),
          onVerticalDragStart: _schloss || _feld != null ? null : (d) => _regle(d.localPosition.dx / w),
          onVerticalDragUpdate: _schloss || _feld != null ? null : (d) => _regler(d.delta.dy / (h * .8)),
          onVerticalDragEnd: (_) => _hudWeg = Timer(const Duration(milliseconds: 700), () => mounted ? setState(() => _hud = false) : null),
          child: Semantics(label: an ? 'Bedienung ausblenden' : 'Bedienung einblenden', button: true),
        ),
      ),
      if (zeile != null && !play.pip)
        Positioned(
          left: links, right: _feld != null ? 390 : rechts, bottom: an ? 96 : 26,
          child: IgnorePointer(child: _Untertitel(zeile, const [16.0, 20.0, 26.0][app.wahl.i('subsize')])),
        ),
      if (_sprung != 0)
        Positioned(
          top: 0, bottom: 0, width: w * .38, left: _sprung < 0 ? 0 : null, right: _sprung > 0 ? 0 : null,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(_sprung < 0 ? -1 : 1, 0), radius: 1.1, colors: [Farben.weiss.withValues(alpha: .22), Farben.weiss.withValues(alpha: 0)])),
              child: Center(child: Text('${_sprung > 0 ? '+' : '−'}${_sprung.abs()} s', style: disp(24, w: FontWeight.w700, line: 30, color: Farben.weiss))),
            ),
          ),
        ),
      // Bedienung
      Positioned.fill(
        child: IgnorePointer(
          ignoring: !an,
          child: AnimatedOpacity(
            opacity: an ? 1 : 0, duration: Zeit.von(context, an ? Zeit.kurz : Zeit.raus), curve: Zeit.weich,
            child: Listener(
              onPointerDown: (_) => _zeige(),
              child: Stack(children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, .3, .62, 1], colors: [Farben.schwarz.withValues(alpha: .6), Farben.schwarz.withValues(alpha: .18), Farben.schwarz.withValues(alpha: .18), Farben.schwarz.withValues(alpha: .72)])),
                    ),
                  ),
                ),
                Positioned(
                  left: links - 2, right: rechts - 2, top: 18,
                  child: GlasGruppe(child: Row(spacing: 12, children: [
                    Rund('back', 'Zurück', glas: true, ic: 20, onTap: _schliesse),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m?.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(18, line: 23, color: Farben.weiss)),
                      if (play.subtitle.isNotEmpty) Text(play.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(13, line: 18, color: Farben.weiss.withValues(alpha: .85))),
                    ])),
                    Row(spacing: 6, children: [
                      if (!app.offline) Rund('cast', 'Abspielen auf', glas: true, onTap: () => _oeffne('dev')),
                      Rund('pip', 'Bild in Bild', glas: true, onTap: _pip),
                      Rund('lock', 'Sperren', glas: true, onTap: () {
                        setState(() => _schloss = true);
                        _zeige();
                      }),
                      if (play.episodes.length > 1 && (m?.isEpisode ?? false)) Rund('list', 'Folgen', glas: true, onTap: () => _oeffne('eps')),
                      Rund('gear', 'Einstellungen', glas: true, onTap: () => _oeffne('set')),
                    ]),
                  ])),
                ),
                if (play.error == null)
                  Center(
                    child: GlasGruppe(child: Row(mainAxisSize: MainAxisSize.min, spacing: 22, children: [
                      if (m?.isEpisode ?? false) Rund('prev', 'Vorige Folge', glas: true, onTap: play.neighbour(-1) == null ? null : () => play.go(-1)),
                      Rund('rw', '10 Sekunden zurück', size: 56, ic: 28, glas: true, onTap: () => play.jump(-10)),
                      SizedBox.square(
                        dimension: 76,
                        child: play.loading && _zieht == null
                            ? const Glas(r: 38, child: Center(child: Dreher(size: 34)))
                            : Rund(play.playing ? 'pause' : 'play', play.playing ? 'Pause' : 'Abspielen', size: 76, ic: 36, glas: true, onTap: () => play.toggle()),
                      ),
                      Rund('ff', '10 Sekunden vor', size: 56, ic: 28, glas: true, onTap: () => play.jump(10)),
                      if (m?.isEpisode ?? false) Rund('next', 'Nächste Folge', glas: true, onTap: next == null ? null : () => play.go(1)),
                    ])),
                  ),
                Positioned(left: links, right: rechts, bottom: 22, child: _leiste(pos, w - links - rechts)),
              ]),
            ),
          ),
        ),
      ),
      if (play.loading && !an && play.error == null && !play.pip) const IgnorePointer(child: Center(child: Dreher(size: 40))),
      if (play.error != null && _feld == null)
        Center(child: Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 16, children: [
            Text(play.error!, style: disp(18, line: 24, color: Farben.weiss)),
            Knopf('Erneut versuchen', icon: 'reset', glas: true, onTap: () => play.start(m!, from: play.pos)),
          ]),
        )),
      if (_schloss)
        Positioned(
          left: 0, right: 0, bottom: 40,
          child: IgnorePointer(ignoring: !_ui, child: AnimatedOpacity(opacity: _ui ? 1 : 0, duration: Zeit.kurz, child: Center(child: Knopf('Entsperren', icon: 'lock', glas: true, onTap: () {
            _schloss = false;
            _zeige();
          })))),
        ),
      if (play.inIntro && !play.introDone && !_schloss && _feld == null && !play.pip) Positioned(right: rechts, bottom: 92, child: Auftritt(0, child: Knopf('Intro überspringen', icon: 'next', glas: true, onTap: play.skipIntro))),
      if (abspann) Positioned(right: rechts, bottom: 26, child: _naechste(next)),
      Positioned(
        top: 0, bottom: 0, left: _hell ? links : null, right: _hell ? null : rechts,
        child: IgnorePointer(child: AnimatedOpacity(opacity: _hud ? 1 : 0, duration: Zeit.druck, child: Center(child: _hudBild()))),
      ),
      Positioned(
        top: 12, bottom: 12, right: 12 + (mq.viewPadding.right > 20 ? mq.viewPadding.right - 20 : 0), width: 370,
        child: AnimatedSwitcher(
          duration: Zeit.von(context, Zeit.feder), reverseDuration: Zeit.raus, switchInCurve: Zeit.weich,
          transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(.12, 0), end: Offset.zero).animate(a), child: c)),
          child: _feld == null ? const SizedBox() : _feldBild(_feld!),
        ),
      ),
    ]);
  }

  Widget _leiste(Duration pos, double w) {
    final d = play.dur, v = d == Duration.zero ? 0.0 : (pos.inMilliseconds / d.inMilliseconds).clamp(0.0, 1.0), rest = d - pos, ende = DateTime.now().add(rest * (1 / Play.speeds[play.tempo]));
    final t = txt(13, line: 18, color: Farben.weiss.withValues(alpha: .9), ziffern: true);
    final marken = [for (final s in [play.intro?.end, play.outro?.start]) if (s != null && d > Duration.zero) s.inMilliseconds / d.inMilliseconds];
    return Stack(clipBehavior: Clip.none, children: [
      Column(children: [
        Schieber(v, marks: marken, buffer: d == Duration.zero ? 0 : play.buf.inMilliseconds / d.inMilliseconds, onChange: (x) {
          _weg?.cancel();
          setState(() => _zieht = d * x);
        }, onEnd: (x) {
          play.seek(d * x);
          setState(() => _zieht = null);
          _zeige();
        }),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(clock(pos), style: t),
          if (d > Duration.zero) Text('Endet um ${ende.hour.toString().padLeft(2, '0')}:${ende.minute.toString().padLeft(2, '0')} · −${clock(rest)}', style: t),
        ]),
      ]),
      if (_zieht != null) Positioned(left: (w * v - 84).clamp(0, w - 168), bottom: 62, child: IgnorePointer(child: _VorschauBild(pos))),
    ]);
  }

  Widget _hudBild() => Griff(
        r: 24, flach: BoxDecoration(color: const Color(0xB3141821), borderRadius: BorderRadius.circular(24)),
        child: Container(width: 48, height: 170, padding: const EdgeInsets.symmetric(vertical: 14), child: Column(spacing: 10, children: [
          Expanded(
            child: Container(
              width: 6, alignment: Alignment.bottomCenter, decoration: BoxDecoration(color: Farben.weiss.withValues(alpha: .25), borderRadius: BorderRadius.circular(3)),
              child: FractionallySizedBox(heightFactor: _wert, child: Container(decoration: BoxDecoration(color: Farben.weiss, borderRadius: BorderRadius.circular(3)))),
            ),
          ),
          Ic(_hell ? 'sun' : 'speaker', size: 20, color: Farben.weiss),
        ])),
      );

  Widget _naechste(Media n) => Auftritt(
        0, key: ValueKey(n.id),
        child: Griff(
          r: 32, flach: BoxDecoration(color: const Color(0xEB161A24), borderRadius: BorderRadius.circular(32), border: Border.all(color: Farben.bildrand)),
          child: Container(width: 330, padding: const EdgeInsets.fromLTRB(12, 12, 12, 8), child: Column(spacing: 8, children: [
            Row(spacing: 12, children: [
              SizedBox(width: 112, child: Bildkachel(n.image, r: 20)),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Nächste Folge', style: txt(13, line: 18, color: Farben.nacht.dim)),
                Text('${n.episode ?? ''}. ${n.name}', maxLines: 2, overflow: TextOverflow.ellipsis, style: disp(16, line: 21, color: Farben.weiss)),
              ])),
            ]),
            GlasGruppe(child: Row(spacing: 8, children: [
              Expanded(child: Knopf(play.ended ? 'Schließen' : 'Abspann', h: 40, wide: true, onTap: () => play.ended ? _schliesse() : setState(() => _bleibt = play.item?.id))),
              Expanded(child: Knopf('Abspielen', icon: 'play', primary: true, h: 40, wide: true, onTap: () => play.go(1))),
            ])),
          ])),
        ),
      );

  Widget _feldBild(String k) {
    final m = play.item, r = istIos ? 42.0 : 32.0;
    return Griff(
      key: ValueKey(k), r: r, clip: Clip.antiAlias, flach: BoxDecoration(color: Farben.feld, borderRadius: BorderRadius.circular(r), border: Border.all(color: Farben.bildrand)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 10, 6),
          child: Row(children: [
            Expanded(child: Text(switch (k) { 'dev' => 'Abspielen auf', 'eps' => m?.season == null || m!.season == 0 ? 'Extras' : 'Staffel ${m.season}', _ => 'Einstellungen' }, style: disp(20, line: 26, color: Farben.weiss))),
            Rund('close', 'Schließen', size: 40, ic: 16, onTap: () => _oeffne(null)),
          ]),
        ),
        Expanded(
          child: switch (k) {
            'eps' => _Folgen(onPick: (e) {
                _oeffne(null);
                play.start(e, from: e.played ? Duration.zero : null);
              }),
            'dev' => SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), child: GeraeteListe(onPick: (z) {
                _oeffne(null);
                if (z != 'phone') wechsle(z);
              })),
            _ => SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), child: _einstellungen()),
          },
        ),
      ]),
    );
  }

  Widget _einstellungen() => Kasten([
        if (play.local == null) Auswahl('Qualität', play.qualities, play.quality, play.setQuality),
        if (play.audios.isNotEmpty) Auswahl('Tonspur', [for (final a in play.audios) a.label], play.audios.indexWhere((a) => a.index == play.audio), (i) => play.setAudio(play.audios[i].index)),
        Auswahl('Untertitel', ['Aus', for (final s in play.subs) s.label], play.subs.indexWhere((s) => s.index == play.sub) + 1, (i) => play.setSub(i == 0 ? -1 : play.subs[i - 1].index)),
        Stufen('Untertitelgröße', const ['Klein', 'Mittel', 'Groß'][app.wahl.i('subsize')], (d) => app.wahl.set('subsize', (app.wahl.i('subsize') + d).clamp(0, 2))),
        Stufen('Tempo', '${Play.speeds[play.tempo]}×'.replaceAll('.0×', '×').replaceAll('.', ','), play.setTempo),
        Stufen('Ton-Verzögerung', '${play.delay} ms', play.setDelay),
        Stufen('Zoom', Play.zooms[play.zoom] == 100 ? 'Original' : '${Play.zooms[play.zoom]} %', play.setZoom),
        Auswahl('Sleeptimer', Play.sleeps, play.sleep, play.setSleep),
      ], pad: EdgeInsets.zero);
}

class _Untertitel extends StatelessWidget {
  const _Untertitel(this.text, this.size);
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
      Text(text, textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: s.copyWith(color: Farben.weiss)),
    ]);
  }
}

/// Bild an der gezogenen Stelle, sofern der Server Vorschaubilder hat, sonst nur die Zeit.
class _VorschauBild extends StatelessWidget {
  const _VorschauBild(this.pos);
  final Duration pos;
  @override
  Widget build(BuildContext context) {
    final v = Vorschau.at(pos);
    final zeit = Text(clock(pos), style: disp(14, line: 18, color: Farben.weiss));
    if (v == null) return SizedBox(width: 168, child: Center(child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6), decoration: BoxDecoration(color: Farben.feld, borderRadius: BorderRadius.circular(15)), child: zeit)));
    final h = 168 * v.t.height / v.t.width;
    return Container(
      width: 168, height: h, clipBehavior: Clip.antiAlias, foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(width: 2, color: Farben.weiss)), decoration: BoxDecoration(color: Farben.nacht.ph, borderRadius: BorderRadius.circular(14)),
      child: Stack(children: [
        Positioned(left: -168.0 * v.x, top: -h * v.y, width: 168.0 * v.t.cols, height: h * v.t.rows, child: CachedNetworkImage(imageUrl: v.url, httpHeaders: app.jf.headers, fit: BoxFit.fill, fadeInDuration: Duration.zero, errorWidget: (_, _, _) => const SizedBox())),
        Positioned(left: 0, right: 0, bottom: 6, child: Center(child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1), decoration: BoxDecoration(color: Farben.bildglas, borderRadius: BorderRadius.circular(10)), child: zeit))),
      ]),
    );
  }
}

class _Folgen extends StatefulWidget {
  const _Folgen({required this.onPick});
  final ValueChanged<Media> onPick;
  @override
  State<_Folgen> createState() => _FolgenState();
}

class _FolgenState extends State<_Folgen> {
  late final _l = play.episodes.where((e) => e.season == play.item?.season).toList();
  late final _c = ScrollController(initialScrollOffset: (_l.indexWhere((e) => e.id == play.item?.id) * 80.0 - 40).clamp(0, double.infinity));
  @override
  Widget build(BuildContext context) => ListView(
        controller: _c, padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        children: [
          for (final e in _l)
            Bildzeile(
              image: e.image, title: '${e.episode ?? ''}. ${e.name}', sub: [if (e.runtime.inMinutes > 0) '${e.runtime.inMinutes} Min'].join(), jetzt: e.id == play.item?.id, onTap: () => widget.onPick(e),
              auf: [if (e.played) const Positioned(right: 6, top: 6, child: Gesehen())],
            ),
        ],
      );
}
