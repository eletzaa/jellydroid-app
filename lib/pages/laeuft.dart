import 'dart:ui' show ImageFilter;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/app.dart';
import '../core/cast.dart';
import '../core/models.dart' show clock;
import '../core/tv.dart';
import '../player/native.dart';
import '../player/play.dart';
import '../ui/bausteine.dart';
import 'abspielen.dart';
import 'player.dart';
import 'shell.dart';
import 'wege.dart';

/// Gemeinsame Sicht auf den Jellydroid-Fernseher, Chromecast und AirPlay.
class Fern {
  Fern._(this.tv);
  final bool tv;

  static Fern? jetzt() => play.active && play.far ? Fern._(false) : t.player != null ? Fern._(true) : null;
  static Tv get t => _tv;
  TvPlayer get _p => _tv.player ?? TvPlayer(const {});

  String get geraet => tv ? _tv.name : play.airplay ? play.airplayName : play.chromecast == null ? '' : Cast.nameOf(play.chromecast!);
  String get art => tv ? '' : play.airplay ? 'AirPlay' : 'Chromecast';
  String get title => tv ? _p.title : play.item?.title ?? '';
  String get line => tv ? _p.line : play.subtitle;
  String? get image => tv ? (_p.itemId.isEmpty || !app.jf.loggedIn ? null : app.jf.image(_p.episode && _p.seriesId != null ? _p.seriesId! : _p.itemId, 'Backdrop', width: 1280)) : play.item?.backdrop ?? play.item?.image;
  Duration get pos => tv ? _p.position : play.chromecast != null ? cast.position : play.pos;
  Duration get dur => tv ? _p.duration : play.dur;
  bool get playing => tv ? _p.playing : play.playing;
  bool get loading => tv ? _p.loading : play.loading;
  bool get prev => tv ? _p.prev : play.neighbour(-1) != null;
  bool get next => tv ? _p.next : play.neighbour(1) != null;
  bool get folge => tv ? _p.episode : play.item?.isEpisode ?? false;

  void toggle() => tv ? sende(_tv.cmd('toggle')) : sende(play.toggle());
  void seek(Duration p) => tv ? sende(_tv.cmd('seek', p.inMilliseconds)) : play.seek(p);
  void jump(int s) => tv ? sende(_tv.cmd('jump', s * 1000)) : play.jump(s);
  void go(int d) => tv ? sende(_tv.cmd(d > 0 ? 'next' : 'prev')) : sende(play.go(d));

  List<(int, String)> get audios => tv ? _p.audios : [for (final a in play.audios) (a.index, a.label)];
  List<(int, String)> get subs => tv ? _p.subs : [for (final s in play.subs) (s.index, s.label)];
  List<String> get qualities => tv ? _p.qualities : play.qualities;
  int get audio => tv ? _p.audio : play.audio;
  int get sub => tv ? _p.sub : play.sub;
  int get quality => tv ? _p.quality : play.quality;
  void setAudio(int i) => tv ? sende(_tv.cmd('audio', i)) : play.setAudio(i);
  void setSub(int i) => tv ? sende(_tv.cmd('sub', i)) : play.setSub(i);
  void setQuality(int i) => tv ? sende(_tv.cmd('quality', i)) : play.setQuality(i);

  /// null, wenn das Gerät keine Lautstärke meldet.
  double? get volume => tv ? (_tv.muted ? 0 : _tv.volume == null ? null : _tv.volume! / 100) : play.chromecast != null ? cast.volume : null;
  void setVolume(double v) => tv ? sende(_tv.call('vol', {'set': (v * 100).round()})) : sende(cast.setVolume(v));

  Future<void> stop() async {
    if (tv) return sende(_tv.cmd('stop'));
    if (play.airplay) {
      await play.stop();
      return;
    }
    await play.stop();
    app.target = 'phone';
    app.changed();
  }
}

final _tv = tv;
final blurry = ImageFilter.blur(sigmaX: 44, sigmaY: 44, tileMode: TileMode.decal);

