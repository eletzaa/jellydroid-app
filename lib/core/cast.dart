import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'discovery.dart';

/// Chromecast über das offene Cast-Protokoll (TLS auf Port 8009, Protobuf-Rahmen mit JSON darin)
/// und Googles Standard-Empfänger. Dafür braucht die App kein Google-SDK.
class CastFrame {
  CastFrame(this.source, this.dest, this.ns, this.payload);
  final String source, dest, ns, payload;

  static void _varint(BytesBuilder b, int v) {
    while (v > 127) {
      b.addByte((v & 127) | 128);
      v >>= 7;
    }
    b.addByte(v);
  }

  Uint8List encode() {
    final b = BytesBuilder();
    void str(int field, String s) {
      final u = utf8.encode(s);
      _varint(b, field << 3 | 2);
      _varint(b, u.length);
      b.add(u);
    }

    b.add([8, 0]); // protocol_version = CASTV2_1_0
    str(2, source);
    str(3, dest);
    str(4, ns);
    b.add([5 << 3, 0]); // payload_type = STRING
    str(6, payload);
    final body = b.takeBytes(), head = ByteData(4)..setUint32(0, body.length);
    return Uint8List.fromList([...head.buffer.asUint8List(), ...body]);
  }

  static CastFrame decode(Uint8List d) {
    var i = 0;
    int varint() {
      var r = 0, s = 0;
      while (true) {
        final x = d[i++];
        r |= (x & 127) << s;
        if (x < 128) return r;
        s += 7;
      }
    }

    final f = <int, String>{};
    while (i < d.length) {
      final tag = varint();
      if (tag & 7 == 0) {
        varint();
      } else if (tag & 7 == 2) {
        final n = varint();
        f[tag >> 3] = utf8.decode(d.sublist(i, i + n), allowMalformed: true);
        i += n;
      } else {
        throw const FormatException('Cast-Rahmen');
      }
    }
    return CastFrame(f[2] ?? '', f[3] ?? '', f[4] ?? '', f[6] ?? '');
  }
}

final cast = Cast();

class Cast extends ChangeNotifier {
  final finder = Finder('_googlecast._tcp');

  static const _conn = 'urn:x-cast:com.google.cast.tp.connection', _beat = 'urn:x-cast:com.google.cast.tp.heartbeat';
  static const _recv = 'urn:x-cast:com.google.cast.receiver', _media = 'urn:x-cast:com.google.cast.media';
  static const _app = 'CC1AD845', _me = 'sender-0';

  Found? device;
  Socket? _s;
  BytesBuilder _buf = BytesBuilder(copy: false);
  int _req = 0;
  final Map<int, Completer<Map>> _open = {};
  String? _transport, _session;
  int? _mediaSession;
  Timer? _ping;
  DateTime _lastSeen = DateTime.now();
  Map? _load;

  bool playing = false, loading = false;
  Duration duration = Duration.zero;
  Duration _pos = Duration.zero;
  DateTime _at = DateTime.now();
  double volume = .5;

  /// Wiedergabe zu Ende (true) oder von außen beendet (false).
  void Function(bool finished)? onEnd;

  bool get active => device != null;
  Duration get position {
    final p = _pos + (playing && !loading ? DateTime.now().difference(_at) : Duration.zero);
    return duration > Duration.zero && p > duration ? duration : p;
  }

  static String nameOf(Found f) => f.attrs['fn'] ?? f.name;

  /// Geräte mit Bildschirm. Bit 0 der Fähigkeiten steht für Videoausgabe.
  List<Found> get devices => finder.found.where((f) => (int.tryParse(f.attrs['ca'] ?? '') ?? 1) & 1 == 1).toList();

  Future<void> _connect(Found f) async {
    // Chromecasts haben selbst signierte Zertifikate, wie bei allen Sendern ohne Google-SDK
    final s = await SecureSocket.connect(f.host, f.port, onBadCertificate: (_) => true, timeout: const Duration(seconds: 6));
    _s = s;
    _buf = BytesBuilder(copy: false);
    _lastSeen = DateTime.now();
    s.listen(_data, onDone: () => _lost(s), onError: (_) => _lost(s), cancelOnError: true);
    _send(_conn, 'receiver-0', {'type': 'CONNECT'});
    _ping?.cancel();
    _ping = Timer.periodic(const Duration(seconds: 5), (_) {
      if (DateTime.now().difference(_lastSeen) > const Duration(seconds: 20)) {
        s.destroy();
        _lost(s);
      } else {
        _send(_beat, 'receiver-0', {'type': 'PING'});
      }
    });
  }

