import 'dart:ui' show ImageFilter;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/app.dart';
import '../core/cast.dart';
import '../core/models.dart' show clock;
import '../core/tv.dart';
import '../player/native.dart';
import '../player/play.dart';
import '../ui/components.dart';
import 'player.dart';
import 'routes.dart';
import 'shell.dart';
import 'start_playback.dart';

/// Common view of the Jellydroid TV, Chromecast and AirPlay.
class RemotePlayback {
  RemotePlayback._(this.tv);
  final bool tv;

  static RemotePlayback? current() => play.active && play.far ? RemotePlayback._(false) : t.player != null ? RemotePlayback._(true) : null;
  static Tv get t => _tv;
  TvPlayer get _p => _tv.player ?? TvPlayer(const {});

  String get deviceName => tv ? _tv.name : play.airplay ? play.airplayName : play.chromecast == null ? '' : Cast.nameOf(play.chromecast!);
  String get kind => tv ? '' : play.airplay ? 'AirPlay' : 'Chromecast';
  String get title => tv ? _p.title : play.item?.title ?? '';
  String get line => tv ? _p.line : play.subtitle;
  String? get image => tv ? (_p.itemId.isEmpty || !app.jf.loggedIn ? null : app.jf.image(_p.episode && _p.seriesId != null ? _p.seriesId! : _p.itemId, 'Backdrop', width: 1280)) : play.item?.backdrop ?? play.item?.image;
  Duration get pos => tv ? _p.position : play.chromecast != null ? cast.position : play.pos;
  Duration get dur => tv ? _p.duration : play.dur;
  bool get playing => tv ? _p.playing : play.playing;
  bool get loading => tv ? _p.loading : play.loading;
  bool get prev => tv ? _p.prev : play.neighbour(-1) != null;
  bool get next => tv ? _p.next : play.neighbour(1) != null;
  bool get isEpisode => tv ? _p.episode : play.item?.isEpisode ?? false;

  void toggle() => tv ? runRemote(_tv.cmd('toggle')) : runRemote(play.toggle());
  void seek(Duration p) => tv ? runRemote(_tv.cmd('seek', p.inMilliseconds)) : play.seek(p);
  void jump(int s) => tv ? runRemote(_tv.cmd('jump', s * 1000)) : play.jump(s);
  void go(int d) => tv ? runRemote(_tv.cmd(d > 0 ? 'next' : 'prev')) : runRemote(play.go(d));

  List<(int, String)> get audios => tv ? _p.audios : [for (final a in play.audios) (a.index, a.label)];
  List<(int, String)> get subs => tv ? _p.subs : [for (final s in play.subs) (s.index, s.label)];
  List<String> get qualities => tv ? _p.qualities : play.qualities;
  int get audio => tv ? _p.audio : play.audio;
  int get sub => tv ? _p.sub : play.sub;
  int get quality => tv ? _p.quality : play.quality;
  void setAudio(int i) => tv ? runRemote(_tv.cmd('audio', i)) : play.setAudio(i);
  void setSub(int i) => tv ? runRemote(_tv.cmd('sub', i)) : play.setSub(i);
  void setQuality(int i) => tv ? runRemote(_tv.cmd('quality', i)) : play.setQuality(i);

  /// null if the device reports no volume.
  double? get volume => tv ? (_tv.muted ? 0 : _tv.volume == null ? null : _tv.volume! / 100) : play.chromecast != null ? cast.volume : null;
  void setVolume(double v) => tv ? runRemote(_tv.call('vol', {'set': (v * 100).round()})) : runRemote(cast.setVolume(v));

