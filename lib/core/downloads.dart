import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:background_downloader/background_downloader.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../player/native.dart';
import '../ui/plattform.dart';
import 'app.dart';
import 'models.dart';
import 'store.dart';

/// Ein geladener oder noch ladender Titel. Alle Dateien liegen in einem eigenen Ordner.
class Download {
  Download(this.media, this.quality, {this.size = 0, this.state = 'warten', this.file = '', this.subs = const [], this.audios = const [], this.source, this.progress = 0, this.manual = true});
  final Media media;
  final int quality;
  int size;

  /// warten, laden, pause, fertig, fehler
  String state;
  String file;
  double progress;
  final bool manual;

  /// Untertitel als SRT-Dateien, Tonspuren wie in der Datei.
  List<(int index, String label, String? lang, bool forced)> subs;
  List<(int index, String label, String? lang)> audios;
  String? source;

  bool get done => state == 'fertig';
  String get id => media.id;
  int get got => done ? size : (size * progress).round();

  Map<String, dynamic> toJson() => {
        'media': media.toJson(), 'q': quality, 'size': size, 'state': state, 'file': file, 'progress': progress, 'manual': manual, 'source': source,
        'subs': [for (final s in subs) [s.$1, s.$2, s.$3, s.$4]], 'audios': [for (final a in audios) [a.$1, a.$2, a.$3]],
      };
  static Download fromJson(Map<String, dynamic> j) => Download(
        Media.fromJson(Map<String, dynamic>.from(j['media'])), j['q'], size: j['size'], state: j['state'], file: j['file'], progress: (j['progress'] as num).toDouble(), manual: j['manual'] ?? true, source: j['source'],
        subs: [for (final s in j['subs']) (s[0], s[1], s[2], s[3])], audios: [for (final a in j['audios']) (a[0], a[1], a[2])],
      );
}

final downloads = Downloads();

/// Lädt Filme und Folgen aufs Gerät, auch im Hintergrund.
class Downloads extends ChangeNotifier {
  List<Download> list = [];
  late String root;
  int total = 0, free = 0;

  static const _dir = 'downloads';
  static const bitrate = <int?>[null, 8000000, 3000000];

  Download? of(String id) => list.where((d) => d.id == id).firstOrNull;
  bool has(String id) => of(id)?.done == true;
  int get used => list.fold(0, (s, d) => s + d.got);
  String folder(Download d) => '$root/$_dir/${d.id}';
  String path(Download d) => '${folder(d)}/${d.file}';
  String? poster(Download d) {
    final f = '${folder(d)}/bild.jpg';
    return File(f).existsSync() ? f : null;
  }

  Future<void> init() async {
    root = (await getApplicationSupportDirectory()).path;
    try {
      list = [for (final j in Store.json('downloads') as List? ?? []) Download.fromJson(Map<String, dynamic>.from(j))];
    } catch (e) {
      debugPrint('Downloads: $e');
    }
    if (!Platform.isAndroid && !Platform.isIOS) return;
    FileDownloader().updates.listen(_update);
    // Höchstens zwei gleichzeitig, sonst rechnet der Server eine ganze Staffel auf einmal um
    await FileDownloader().configure(globalConfig: (Config.holdingQueue, (2, null, null)), androidConfig: (Config.runInForeground, Config.always));
    if (Platform.isAndroid) {
      FileDownloader().configureNotification(running: const TaskNotification('{displayName}', 'Wird geladen'), complete: null, progressBar: true);
    }
    await FileDownloader().start();
    unawaited(space());
  }

  Future<void> space() async {
    final s = await Native.space();
    total = s.$1;
    free = s.$2;
    notifyListeners();
  }

  void _save() {
    Store.setJson('downloads', [for (final d in list) d.toJson()]);
    notifyListeners();
  }

  /// Geschätzte Größe je Qualität.
  static int estimate(Source s, Duration runtime, int q) {
    final original = s.size > 0 ? s.size : s.bitrate * runtime.inSeconds ~/ 8;
    final b = bitrate[q];
    if (b == null) return original;
    final e = (b + 192000) * runtime.inSeconds ~/ 8;
    return original > 0 ? math.min(original, e) : e;
  }