class LaeuftSeite extends StatefulWidget {
  const LaeuftSeite({super.key});
  @override
  State<LaeuftSeite> createState() => _LaeuftSeiteState();
}

class _LaeuftSeiteState extends State<LaeuftSeite> {
  Duration? _zieht;
  bool _warFern = false;
  DateTime _laut = DateTime(0);

  @override
  void initState() {
    super.initState();
    _warFern = play.far;
    play.addListener(_wechsel);
  }

  @override
  void dispose() {
    play.removeListener(_wechsel);
    super.dispose();
  }

  /// AirPlay beendet: Der Film läuft auf dem iPhone weiter, also zurück zum Player.
  void _wechsel() {
    if (play.far) _warFern = true;
    if (_warFern && !play.far && play.active && vollbild == 'laeuft') {
      _warFern = false;
      aussen.currentState!.pushReplacement(Vollbild('player', const PlayerSeite()));
    }
  }

  /// „German - Dolby Digital+ - 5.1 - Default“ wird „German · Dolby Digital+ · 5.1“.
  static String _spur(String s) => s.split(' - ').where((t) => t != 'Default').join(' · ');

  void _lautstaerke(Fern s, double v, {bool ende = false}) {
    if (!ende && DateTime.now().difference(_laut) < const Duration(milliseconds: 120)) return;
    _laut = DateTime.now();
    s.setVolume(v);
  }