  bool _again = false;
  Future<void> _lost(Socket s) async {
    if (!identical(s, _s)) return;
    _ping?.cancel();
    _s = null;
    _fail();
    final d = device;
    if (d == null || _again) return;
    // Nach dem Aufwecken des Handys läuft der Film am Chromecast weiter: wieder anhängen
    _again = true;
    for (var i = 0; i < 3 && device != null; i++) {
      try {
        await _connect(d);
        final st = await _ask(_recv, 'receiver-0', {'type': 'GET_STATUS'});
        if (!_takeReceiver(st)) break;
        _send(_conn, _transport!, {'type': 'CONNECT'});
        _status(await _ask(_media, _transport!, {'type': 'GET_STATUS'}));
        _again = false;
        return;
      } catch (_) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
    _again = false;
    _end(false);
  }

  /// App wieder im Vordergrund.
  void resume() {
    if (device != null && _s != null && DateTime.now().difference(_lastSeen) > const Duration(seconds: 8)) {
      final s = _s!;
      s.destroy();
      _lost(s);
    }
  }

  void _fail() {
    for (final c in _open.values) {
      if (!c.isCompleted) c.completeError(StateError('Verbindung getrennt'));
    }
    _open.clear();
  }

  void _send(String ns, String dest, Map m) {
    try {
      _s?.add(CastFrame(_me, dest, ns, jsonEncode(m)).encode());
    } catch (_) {}
  }

  Future<Map> _ask(String ns, String dest, Map<String, dynamic> m) {
    if (_s == null) return Future.error(StateError('Nicht verbunden'));
    final id = ++_req, c = _open[id] = Completer<Map>();
    _send(ns, dest, {...m, 'requestId': id});
    return c.future.timeout(const Duration(seconds: 20), onTimeout: () {
      _open.remove(id);
      throw TimeoutException('Chromecast');
    });
  }

  void _data(Uint8List d) {
    _lastSeen = DateTime.now();
    _buf.add(d);
    var b = _buf.takeBytes(), i = 0;
    while (b.length - i >= 4) {
      final n = ByteData.sublistView(b, i).getUint32(0);
      if (n > 1 << 20) {
        _s?.destroy();
        return;
      }
      if (b.length - i - 4 < n) break;
      try {
        _frame(CastFrame.decode(b.sublist(i + 4, i + 4 + n)));
      } catch (e) {
        debugPrint('Cast: $e');
      }
      i += 4 + n;
    }
    _buf.add(b.sublist(i));
  }

  void _frame(CastFrame f) {
    if (f.payload.isEmpty) return;
    final j = jsonDecode(f.payload) as Map;
    if (f.ns == _beat) {
      if (j['type'] == 'PING') _send(_beat, f.source, {'type': 'PONG'});
      return;
    }
    if (f.ns == _conn && j['type'] == 'CLOSE' && f.source == _transport) return _end(false);
    if (j['type'] == 'RECEIVER_STATUS') {
      final v = j['status']?['volume']?['level'] as num?;
      if (v != null) volume = v.toDouble();
      // Eine andere App hat übernommen
      final apps = j['status']?['applications'] as List? ?? [];
      if (_session != null && !_again && !apps.any((a) => a['sessionId'] == _session)) {
        _session = null;
        return _end(false);
      }
      notifyListeners();
    } else if (j['type'] == 'MEDIA_STATUS') {
      _status(j);
    }
    _open.remove(j['requestId'])?.complete(j);
  }

  bool _takeReceiver(Map j) {
    final a = (j['status']?['applications'] as List? ?? []).where((a) => a['appId'] == _app).firstOrNull;
    if (a == null) return false;
    _transport = a['transportId'];
    _session = a['sessionId'];
    return true;
  }

  void _status(Map j) {
    final s = (j['status'] as List? ?? []).firstOrNull;
    if (s == null) return;
    _mediaSession = s['mediaSessionId'] ?? _mediaSession;
    final state = s['playerState'];
    playing = state == 'PLAYING' || state == 'BUFFERING';
    loading = state == 'BUFFERING' || state == 'LOADING';
    if (s['currentTime'] != null) {
      _pos = Duration(milliseconds: ((s['currentTime'] as num) * 1000).round());
      _at = DateTime.now();
    }
    final d = s['media']?['duration'] as num?;
    if (d != null && d > 0) duration = Duration(milliseconds: (d * 1000).round());
    if (state == 'IDLE' && _load == null) {
      final why = s['idleReason'];
      if (why == 'FINISHED') return _end(true);
      if (why == 'CANCELLED' || why == 'ERROR') return _end(false);
    }
    notifyListeners();
  }

  void _end(bool finished) {
    if (device == null) return;
    if (!finished) _clear();
    onEnd?.call(finished);
    notifyListeners();
  }

  void _clear() {
    device = null;
    _ping?.cancel();
    final s = _s;
    _s = null;
    s?.destroy();
    _fail();
    _transport = _session = null;
    _mediaSession = null;
    playing = loading = false;
    _pos = duration = Duration.zero;
  }

  /// Startet [url] (HLS) auf [f]. Untertitel gehen als WebVTT mit.
  Future<void> load(Found f, {required String url, required String title, String? line, String? image, Duration start = Duration.zero, Duration total = Duration.zero, String? subtitle, bool play = true}) async {
    if (device != null && device!.name != f.name) await stop();
    final fresh = device == null || _s == null;
    device = f;
    loading = true;
    _pos = start;
    _at = DateTime.now();
    duration = total;
    notifyListeners();
    try {
      if (fresh) {
        await _connect(f);
        var st = await _ask(_recv, 'receiver-0', {'type': 'LAUNCH', 'appId': _app});
        for (var i = 0; !_takeReceiver(st); i++) {
          if (st['type'] == 'LAUNCH_ERROR' || i > 12) throw StateError('Chromecast startet nicht');
          await Future<void>.delayed(const Duration(milliseconds: 700));
          st = await _ask(_recv, 'receiver-0', {'type': 'GET_STATUS'});
        }
        _send(_conn, _transport!, {'type': 'CONNECT'});
      }
      _load = {
        'type': 'LOAD', 'autoplay': play, 'currentTime': start.inMilliseconds / 1000,
        if (subtitle != null) 'activeTrackIds': [1],
        'media': {
          'contentId': url, 'contentUrl': url, 'contentType': 'application/x-mpegurl', 'streamType': 'BUFFERED', 'hlsSegmentFormat': 'ts', 'hlsVideoSegmentFormat': 'mpeg2_ts',
          'duration': total.inMilliseconds / 1000,
          'metadata': {'metadataType': 0, 'title': title, 'subtitle': ?line, if (image != null) 'images': [{'url': image}]},
          if (subtitle != null)
            'tracks': [
              {'trackId': 1, 'type': 'TEXT', 'subtype': 'SUBTITLES', 'trackContentId': subtitle, 'trackContentType': 'text/vtt', 'name': 'Untertitel', 'language': 'de'},
            ],
          'textTrackStyle': {'backgroundColor': '#00000000', 'foregroundColor': '#FFFFFFFF', 'edgeType': 'DROP_SHADOW', 'edgeColor': '#000000FF', 'fontScale': 1},
        },
      };
      final r = await _ask(_media, _transport!, _load!.cast<String, dynamic>());
      _load = null;
      if (r['type'] != 'MEDIA_STATUS') throw StateError('Chromecast kann den Titel nicht abspielen');
      _status(r);
    } catch (_) {
      _load = null;
      _clear();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> _cmd(String type, [Map<String, dynamic> more = const {}]) async {
    if (_transport == null || _mediaSession == null) return;
    _status(await _ask(_media, _transport!, {'type': type, 'mediaSessionId': _mediaSession, ...more}));
  }

  Future<void> toggle() => _cmd(playing ? 'PAUSE' : 'PLAY');

  Future<void> seek(Duration p) {
    _pos = p;
    _at = DateTime.now();
    notifyListeners();
    return _cmd('SEEK', {'currentTime': p.inMilliseconds / 1000});
  }

  Future<void> setVolume(double v) {
    volume = v;
    notifyListeners();
    return _ask(_recv, 'receiver-0', {'type': 'SET_VOLUME', 'volume': {'level': v}});
  }

  Future<void> stop() async {
    final id = _session;
    if (id != null && _s != null) {
      _session = null;
      try {
        await _ask(_recv, 'receiver-0', {'type': 'STOP', 'sessionId': id}).timeout(const Duration(seconds: 3));
      } catch (_) {}
    }
    _clear();
    notifyListeners();
  }
}
