import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/app.dart';
import '../core/cast.dart';
import '../core/discovery.dart';
import '../core/downloads.dart';
import '../core/models.dart';
import '../core/tv.dart';
import '../ui/platform.dart';
import 'native.dart';
import 'srt.dart';

/// What the app tells the server about the formats it can play.
Map<String, dynamic> deviceProfile({required bool cast, bool subtitles = false, Map caps = const {}}) {
  Map<String, dynamic> hls(String video, String audio, {String container = 'ts', int ch = 6}) => {
        'Type': 'Video', 'Context': 'Streaming', 'Protocol': 'hls', 'Container': container, 'VideoCodec': video, 'AudioCodec': audio, 'MaxAudioChannels': '$ch', 'MinSegments': 1, 'BreakOnNonKeyFrames': container == 'ts',
      };
  const text = ['srt', 'subrip', 'ass', 'ssa', 'vtt', 'webvtt', 'mov_text', 'ttml'], image = ['pgssub', 'pgs', 'dvdsub', 'dvbsub'];
  Map<String, dynamic> p(List direct, List trans, List codec) => {
        'Name': 'Jellydroid', 'MaxStreamingBitrate': 200000000, 'MaxStaticBitrate': 200000000, 'DirectPlayProfiles': direct, 'TranscodingProfiles': trans, 'CodecProfiles': codec, 'ContainerProfiles': [],
        'SubtitleProfiles': [
          for (final f in text) {'Format': f, 'Method': 'External'},
          if (subtitles) {'Format': 'vtt', 'Method': 'Hls'},
          for (final f in image) {'Format': f, 'Method': 'Encode'},
        ],
      };
  if (cast) {
    return p([], [hls('h264', 'aac', ch: 2)], [
      {'Type': 'Video', 'Codec': 'h264', 'Conditions': [_max('VideoLevel', '41'), _max('Width', '1920'), _max('VideoBitDepth', '8')]},
    ]);
  }
  if (isIos) {
    return p([
      {'Type': 'Video', 'Container': 'mp4,m4v,mov', 'VideoCodec': 'h264,hevc', 'AudioCodec': 'aac,ac3,eac3,mp3,alac,flac'},
    ], [hls('hevc,h264', 'aac,ac3,eac3', container: 'mp4')], [
      {'Type': 'Video', 'Codec': 'hevc', 'Conditions': [{'Condition': 'EqualsAny', 'Property': 'VideoCodecTag', 'Value': 'hvc1|dvh1', 'IsRequired': false}]},
      {'Type': 'Video', 'Codec': 'h264', 'Conditions': [_max('VideoBitDepth', '8')]},
    ]);
  }
  final v = List<String>.from(caps['video'] ?? ['h264', 'hevc']), a = List<String>.from(caps['audio'] ?? ['aac', 'mp3', 'ac3', 'eac3', 'opus', 'flac']);
  return p([
    {'Type': 'Video', 'Container': 'mkv,webm,mp4,m4v,mov,ts,mpegts,m2ts,avi', 'VideoCodec': v.join(','), 'AudioCodec': a.join(',')},
  ], [hls(v.contains('hevc') ? 'hevc,h264' : 'h264', 'aac,ac3,eac3')], []);
}

Map<String, dynamic> _max(String p, String v) => {'Condition': 'LessThanEqual', 'Property': p, 'Value': v, 'IsRequired': false};

final play = Play();

/// Current playback on this device, via AirPlay or on a Chromecast.
/// The Jellydroid TV plays by itself, see [Tv].
class Play extends ChangeNotifier {
  Media? item;
  Source? source;
  List<Media> episodes = [];
  Duration pos = Duration.zero, dur = Duration.zero, buf = Duration.zero;
  bool playing = false, loading = false, ended = false, pip = false;
  String? error;
  double aspect = 16 / 9;

  bool airplay = false;
  String airplayName = 'AirPlay';
  Found? chromecast;
  bool get far => airplay || chromecast != null;
  bool get active => item != null;

  int quality = 0, audio = -1, sub = -1, delay = 0, tempo = 2, zoom = 3;
  static const speeds = [.5, .75, 1.0, 1.25, 1.5, 2.0], zooms = [70, 80, 90, 100, 110, 125, 133, 150];
  List<Track> audios = [], subs = [];
  List<SubtitleLine> _lines = [];
  Segment? intro, outro;
  Trickplay? trick;
  Download? local;
  bool introDone = false;