  Future<Source> info(Media m) async {
    final raw = await app.jf.raw(m.id);
    final list = raw['MediaSources'] as List? ?? [];
    if (list.isEmpty) throw StateError('Titel nicht verfügbar');
    return app.jf.parseSource(m.id, list.first);
  }

  /// Mehrere Folgen auf einmal. Sie stehen sofort in der Liste und starten der Reihe nach.
  void addAll(List<Media> l, int q, Map<String, Source> sources) {
    for (final m in l) {
      if (of(m.id) == null) list.add(Download(m, q, size: sources[m.id] == null ? 0 : estimate(sources[m.id]!, m.runtime, q)));
    }
    _save();
    unawaited(_reihe());
  }

  /// Platz auf dem Gerät für [bytes], laufende Downloads mitgerechnet.
  bool passt(int bytes) => free == 0 || bytes + list.fold(0, (s, d) => s + (d.done ? 0 : d.size - d.got)) <= free - 300000000;

  bool _laeuft = false;
  final _startet = <String>{};

  /// Startet, was noch nicht beim System angemeldet ist.
  Future<void> _reihe() async {
    if (_laeuft) return;
    _laeuft = true;
    try {
      while (true) {
        final d = list.where((d) => d.state == 'warten' && d.file.isEmpty && !_startet.contains(d.id)).firstOrNull;
        if (d == null) break;
        try {
          await _start(d);
        } catch (e) {
          debugPrint('Laden: $e');
          d.file = '';
          d.state = app.offline ? 'pause' : 'fehler';
          _save();
        }
      }
    } finally {
      _laeuft = false;
    }
  }

  Future<void> add(Media m, int q, {bool manual = true}) async {
    if (of(m.id) != null) return;
    final d = Download(m, q, manual: manual);
    list.add(d);
    notifyListeners();
    try {
      await _start(d);
    } catch (_) {
      list.remove(d);
      _save();
      rethrow;
    }
  }

  DownloadTask _task(Download d, String url) => DownloadTask(
        taskId: d.id, url: url, filename: d.file, directory: '$_dir/${d.id}', baseDirectory: BaseDirectory.applicationSupport, updates: Updates.statusAndProgress, requiresWiFi: app.wahl.b('dlw'),
        retries: 3, allowPause: true, priority: 0, displayName: [d.media.title, d.media.label].whereType<String>().join(' · '), headers: {...app.jf.headers, 'Known-Content-Length': '${d.size}'},
      );

  Future<void> _start(Download d) async {
    if (!_startet.add(d.id)) return;
    try {
      await _anmelden(d);
    } finally {
      _startet.remove(d.id);
    }
  }

