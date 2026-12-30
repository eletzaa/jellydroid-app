import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'discovery.dart';
import 'store.dart';
import 'tv_crypto.dart';

class TvError implements Exception {
  TvError(this.code, [this.left]);
  final String code;
  final int? left;
  @override
  String toString() => code;
}

/// Was am Fernseher im Jellydroid-Player läuft.
class TvPlayer {
  TvPlayer(this.j) : at = DateTime.now();
  final Map j;
  final DateTime at;

  String get itemId => j['itemId'] ?? '';
  String get title => j['title'] ?? '';
  String get line => j['line'] ?? '';
  String? get seriesId => j['seriesId'];
  bool get episode => j['type'] == 'Episode';
  bool get playing => j['playing'] == true;
  bool get loading => j['loading'] == true;
  String? get error => j['error'];
  Duration get duration => Duration(milliseconds: (j['dur'] as num? ?? 0).toInt());
  Duration get position {
    final p = Duration(milliseconds: (j['pos'] as num? ?? 0).toInt()) + (playing && !loading ? DateTime.now().difference(at) : Duration.zero);
    return duration > Duration.zero && p > duration ? duration : p;
  }

  List<(int, String)> _l(String k) => [for (final t in j[k] as List? ?? []) (t['i'] as int, t['label'] as String)];
  List<(int, String)> get audios => _l('audios');
  List<(int, String)> get subs => _l('subs');
  List<String> get qualities => List<String>.from(j['qualities'] ?? []);
  int get audio => j['audio'] ?? -1;
  int get sub => j['sub'] ?? -1;
  int get quality => j['quality'] ?? 0;
  bool get prev => j['prev'] == true;
  bool get next => j['next'] == true;
}

class PairLink {
  PairLink(this.host, this.port, this.id, this.name, this.secret);
  final String host, id, name, secret;
  final int port;

  /// jellydroid://pair?v=1&h=…&p=…&i=…&n=…&s=…
  static PairLink? parse(String s) {
    final u = Uri.tryParse(s);
    if (u == null || u.scheme != 'jellydroid' || u.host != 'pair') return null;
    final q = u.queryParameters, port = int.tryParse(q['p'] ?? '');
    if (q['h'] == null || port == null || q['i'] == null || q['s'] == null) return null;
    return PairLink(q['h']!, port, q['i']!, q['n'] ?? 'Fernseher', q['s']!);
  }
}

/// Laufende Kopplung: [start] zeigt den Code am Fernseher, [prove] schickt ihn zurück.
class Pairing {
  Pairing(this.host, this.port);
  final String host;
  final int port;
  WebSocket? _ws;
  StreamIterator? _in;
  late Uint8List _mac, _key;
  late String tvId, name;

  Future<Map> _next() async {
    if (!await _in!.moveNext()) throw TvError('closed');
    final j = jsonDecode(_in!.current as String) as Map;
    if (j['t'] == 'error') throw TvError(j['e'] ?? 'failed', j['left']);
    return j;
  }

  Future<void> start({required bool qr}) async {
    final ws = _ws = await Tv.open(host, port);
    _in = StreamIterator(ws);
    final own = PairKey.random();
    ws.add(jsonEncode({'t': 'pair', 'v': 1, 'id': Store.deviceId, 'name': phoneName, 'pk': base64Encode(own.public), 'qr': qr}));
    final a = await _next().timeout(const Duration(seconds: 15));
    tvId = a['id'];
    name = a['name'] ?? 'Fernseher';
    final pk = base64Decode(a['pk']);
    final k = pairKeys(own, pk);
    _mac = k.$1;
    _key = k.$2;
  }

  /// Bei falschem Code kommt [TvError] mit der Zahl der übrigen Versuche.
  Future<void> prove(String code) async {
    _ws!.add(jsonEncode({'t': 'proof', 'mac': base64Encode(hmac(_mac, proofText('phone', code, Store.deviceId, tvId)))}));
    final r = await _next().timeout(const Duration(seconds: 15));
    if (r['t'] != 'paired' || !same(base64Decode(r['mac']), hmac(_mac, proofText('tv', code, Store.deviceId, tvId)))) throw TvError('failed');
    await tv.adopt(tvId, name, host, port, base64Encode(_key));
    close();
  }