  int sleep = 0;
  static const sleeps = ['Aus', '15 Min', '30 Min', '60 Min', 'Ende des Titels'];
  Timer? _sleep;

  /// The player page should open, e.g. after picture in picture.
  VoidCallback? onRestore;

  int _run = 0;
  DateTime _reported = DateTime(0);
  StreamSubscription? _sub;
  Timer? _castTick;

  String? get line => _lines.isEmpty || airplay ? null : Srt.at(_lines, pos.inMilliseconds);
  Duration get rest => dur > pos ? dur - pos : Duration.zero;

  Media? neighbour(int d) {
    final m = item;
    if (m == null || !m.isEpisode) return null;
    final i = episodes.indexWhere((e) => e.id == m.id) + d;
    return i < 0 || i >= episodes.length || !episodes.any((e) => e.id == m.id) ? null : episodes[i];
  }

  bool get inIntro => intro != null && intro!.contains(pos);
  bool get inOutro => dur > Duration.zero && (outro != null && outro!.end > dur - const Duration(minutes: 5) ? pos >= outro!.start : rest < const Duration(seconds: 30)) && pos > const Duration(minutes: 1);

  List<String> get qualities {
    final s = source;
    return [['Original', if (s != null && s.resolution.isNotEmpty) s.resolution, if (s != null && s.bitrate >= 1e6) '${(s.bitrate / 1e6).round()} Mbit/s'].join(' · '), ...Preferences.qualities.skip(1)];
  }

  String get subtitle => item == null ? '' : item!.isEpisode ? item!.subtitle : [if (item!.year != null) '${item!.year}', ?item!.genres.firstOrNull].join(' · ');

  void _listen() {
    _sub ??= Native.events.listen(_event);
    cast.onEnd ??= (finished) {
      if (chromecast == null) return;
      pos = cast.position;
      if (finished) {
        _finished();
      } else {
        stop();
      }
    };
  }

  /// Starts a title. Series continue with the next episode.
  Future<void> start(Media m, {Duration? from, Found? on, int? audioIndex, int? subIndex}) async {
    _listen();
    final run = ++_run;
    await _stopped();
    if (chromecast != null && on == null) await cast.stop();
    if (on != null) unawaited(Native.close());
    chromecast = on;
    item = m;
    source = null;
    local = null;
    error = null;
    ended = introDone = false;
    loading = playing = true;
    intro = outro = null;
    trick = null;
    audios = subs = [];
    _lines = [];
    audio = audioIndex ?? -1;
    sub = subIndex ?? -2;
    pos = from ?? m.position;
    dur = m.runtime;
    buf = Duration.zero;
    quality = app.prefs.i(on != null ? 'castq' : app.wifi ? 'wifi' : 'cell');
    notifyListeners();
    try {
      final dl = downloads.of(m.id);
      if (m.type != 'Series' && dl?.done == true && on == null) {
        await _local(dl!, run);
        return;
      }
      final x = await app.jf.playable(m);
      if (run != _run) return;
      item = x;
      if (from == null) pos = x.position;
      dur = x.runtime;
      if (x.runtime > Duration.zero && x.runtime - pos < const Duration(seconds: 20)) pos = Duration.zero;
      notifyListeners();
      unawaited(_extras(x, run));
      await _load(run);
    } catch (e) {
      if (run != _run) return;
      debugPrint('Player: $e');
      error = App.errorText(e);
      loading = playing = false;
      if (chromecast != null) {
        final name = Cast.nameOf(chromecast!);
        clear();
        throw StateError('$name spielt den Titel nicht ab');
      }
      notifyListeners();
    }
  }