  Future<void> _anmelden(Download d) async {
    final m = d.media, s = await info(m), jf = app.jf;
    d.source = s.id;
    d.size = estimate(s, m.runtime, d.quality);
    await space();
    if (free > 0 && d.size > free - 300000000) throw StateError('Zu wenig Speicher auf dem Gerät');
    // Das iPhone spielt nur MP4 und MOV ab, Android fast alles
    final passt = Platform.isAndroid || (RegExp('MP4|MOV|M4V').hasMatch(s.container) && RegExp('H264|HEVC').hasMatch(s.video) && s.audio.every((a) => const {'aac', 'ac3', 'eac3', 'mp3', 'alac', 'flac'}.contains(a.codec)));
    final direkt = passt && d.quality == 0;
    final wunsch = prefAudio(s.audio, s.defaultAudio);
    final String url;
    if (direkt) {
      d.file = 'film.${s.container.toLowerCase().split(',').first}';
      d.audios = [for (final a in s.audio) (a.index, a.label, a.language)];
      url = '${jf.url}/Videos/${m.id}/stream?static=true&mediaSourceId=${s.id}&ApiKey=${jf.token}';
    } else {
      d.file = 'film.mp4';
      d.audios = [for (final a in s.audio) if (a.index == wunsch) (a.index, a.label, a.language)];
      final b = bitrate[d.quality];
      final h = switch (d.quality) { 1 => 1080, 2 => 720, _ => null };
      url = '${jf.url}/Videos/${m.id}/stream.mp4?mediaSourceId=${s.id}&deviceId=${Store.deviceId}&playSessionId=laden${m.id}&videoCodec=${b == null ? 'h264,hevc' : 'h264'}&audioCodec=aac&audioBitRate=192000&maxAudioChannels=2'
          '&allowVideoStreamCopy=${b == null || s.bitrate > 0 && s.bitrate <= b}${wunsch >= 0 ? '&audioStreamIndex=$wunsch' : ''}&subtitleMethod=Drop${b == null ? '' : '&videoBitRate=$b'}${h == null ? '' : '&maxHeight=$h'}&ApiKey=${jf.token}';
    }
    await Directory(folder(d)).create(recursive: true);
    await Native.noBackup('$root/$_dir');
    final subs = <(int, String, String?, bool)>[];
    for (final t in s.subs.where((t) => !t.isImage)) {
      try {
        await File('${folder(d)}/${t.index}.srt').writeAsString(await jf.subtitle(m.id, s.id, t.index));
        subs.add((t.index, t.label, t.language, t.forced));
      } catch (_) {}
    }
    d.subs = subs;
    final bild = m.backdrop ?? m.image;
    if (bild != null) {
      try {
        final r = await (await HttpClient().getUrl(Uri.parse(bild))).close();
        if (r.statusCode == 200) await r.pipe(File('${folder(d)}/bild.jpg').openWrite());
      } catch (_) {}
    }
    if (!list.contains(d)) return; // inzwischen gelöscht
    if (!await FileDownloader().enqueue(_task(d, url))) throw StateError('Download startet nicht');
    d.state = 'warten';
    _save();
  }

  Future<void> _update(TaskUpdate u) async {
    final d = of(u.task.taskId);
    if (d == null) return;
    switch (u) {
      case TaskProgressUpdate():
        if (u.progress >= 0 && u.progress <= 1) {
          d.progress = u.progress;
          if (d.state != 'pause') d.state = 'laden';
          notifyListeners();
        }
      case TaskStatusUpdate():
        switch (u.status) {
          case TaskStatus.running:
            d.state = 'laden';
          case TaskStatus.paused:
            d.state = 'pause';
          case TaskStatus.enqueued || TaskStatus.waitingToRetry:
            d.state = 'warten';
          case TaskStatus.complete:
            await _finish(d);
          case TaskStatus.canceled:
            d.state = 'pause';
            d.progress = 0;
          case TaskStatus.failed || TaskStatus.notFound:
            d.state = 'fehler';
        }
        _save();
    }
  }

  Future<void> _finish(Download d) async {
    final f = File(path(d));
    if (Platform.isIOS && d.file.endsWith('.mp4')) {
      // Fragmentiertes MP4 vom Server: neu verpacken, damit das iPhone sofort spulen kann
      await hvc1(f);
      final neu = '${folder(d)}/neu.mp4';
      if (await Native.remux(f.path, neu)) await File(neu).rename(f.path);
    }
    d.size = await f.length();
    d.progress = 1;
    d.state = 'fertig';
    unawaited(space());
    if (app.wahl.b('pDl')) unawaited(onDone?.call(d));
  }

  Future<void> Function(Download d)? onDone;

  /// iOS spielt HEVC nur mit der Kennung hvc1, der Server schreibt hev1.
  static Future<void> hvc1(File f) async {
    final r = await f.open(mode: FileMode.append);
    try {
      final head = Uint8List(math.min(4 << 20, await r.length()));
      await r.setPosition(0);
      await r.readInto(head);
      for (var i = 4; i < head.length - 4; i++) {
        if (head[i] == 0x68 && head[i + 1] == 0x65 && head[i + 2] == 0x76 && head[i + 3] == 0x31) {
          await r.setPosition(i);
          await r.writeFrom('hvc1'.codeUnits);
          break;
        }
        if (head[i] == 0x6d && head[i + 1] == 0x64 && head[i + 2] == 0x61 && head[i + 3] == 0x74) break; // mdat: ab hier nur noch Bilddaten
      }
    } finally {
      await r.close();
    }
  }