  void close() {
    _ws?.close();
    _ws = null;
  }

  static String get phoneName => Platform.isIOS ? 'iPhone' : 'Android-Telefon';
}

enum TvLink { none, searching, connected, away, unknown }

final tv = Tv();

/// Verbindung zum gekoppelten Fernseher. Verbindet sich von selbst neu, solange die App offen ist.
class Tv extends ChangeNotifier {
  final finder = Finder('_jellydroid._tcp');

  Map? get _saved => Store.json('tv') as Map?;
  bool get paired => _saved != null;
  String get id => _saved?['id'] ?? '';
  String get name => state?['tv']?['name'] ?? _saved?['name'] ?? 'Fernseher';

  TvLink link = TvLink.none;
  Map? state;
  bool get connected => link == TvLink.connected;
  bool get on => state?['tv']?['on'] != false;
  bool get allKeys => state?['tv']?['keys'] == 'all';
  int? get volume => (state?['vol']?['level'] as num?)?.toInt();
  bool get muted => state?['vol']?['mute'] == true;
  TvPlayer? player;

  WebSocket? _ws;
  Sealer? _up, _down;
  int _id = 0, _fails = 0, _run = 0;
  final Map<int, Completer<dynamic>> _open = {};
  Timer? _retry;
  bool active = false;

  static Future<WebSocket> open(String host, int port) async {
    final h = host.contains(':') ? '[$host]' : host;
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    final ws = await WebSocket.connect('ws://$h:$port/v1', customClient: http).timeout(const Duration(seconds: 6));
    ws.pingInterval = const Duration(seconds: 15);
    return ws;
  }

  Future<void> adopt(String id, String name, String host, int port, String key) async {
    await Store.setSecret('tv.key', key);
    await Store.setJson('tv', {'id': id, 'name': name, 'host': host, 'port': port});
    _drop();
    active = true;
    _connect();
  }

  /// App im Vordergrund.
  void resume() {
    active = true;
    _fails = 0;
    if (paired && _ws == null && link != TvLink.unknown) _connect();
  }

  /// App im Hintergrund: Verbindung sauber schließen, iOS würde sie sonst abreißen lassen.
  void pause() {
    active = false;
    _retry?.cancel();
    _drop();
    finder.stop();
    if (paired) link = TvLink.searching;
  }

  void networkChanged() {
    if (!active || !paired) return;
    _drop();
    _fails = 0;
    finder.restart();
    _connect();
  }

  void _drop() {
    _run++;
    _ws?.close();
    _ws = null;
    for (final c in _open.values) {
      if (!c.isCompleted) c.completeError(TvError('failed'));
    }
    _open.clear();
  }

  Future<void> _connect() async {
    _retry?.cancel();
    final s = _saved, key = Store.secret('tv.key');
    if (s == null || key == null || !active) return;
    final run = ++_run;
    if (link != TvLink.away) link = TvLink.searching;
    notifyListeners();
    finder.start();
    Object? err;
    // Erst die letzte Adresse, dann was im Heimnetz gefunden wurde
    final tried = <String>{};
    for (var round = 0; round < 2 && run == _run; round++) {
      final where = [
        if (round == 0) (s['host'] as String, s['port'] as int),
        for (final f in finder.found) if (f.attrs['id'] == s['id']) (f.host, f.port),
      ];
      for (final (host, port) in where) {
        if (run != _run) return;
        if (!tried.add('$host:$port')) continue;
        try {
          await _session(run, host, port, base64Decode(key));
          return;
        } on TvError catch (e) {
          err = e;
          if (e.code == 'unknown_phone') break;
        } catch (e) {
          err = e;
        }
      }
      if (err is TvError && err.code == 'unknown_phone') break;
      if (round == 0) await Future<void>.delayed(const Duration(milliseconds: 1500));
    }
    if (run != _run) return;
    if (err is TvError && err.code == 'unknown_phone') {
      link = TvLink.unknown;
      notifyListeners();
      return;
    }
    link = TvLink.away;
    state = null;
    player = null;
    notifyListeners();
    _later();
  }