  @override
  Widget build(BuildContext context) => Nacht(
        child: ListenableBuilder(
          listenable: Listenable.merge([tv, play, cast]),
          builder: (context, _) {
            final s = Fern.jetzt(), mq = MediaQuery.of(context), f = Farben.nacht;
            if (s == null) {
              return ColoredBox(
                color: Farben.schwarz,
                child: Padding(padding: EdgeInsets.fromLTRB(24, mq.viewPadding.top, 24, 0), child: Column(children: [
                  Fensterkopf(tv.paired ? tv.name : 'Fernseher'),
                  Leer('tv', play.loading ? 'Startet' : 'Hier läuft nichts', children: [Knopf('Etwas aussuchen', icon: 'compass', primary: true, onTap: () => zuReiter(1))]),
                ])),
              );
            }
            return ColoredBox(
              color: Farben.schwarz,
              child: DefaultTextStyle(
                style: txt(15, line: 20, color: Farben.weiss),
                child: Stack(children: [
                  // Schein in den Farben des Bildes
                  Positioned(
                    left: -60, right: -60, top: -40, height: mq.size.height * .62,
                    // Der weiche Rand des Bildes liefe sonst unter der Maske als heller Streifen weiter
                    child: ClipRect(child: ShaderMask(
                      blendMode: BlendMode.dstIn, shaderCallback: (r) => const RadialGradient(radius: .5, colors: [Color(0x80000000), Color(0x00000000)]).createShader(r),
                      child: ImageFiltered(imageFilter: blurry, child: Bild(s.image)),
                    )),
                  ),
                  LayoutBuilder(
                    builder: (context, box) => SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(24, mq.viewPadding.top, 24, 24 + mq.viewPadding.bottom),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: (box.maxHeight - mq.viewPadding.top - 24 - mq.viewPadding.bottom).clamp(0, double.infinity)),
                        child: Schmal(child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Fensterkopf(s.geraet, unter: s.art),
                            const SizedBox(height: 14),
                            Bildkachel(s.image, r: 24),
                            const SizedBox(height: 20),
                            Text(s.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: disp(26, w: FontWeight.w700, line: 31, spacing: -.02, color: Farben.weiss)),
                            if (s.line.isNotEmpty) Text(s.line, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(15, line: 21, color: f.dim)),
                            const SizedBox(height: 14),
                            Zeitgeber(builder: (_) {
                              final p = _zieht ?? s.pos, d = s.dur;
                              return Column(children: [
                                Schieber(d == Duration.zero ? 0 : p.inMilliseconds / d.inMilliseconds, onChange: (v) => setState(() => _zieht = d * v), onEnd: (v) {
                                  s.seek(d * v);
                                  setState(() => _zieht = null);
                                }),
                                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                  Text(clock(p), style: txt(13, line: 18, color: f.dim, ziffern: true)),
                                  Text('−${clock(d - p)}', style: txt(13, line: 18, color: f.dim, ziffern: true)),
                                ]),
                              ]);
                            }),
                            const SizedBox(height: 10),
                            GlasGruppe(child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                              if (s.folge) Rund('prev', 'Vorige Folge', onTap: s.prev ? () => s.go(-1) : null) else const SizedBox(width: Mass.tipp),
                              Rund('rw', '10 Sekunden zurück', size: 52, ic: 27, onTap: () => s.jump(-10)),
                              Rund(s.playing ? 'pause' : 'play', s.playing ? 'Pause' : 'Abspielen', size: 76, hell: true, onTap: s.toggle),
                              Rund('ff', '10 Sekunden vor', size: 52, ic: 27, onTap: () => s.jump(10)),
                              if (s.folge) Rund('next', 'Nächste Folge', onTap: s.next ? () => s.go(1) : null) else const SizedBox(width: Mass.tipp),
                            ])),
                          ]),
                          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            const SizedBox(height: 16),
                            if (s.volume != null)
                              Row(spacing: 14, children: [
                                Ic('speaker', size: 20, color: f.dim),
                                Expanded(child: Schieber(s.volume!, dick: true, label: 'Lautstärke', onChange: (v) => _lautstaerke(s, v), onEnd: (v) => _lautstaerke(s, v, ende: true))),
                              ]),
                            if (s.tv && _tv.player?.error != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_tv.player!.error!, textAlign: TextAlign.center, style: txt(14, line: 19, color: f.erText))),
                            const SizedBox(height: 8),
                            Kasten([
                              if (s.audios.isNotEmpty) Auswahl('Tonspur', [for (final a in s.audios) _spur(a.$2)], s.audios.indexWhere((a) => a.$1 == s.audio), (i) => s.setAudio(s.audios[i].$1)),
                              Auswahl('Untertitel', ['Aus', for (final a in s.subs) _spur(a.$2)], s.subs.indexWhere((a) => a.$1 == s.sub) + 1, (i) => s.setSub(i == 0 ? -1 : s.subs[i - 1].$1)),
                              if (s.qualities.isNotEmpty) Auswahl('Qualität', s.qualities, s.quality, s.setQuality),
                            ], pad: EdgeInsets.zero),
                            const SizedBox(height: 16),
                            GlasGruppe(child: Row(spacing: 10, children: [
                              Expanded(child: Knopf(istIos ? 'Auf dem iPhone weiterschauen' : 'Auf dem Telefon weiterschauen', icon: 'phone', wide: true, onTap: hierWeiter)),
                              Rund('close', 'Beenden', size: 48, ic: 20, onTap: () async {
                                await s.stop();
                                if (vollbild == 'laeuft') aussen.currentState!.pop();
                              }),
                            ])),
                          ]),
                        ])),
                      ),
                    ),
                  ),
                ]),
              ),
            );
          },
        ),
      );
}

/// Kopf eines Vollbilds mit Pfeil nach unten.
class Fensterkopf extends StatelessWidget {
  const Fensterkopf(this.title, {super.key, this.unter = '', this.onClose});
  final String title, unter;
  final VoidCallback? onClose;
  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    return SizedBox(
      height: 60,
      child: Row(children: [
        Rund('chevD', 'Schließen', ic: 20, onTap: onClose ?? () => Navigator.of(context).maybePop()),
        Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(16, line: 21, color: f.ink)),
          if (unter.isNotEmpty) Text(unter, style: txt(12, line: 14, color: f.dim)),
        ])),
        if (istIos && play.airplay) const Rund('airplay', 'AirPlay', on: true, onTap: Native.airplay) else const SizedBox(width: Mass.tipp),
      ]),
    );
  }
}
