import 'dart:async';

import 'package:flutter/foundation.dart';

import 'net.dart';
import 'store.dart';
import 'tv.dart';

final update = Update();

/// Neue Versionen von Jellydroid für den Fernseher. Gesucht wird, solange die App offen ist,
/// laden und installieren macht der Fernseher selbst (docs/HANDY-SCHNITTSTELLE.md, Methoden update und setup).
class Update extends ChangeNotifier {
  static const _repo = 'eletzaa/jellydroidtv';

  /// Ab dieser Version kann sich der Fernseher selbst aktualisieren.
  static const ab = '1.31';

  Update() {
    tv.addListener(_tv);
  }

  String? _latest;
  List<List<String>> _zeilen = [];
  DateTime _at = DateTime(0);
  Timer? _timer;
  bool _sucht = false;

  /// Version am Fernseher, auch wenn er gerade aus ist.
  String? get installed {
    final j = Store.json('tvver') as Map?;
    return tv.state?['tv']?['ver'] ?? (tv.paired && j?['id'] == tv.id ? j!['ver'] as String? : null);
  }

  String? get version {
    final i = installed, l = _latest;
    return tv.paired && i != null && l != null && vergleiche(l, i) > 0 ? l : null;
  }

  bool get kann => installed != null && vergleiche(installed!, ab) >= 0;

  /// Namen der Funktionen, die mit der neuen Version dazukommen.
  List<String> get neu => version == null ? [] : neuerungen(_zeilen, installed!, version!);

  Map? get _st => tv.connected ? (tv.state?['update'] as Map?) : null;
  String get phase => _st?['phase'] ?? 'idle';
  int get prozent => (_st?['pct'] as num? ?? 0).toInt();
  String? get fehler => _st?['error'];

  /// Funktionen am Fernseher, die noch nicht eingerichtet sind.
  int get offen => tv.connected ? (tv.state?['todo'] as num? ?? 0).toInt() : 0;

  /// Version, die von hier aus gerade installiert wird. Der Fernseher ist dabei kurz weg.
  String? ziel;
  String? fertig;

  void _tv() {
    final v = tv.state?['tv']?['ver'] as String?;
    if (v != null && (Store.json('tvver') as Map?)?['ver'] != v) Store.setJson('tvver', {'id': tv.id, 'ver': v});
    final z = ziel;
    if (z != null && tv.connected) {
      if (v != null && vergleiche(v, z) >= 0) {
        fertig = v;
        ziel = null;
      } else if (phase == 'idle' && _gestartet) {
        ziel = null; // abgebrochen oder fehlgeschlagen
      } else if (phase != 'idle') {
        _gestartet = true;
      }
    }
    notifyListeners();
  }

  bool _gestartet = false;

  /// App im Vordergrund: sofort suchen, danach alle 15 Minuten.
  void resume() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 15), (_) => suche());
    suche();
  }

  void pause() => _timer?.cancel();

  /// GitHub erlaubt ohne Anmeldung 60 Abfragen je Stunde.
  Future<bool> suche({bool sofort = false}) async {
    if (_sucht || !tv.paired || !sofort && DateTime.now().difference(_at) < const Duration(minutes: 2)) return true;
    _sucht = true;
    try {
      final l = (await send('GET', 'https://api.github.com/repos/$_repo/contents/launcher/ausgabe')).json as List;
      final v = hoechste([for (final e in l) '${e['name']}']);
      try {
        _zeilen = zeilen((await send('GET', 'https://raw.githubusercontent.com/$_repo/main/installer/daten/funktionen.tsv')).body);
      } catch (_) {} // ohne Neuerungen geht es auch
      _latest = v;
      _at = DateTime.now();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Update: $e');
      return false;
    } finally {
      _sucht = false;
    }
  }

  Future<void> starte() async {
    ziel = version;
    fertig = null;
    _gestartet = false;
    notifyListeners();
    try {
      final r = await tv.call('update', {'do': 'install'}) as Map;
      if (r['phase'] == 'idle') ziel = null;
      tv.state?['update'] = r;
    } catch (_) {
      ziel = null;
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  static int vergleiche(String a, String b) {
    final x = a.split('.').map((s) => int.tryParse(s) ?? 0).toList(), y = b.split('.').map((s) => int.tryParse(s) ?? 0).toList();
    for (var i = 0; i < x.length || i < y.length; i++) {
      final c = (i < x.length ? x[i] : 0).compareTo(i < y.length ? y[i] : 0);
      if (c != 0) return c;
    }
    return 0;
  }

  static String? hoechste(List<String> dateien) {
    final v = [for (final d in dateien) ?RegExp(r'^Jellydroid-V(\d+(\.\d+)+)\.apk$').firstMatch(d)?[1]]..sort(vergleiche);
    return v.lastOrNull;
  }

  static List<List<String>> zeilen(String tsv) => [for (final l in tsv.split('\n')) if (l.trim().isNotEmpty && !l.startsWith('#') && l.split('\t').length > 3) l.trim().split('\t')];

  static List<String> neuerungen(List<List<String>> zeilen, String von, String bis) => [for (final z in zeilen) if (vergleiche(z[1], von) > 0 && vergleiche(z[1], bis) <= 0) z[2]];
}