  void _later() {
    _retry?.cancel();
    if (!active) return;
    _retry = Timer(Duration(seconds: [2, 5, 10, 20, 30][_fails.clamp(0, 4)]), _connect);
    _fails++;
  }

  Future<void> _session(int run, String host, int port, List<int> key) async {
    final ws = await open(host, port);
    if (run != _run) {
      ws.close();
      return;
    }
    final mine = Store.randomBytes(16), ready = Completer<void>();
    ws.listen((m) {
      try {
        if (!ready.isCompleted) {
          final j = jsonDecode(m as String) as Map;
          if (j['t'] != 'hello') throw TvError(j['e'] ?? 'failed');
          final (up, down) = sessionKeys(key, mine, base64Decode(j['n']));
          _up = Sealer(up);
          _down = Sealer(down);
          ready.complete();
          return;
        }
        if (run == _run) _message(jsonDecode(_down!.open(m as List<int>)) as Map);
      } catch (e) {
        if (!ready.isCompleted) ready.completeError(e);
        ws.close();
      }
    }, onDone: () {
      if (!ready.isCompleted) ready.completeError(TvError('failed'));
      if (run == _run && identical(_ws, ws)) {
        _drop();
        link = TvLink.searching;
        notifyListeners();
        _later();
      }
    }, onError: (_) {});
    ws.add(jsonEncode({'t': 'hello', 'v': 1, 'id': Store.deviceId, 'n': base64Encode(mine)}));
    await ready.future.timeout(const Duration(seconds: 8), onTimeout: () {
      ws.close();
      throw TvError('failed');
    });
    if (run != _run) {
      ws.close();
      return;
    }
    _ws = ws;
    _fails = 0;
    _setState(await call('state'));
    link = TvLink.connected;
    final s = _saved!;
    await Store.setJson('tv', {...s, 'host': host, 'port': port, 'name': name});
    notifyListeners();
  }

  void _message(Map j) {
    if (j['ev'] == 'state') {
      _setState(j['d']);
      notifyListeners();
    } else if (j['ev'] == 'unpaired') {
      forget(tell: false);
    } else if (j['id'] != null) {
      final c = _open.remove(j['id']);
      if (c == null || c.isCompleted) return;
      j['ok'] == true ? c.complete(j['r']) : c.completeError(TvError(j['e'] ?? 'failed'));
    }
  }

  void _setState(dynamic s) {
    state = s as Map?;
    player = state?['player'] == null ? null : TvPlayer(state!['player']);
  }

  Future<dynamic> call(String method, [Map<String, dynamic>? p]) {
    final ws = _ws;
    if (ws == null) return Future.error(TvError('failed'));
    final id = ++_id, c = _open[id] = Completer<dynamic>();
    ws.add(_up!.seal(jsonEncode({'id': id, 'm': method, 'p': ?p})));
    return c.future.timeout(const Duration(seconds: 15), onTimeout: () {
      _open.remove(id);
      throw TvError('failed');
    });
  }

  Future<void> play(String item, {Duration? pos, int? audio, int? sub, bool playing = true}) =>
      call('play', {'itemId': item, 'pos': ?pos?.inMilliseconds, 'audio': ?audio, 'sub': ?sub, 'playing': playing});

  Future<void> cmd(String what, [int? v]) => call('player', {'do': what, 'v': ?v});

  /// Beendet die Wiedergabe am Fernseher und liefert Titel und Stelle.
  Future<(String id, Duration pos, int? audio, int? sub)> take() async {
    final r = await call('take');
    return (r['itemId'] as String, Duration(milliseconds: (r['pos'] as num).toInt()), r['audio'] as int?, r['sub'] as int?);
  }

  Future<void> forget({bool tell = true}) async {
    if (tell && connected) {
      try {
        await call('unpair').timeout(const Duration(seconds: 3));
      } catch (_) {}
    }
    _retry?.cancel();
    _drop();
    await Store.setSecret('tv.key', null);
    await Store.setJson('tv', null);
    link = TvLink.none;
    state = null;
    player = null;
    notifyListeners();
  }
}