  Future<void> _local(Download d, int run) async {
    local = d;
    audios = [for (final a in d.audios) Track(index: a.$1, label: a.$2, codec: '', language: a.$3)];
    subs = [for (final s in d.subs) Track(index: s.$1, label: s.$2, codec: 'srt', language: s.$3, forced: s.$4)];
    if (audio < 0) audio = Downloads.prefAudio(audios, audios.firstOrNull?.index ?? -1);
    if (sub == -2) sub = Downloads.prefSub(subs);
    if (dur > Duration.zero && dur - pos < const Duration(seconds: 20)) pos = Duration.zero;
    await _openSub(run);
    final n = audios.indexWhere((a) => a.index == audio);
    await Native.open(url: downloads.path(d), start: pos, playing: true, title: item!.title, line: subtitle, image: downloads.poster(d) == null ? null : Uri.file(downloads.poster(d)!).toString(), audio: audios.length > 1 ? n : -1);
    await _apply();
    episodes = [for (final x in downloads.list) if (x.done && x.media.seriesId != null && x.media.seriesId == item!.seriesId) x.media]
      ..sort((a, b) => ((a.season ?? 0) * 1000 + (a.episode ?? 0)).compareTo((b.season ?? 0) * 1000 + (b.episode ?? 0)));
    notifyListeners();
    if (!app.offline) unawaited(_extras(item!, run));
  }

  Future<void> _extras(Media m, int run) async {
    final jf = app.jf;
    if (m.seriesId != null) {
      unawaited(jf.episodes(m.seriesId!).then((l) {
        if (run != _run) return;
        episodes = l.where((e) => (e.season ?? 0) > 0 || m.season == 0).toList();
        notifyListeners();
      }).catchError((_) {}));
    }
    try {
      final r = await Future.wait([jf.raw(m.id), jf.segments(m.id)]);
      if (run != _run) return;
      trick = jf.trickplay(r[0]);
      final s = r[1] as (Segment?, Segment?);
      intro = s.$1;
      outro = s.$2;
      notifyListeners();
    } catch (_) {}
  }

  /// Asks the server for the stream and hands it to the player or the Chromecast.
  Future<void> _load(int run, {bool resume = true}) async {
    final m = item!, jf = app.jf, far = chromecast, wasSource = source;
    loading = true;
    notifyListeners();
    if (wasSource != null) unawaited(jf.stopTranscode(wasSource));
    final caps = await Native.caps(), rate = Preferences.bitrates[quality];
    final profile = deviceProfile(cast: far != null, subtitles: airplay, caps: caps);
    var s = await jf.playback(m.id, profile, bitrate: rate, audio: audio >= 0 ? audio : null, start: pos);
    if (run != _run) return;
    audios = s.audio;
    subs = s.subs;
    final want = audio >= 0 ? audio : Downloads.prefAudio(audios, s.defaultAudio);
    if (sub == -2) sub = Downloads.prefSub(subs);
    final t = subs.where((x) => x.index == sub).firstOrNull;
    // The server burns in image subtitles. If it converts the sound it has to know the audio track.
    final burn = t != null && (t.isImage || airplay && !isIos) ? t.index : null;
    if (burn != null || (!s.direct && want != audio)) {
      unawaited(jf.stopTranscode(s));
      s = await jf.playback(m.id, profile, bitrate: rate, audio: want, burnSub: burn, start: pos);
      if (run != _run) return;
    }
    audio = want;
    source = s;
    if (far != null) {
      final text = t != null && !t.isImage ? jf.subtitleUrl(m.id, s.id, t.index, 'vtt') : null;
      await cast.load(far, url: s.url, title: m.title, line: subtitle, image: m.backdrop ?? m.image, start: pos, total: dur, subtitle: text, play: resume);
      if (run != _run) return;
      _castTick?.cancel();
      _castTick = Timer.periodic(const Duration(seconds: 1), (_) => _castState());
      _castState();
    } else {
      await _openSub(run);
      if (run != _run) return;
      var url = s.url;
      final n = audios.indexWhere((a) => a.index == audio);
      // With AirPlay the target device shows the subtitles, so they come as a track in the stream
      final imStream = airplay && t != null && !t.isImage;
      if (imStream && !s.direct) url = url.replaceAll(RegExp(r'&Subtitle(StreamIndex|Method)=[^&]*'), '') + ('&SubtitleStreamIndex=${t.index}&SubtitleMethod=Hls');
      await Native.open(url: url, start: pos, playing: resume, title: m.title, line: subtitle, image: m.backdrop ?? m.image, hls: !s.direct, audio: s.direct && audios.length > 1 ? n : -1, subs: imStream);
      await _apply();
    }
    playing = resume;
    notifyListeners();
    _report('', force: true);
  }

  Future<void> _apply() async {
    await Native.speed(speeds[tempo]);
    if (delay != 0) await Native.delay(delay);
    await Native.autoPip(app.prefs.b('pip'));
  }