  Future<void> stop() async {
    if (tv) return runRemote(_tv.cmd('stop'));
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

class NowPlayingPage extends StatefulWidget {
  const NowPlayingPage({super.key});
  @override
  State<NowPlayingPage> createState() => _NowPlayingPageState();
}

class _NowPlayingPageState extends State<NowPlayingPage> {
  Duration? _dragging;
  bool _wasRemote = false;
  DateTime _lastVolume = DateTime(0);

  @override
  void initState() {
    super.initState();
    _wasRemote = play.far;
    play.addListener(_onChange);
  }

  @override
  void dispose() {
    play.removeListener(_onChange);
    super.dispose();
  }

  /// AirPlay ended: the film keeps playing on the iPhone, so back to the player.
  void _onChange() {
    if (play.far) _wasRemote = true;
    if (_wasRemote && !play.far && play.active && fullScreen == 'nowPlaying') {
      _wasRemote = false;
      outerNavigator.currentState!.pushReplacement(FullScreenRoute('player', const PlayerPage()));
    }
  }

  /// "German - Dolby Digital+ - 5.1 - Default" becomes "German · Dolby Digital+ · 5.1".
  static String _trackName(String s) => s.split(' - ').where((t) => t != 'Default').join(' · ');

  void _setVolume(RemotePlayback s, double v, {bool last = false}) {
    if (!last && DateTime.now().difference(_lastVolume) < const Duration(milliseconds: 120)) return;
    _lastVolume = DateTime.now();
    s.setVolume(v);
  }

  @override
  Widget build(BuildContext context) => DarkPage(
        child: ListenableBuilder(
          listenable: Listenable.merge([tv, play, cast]),
          builder: (context, _) {
            final s = RemotePlayback.current(), mq = MediaQuery.of(context), f = Palette.night;
            if (s == null) {
              return ColoredBox(
                color: Palette.black,
                child: Padding(padding: EdgeInsets.fromLTRB(24, mq.viewPadding.top, 24, 0), child: Column(children: [
                  FullScreenHeader(tv.paired ? tv.name : 'Fernseher'),
                  EmptyState('tv', play.loading ? 'Startet' : 'Hier läuft nichts', children: [PillButton('Etwas aussuchen', icon: 'compass', primary: true, onTap: () => goToTab(1))]),
                ])),
              );
            }
            return ColoredBox(
              color: Palette.black,
              child: DefaultTextStyle(
                style: txt(15, line: 20, color: Palette.white),
                child: Stack(children: [
                  // Glow in the colours of the picture
                  Positioned(
                    left: -60, right: -60, top: -40, height: mq.size.height * .62,
                    // Otherwise the soft edge of the picture would continue under the mask as a light stripe
                    child: ClipRect(child: ShaderMask(
                      blendMode: BlendMode.dstIn, shaderCallback: (r) => const RadialGradient(radius: .5, colors: [Color(0x80000000), Color(0x00000000)]).createShader(r),
                      child: ImageFiltered(imageFilter: blurry, child: RemoteImage(s.image)),
                    )),
                  ),
                  LayoutBuilder(
                    builder: (context, box) => SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(24, mq.viewPadding.top, 24, 24 + mq.viewPadding.bottom),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: (box.maxHeight - mq.viewPadding.top - 24 - mq.viewPadding.bottom).clamp(0, double.infinity)),
                        child: FormWidth(child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            FullScreenHeader(s.deviceName, subtitle: s.kind),
                            const SizedBox(height: 14),
                            PictureTile(s.image, r: 24),
                            const SizedBox(height: 20),
                            Text(s.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: disp(26, w: FontWeight.w700, line: 31, spacing: -.02, color: Palette.white)),
                            if (s.line.isNotEmpty) Text(s.line, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(15, line: 21, color: f.dim)),
                            const SizedBox(height: 14),
                            SecondsTicker(builder: (_) {
                              final p = _dragging ?? s.pos, d = s.dur;
                              return Column(children: [
                                TrackSlider(d == Duration.zero ? 0 : p.inMilliseconds / d.inMilliseconds, onChange: (v) => setState(() => _dragging = d * v), onEnd: (v) {
                                  s.seek(d * v);
                                  setState(() => _dragging = null);
                                }),
                                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                  Text(clock(p), style: txt(13, line: 18, color: f.dim, tabular: true)),
                                  Text('−${clock(d - p)}', style: txt(13, line: 18, color: f.dim, tabular: true)),
                                ]),
                              ]);
                            }),
                            const SizedBox(height: 10),
                            GlassGroup(child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                              if (s.isEpisode) RoundButton('prev', 'Vorige Folge', onTap: s.prev ? () => s.go(-1) : null) else const SizedBox(width: Sizes.tapArea),
                              RoundButton('rw', '10 Sekunden zurück', size: 52, ic: 27, onTap: () => s.jump(-10)),
                              RoundButton(s.playing ? 'pause' : 'play', s.playing ? 'Pause' : 'Abspielen', size: 76, bright: true, onTap: s.toggle),
                              RoundButton('ff', '10 Sekunden vor', size: 52, ic: 27, onTap: () => s.jump(10)),
                              if (s.isEpisode) RoundButton('next', 'Nächste Folge', onTap: s.next ? () => s.go(1) : null) else const SizedBox(width: Sizes.tapArea),
                            ])),
                          ]),
                          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            const SizedBox(height: 16),
                            if (s.volume != null)
                              Row(spacing: 14, children: [
                                Ic('speaker', size: 20, color: f.dim),
                                Expanded(child: TrackSlider(s.volume!, thick: true, label: 'Lautstärke', onChange: (v) => _setVolume(s, v), onEnd: (v) => _setVolume(s, v, last: true))),
                              ]),
                            if (s.tv && _tv.player?.error != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_tv.player!.error!, textAlign: TextAlign.center, style: txt(14, line: 19, color: f.errText))),
                            const SizedBox(height: 8),
                            RowBox([
                              if (s.audios.isNotEmpty) Dropdown('Tonspur', [for (final a in s.audios) _trackName(a.$2)], s.audios.indexWhere((a) => a.$1 == s.audio), (i) => s.setAudio(s.audios[i].$1)),
                              Dropdown('Untertitel', ['Aus', for (final a in s.subs) _trackName(a.$2)], s.subs.indexWhere((a) => a.$1 == s.sub) + 1, (i) => s.setSub(i == 0 ? -1 : s.subs[i - 1].$1)),
                              if (s.qualities.isNotEmpty) Dropdown('Qualität', s.qualities, s.quality, s.setQuality),
                            ], pad: EdgeInsets.zero),
                            const SizedBox(height: 16),
                            GlassGroup(child: Row(spacing: 10, children: [
                              Expanded(child: PillButton(isIos ? 'Auf dem iPhone weiterschauen' : 'Auf dem Telefon weiterschauen', icon: 'phone', wide: true, onTap: continueHere)),
                              RoundButton('close', 'Beenden', size: 48, ic: 20, onTap: () async {
                                await s.stop();
                                if (fullScreen == 'nowPlaying') outerNavigator.currentState!.pop();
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

/// Header of a full screen with an arrow pointing down.
class FullScreenHeader extends StatelessWidget {
  const FullScreenHeader(this.title, {super.key, this.subtitle = '', this.onClose});
  final String title, subtitle;
  final VoidCallback? onClose;
  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    return SizedBox(
      height: 60,
      child: Row(children: [
        RoundButton('chevD', 'Schließen', ic: 20, onTap: onClose ?? () => Navigator.of(context).maybePop()),
        Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(16, line: 21, color: f.ink)),
          if (subtitle.isNotEmpty) Text(subtitle, style: txt(12, line: 14, color: f.dim)),
        ])),
        if (isIos && play.airplay) const RoundButton('airplay', 'AirPlay', on: true, onTap: Native.airplay) else const SizedBox(width: Sizes.tapArea),
      ]),
    );
  }
}