  Future<void> toggle(Download d) async {
    final t = (await FileDownloader().allTasks()).whereType<DownloadTask>().where((t) => t.taskId == d.id).firstOrNull;
    if (d.state == 'pause' && t != null && await FileDownloader().resume(t)) return;
    if ((d.state == 'laden' || d.state == 'warten') && t != null) {
      if (await FileDownloader().pause(t)) return;
      // Umgerechnete Titel lassen sich nicht anhalten, dann beginnt der Download später von vorn
      await FileDownloader().cancelTaskWithId(d.id);
      return;
    }
    d.progress = 0;
    d.state = 'warten';
    notifyListeners();
    await _start(d);
  }

  Future<void> remove(Download d) async {
    list.remove(d);
    _save();
    if (!d.done) await FileDownloader().cancelTaskWithId(d.id);
    try {
      await Directory(folder(d)).delete(recursive: true);
    } catch (_) {}
    unawaited(space());
  }

  Future<void> removeAll() async {
    for (final d in list.toList()) {
      await remove(d);
    }
  }

  /// Nach einer Folge: gesehene löschen und die nächsten drei nachladen, wenn die Serie geladen wird.
  Future<void> after(Media seen) async {
    final d = of(seen.id);
    if (d == null) return;
    d.media.played = true;
    if (seen.seriesId == null) return;
    if (app.wahl.b('auto') && !app.offline) {
      try {
        final all = await app.jf.episodes(seen.seriesId!), i = all.indexWhere((e) => e.id == seen.id);
        for (final e in all.skip(i + 1).take(3)) {
          if (!e.played) await add(e, d.quality, manual: false);
        }
      } catch (e) {
        debugPrint('Nachladen: $e');
      }
    }
    if (app.wahl.b('del')) await remove(d);
  }

  /// Stellen, die ohne Internet entstanden sind, an Jellyfin melden.
  Future<void> sync() async {
    if (!app.offline && app.jf.loggedIn) unawaited(_reihe());
    final open = Map<String, dynamic>.from(Store.json('stellen') as Map? ?? {});
    if (open.isEmpty || app.offline || !app.jf.loggedIn) return;
    for (final e in open.entries.toList()) {
      try {
        await app.jf.savePosition(e.key, Duration(milliseconds: e.value[0]), Duration(milliseconds: e.value[1]));
        open.remove(e.key);
      } catch (_) {}
    }
    await Store.setJson('stellen', open);
  }

  void position(String id, Duration pos, Duration total, {required bool queue}) {
    final d = of(id);
    if (d != null) {
      d.media.position = total > Duration.zero && pos.inSeconds > total.inSeconds * .95 ? Duration.zero : pos;
      _save();
    }
    if (queue) Store.setJson('stellen', {...Store.json('stellen') as Map? ?? {}, id: [pos.inMilliseconds, total.inMilliseconds]});
  }

  /// Tonspur nach der eingestellten Sprache.
  static int prefAudio(List<Track> l, int def) {
    final want = switch (app.wahl.i('lang')) { 0 => {'ger', 'deu', 'de'}, 1 => {'eng', 'en'}, _ => <String>{} };
    return (l.where((t) => want.contains(t.language)).firstOrNull ?? l.where((t) => t.index == def).firstOrNull ?? l.firstOrNull)?.index ?? -1;
  }

  /// Untertitel nach der Einstellung. Bild-Untertitel nur, wenn es keine Text-Untertitel gibt.
  static int prefSub(List<Track> l) {
    bool de(Track t) => const {'ger', 'deu', 'de'}.contains(t.language);
    bool en(Track t) => const {'eng', 'en'}.contains(t.language);
    final s = [...l.where((t) => !t.isImage), ...l.where((t) => t.isImage)];
    final Track? t = switch (app.wahl.i('sub')) {
      1 => s.where((t) => t.forced && (app.wahl.i('lang') == 1 ? en(t) : de(t))).firstOrNull,
      2 => s.where((t) => de(t) && !t.forced).firstOrNull ?? s.where(de).firstOrNull,
      3 => s.where((t) => en(t) && !t.forced).firstOrNull ?? s.where(en).firstOrNull,
      _ => null,
    };
    return t?.index ?? -1;
  }
}

bool get handy => istIos || Platform.isAndroid;