  Future<void> _openSub(int run) async {
    _lines = [];
    final t = subs.where((x) => x.index == sub).firstOrNull;
    if (t == null || t.isImage) return;
    try {
      final s = local != null ? await File('${downloads.folder(local!)}/${t.index}.srt').readAsString() : await app.jf.subtitle(item!.id, source!.id, t.index);
      if (run == _run) _lines = Srt.parse(s);
    } catch (e) {
      debugPrint('Subtitles: $e');
    }
  }

  void _event(Map e) {
    if (item == null || chromecast != null) return;
    switch (e['ev']) {
      case 'state':
        final was = playing;
        pos = Duration(milliseconds: (e['pos'] as num).toInt());
        final d = (e['dur'] as num).toInt();
        if (d > 1000) dur = Duration(milliseconds: d);
        buf = Duration(milliseconds: (e['buf'] as num).toInt());
        playing = e['playing'] == true;
        loading = e['loading'] == true;
        if (was != playing) _report('/Progress', force: true);
        _tick();
      case 'ended':
        _finished();
        return;
      case 'error':
        _failed('${e['text']}');
        return;
      case 'size':
        aspect = (e['aspect'] as num).toDouble();
      case 'pip':
        pip = e['on'] == true;
      case 'restore':
        onRestore?.call();
      case 'airplay':
        airplayName = e['name'] ?? 'AirPlay';
        if (airplay != (e['on'] == true)) {
          airplay = e['on'] == true;
          // Subtitles move between app and target device
          if (sub >= 0 && local == null && source != null) _reload();
        }
    }
    notifyListeners();
  }

  bool _fallback = false;

  /// If the device cannot play a file after all, the server converts it.
  Future<void> _failed(String text) async {
    debugPrint('Player: $text');
    if (source?.direct == true && !_fallback && quality == 0) {
      _fallback = true;
      quality = 1;
      final run = ++_run;
      try {
        await _load(run);
        return;
      } catch (_) {}
    }
    error = 'Der Titel lässt sich nicht abspielen';
    loading = playing = false;
    notifyListeners();
  }

  void _castState() {
    if (chromecast == null) return;
    pos = cast.position;
    if (cast.duration > Duration.zero) dur = cast.duration;
    playing = cast.playing;
    loading = cast.loading;
    _tick();
    notifyListeners();
  }

  void _tick() {
    if (playing && !loading) _report('/Progress');
    if (inIntro && !introDone && app.prefs.b('intro')) skipIntro();
  }

  void skipIntro() {
    introDone = true;
    if (intro != null) seek(intro!.end);
  }

  void _report(String ev, {bool force = false}) {
    final s = source, m = item;
    if (s == null || m == null) {
      if (local != null && m != null && DateTime.now().difference(_reported) > const Duration(seconds: 10)) {
        _reported = DateTime.now();
        downloads.position(m.id, pos, dur, queue: true);
      }
      return;
    }
    if (!force && DateTime.now().difference(_reported) < const Duration(seconds: 10)) return;
    _reported = DateTime.now();
    m.position = pos;
    app.jf.report(ev, m.id, s, pos, paused: !playing, audio: audio >= 0 ? audio : null, sub: sub >= 0 ? sub : null).catchError((Object e) => debugPrint('Report: $e'));
  }

  /// Report the last position before something else plays or playback ends.
  Future<void> _stopped() async {
    final s = source, m = item;
    _castTick?.cancel();
    if (m == null) return;
    m.position = dur > Duration.zero && pos.inSeconds > dur.inSeconds * .95 ? Duration.zero : pos;
    if (local != null) {
      downloads.position(m.id, pos, dur, queue: true);
      unawaited(downloads.sync());
    } else if (s != null) {
      unawaited(app.jf.report('/Stopped', m.id, s, pos).then((_) => app.jf.stopTranscode(s)).catchError((_) {}));
    }
    app.watched();
    source = null;
    local = null;
  }

  Future<void> _finished() async {
    final m = item;
    if (m == null || ended) return;
    ended = true;
    pos = dur;
    playing = false;
    final nx = neighbour(1);
    unawaited(downloads.after(m));
    if (sleep == 4) {
      sleep = 0;
      notifyListeners();
      return;
    }
    if (nx != null && app.prefs.b('next')) return start(nx, from: Duration.zero, on: chromecast);
    if (far) {
      await stop();
      return;
    }
    await _stopped();
    notifyListeners();
  }

  // ---------- Controls ----------

  Future<void> toggle() async {
    if (ended && item != null) return start(item!, from: Duration.zero, on: chromecast);
    if (chromecast != null) {
      playing = !playing;
      notifyListeners();
      await cast.toggle();
      return;
    }
    playing = !playing;
    notifyListeners();
    playing ? await Native.play() : await Native.pause();
  }

  void seek(Duration p) {
    if (p < Duration.zero) p = Duration.zero;
    if (dur > Duration.zero && p > dur - const Duration(seconds: 1)) p = dur - const Duration(seconds: 1);
    pos = p;
    ended = false;
    chromecast != null ? cast.seek(p) : Native.seek(p);
    notifyListeners();
    Timer(const Duration(milliseconds: 600), () => _report('/Progress', force: true));
  }

  void jump(int s) => seek(pos + Duration(seconds: s));

  Future<void> go(int d) async {
    final n = neighbour(d);
    if (n != null) await start(n, from: Duration.zero, on: chromecast);
  }

  Future<void> _reload() async {
    final run = ++_run;
    try {
      await _load(run, resume: playing);
    } catch (e) {
      if (run != _run) return;
      error = App.errorText(e);
      loading = false;
      notifyListeners();
    }
  }

  void setQuality(int i) {
    quality = i;
    if (local != null) return;
    _reload();
  }

  void setAudio(int index) {
    audio = index;
    if (chromecast == null && (local != null || source?.direct == true)) {
      Native.audio(audios.indexWhere((a) => a.index == index));
      notifyListeners();
      _report('/Progress', force: true);
    } else {
      _reload();
    }
  }

  void setSub(int index) {
    final before = subs.where((t) => t.index == sub).firstOrNull, now = subs.where((t) => t.index == index).firstOrNull;
    sub = index;
    if (local == null && (far || before?.isImage == true || now?.isImage == true)) {
      _reload();
    } else {
      _openSub(_run).then((_) => notifyListeners());
    }
    notifyListeners();
  }

  void setTempo(int d) {
    tempo = (tempo + d).clamp(0, speeds.length - 1);
    Native.speed(speeds[tempo]);
    notifyListeners();
  }

  void setDelay(int d) {
    delay = (delay + d * 10).clamp(-2000, 2000);
    Native.delay(delay);
    notifyListeners();
  }

  void setZoom(int d) {
    zoom = (zoom + d).clamp(0, zooms.length - 1);
    notifyListeners();
  }

  void setSleep(int i) {
    sleep = i;
    _sleep?.cancel();
    if (i > 0 && i < 4) {
      _sleep = Timer(Duration(minutes: const [0, 15, 30, 60][i]), () {
        sleep = 0;
        if (playing) toggle();
        notifyListeners();
      });
    }
    notifyListeners();
  }

  /// Stops playback and returns the position.
  Future<(Media, Duration, int, int)?> stop() async {
    final m = item, p = pos, a = audio, s = sub;
    _run++;
    await _stopped();
    if (chromecast != null) unawaited(cast.stop());
    unawaited(Native.close());
    clear();
    return m == null ? null : (m, p, a, s);
  }

  void clear() {
    _sleep?.cancel();
    _castTick?.cancel();
    sleep = 0;
    item = null;
    source = null;
    local = null;
    chromecast = null;
    airplay = pip = playing = loading = _fallback = false;
    error = null;
    _lines = [];
    episodes = [];
    tempo = 2;
    zoom = 3;
    delay = 0;
    notifyListeners();
  }
}

/// Picture from the server's preview tile.
class PreviewTile {
  PreviewTile(this.url, this.x, this.y, this.t);
  final String url;
  final int x, y;
  final Trickplay t;

  static PreviewTile? at(Duration p) {
    final t = play.trick, m = play.item;
    if (t == null || m == null || play.local != null) return null;
    final n = math.min(t.count - 1, p.inMilliseconds ~/ math.max(1, t.interval.inMilliseconds)), per = t.cols * t.rows, i = n % per;
    return PreviewTile(app.jf.trickplayTile(m.id, t, n ~/ per), i % t.cols, i ~/ t.cols, t);
  }
}

