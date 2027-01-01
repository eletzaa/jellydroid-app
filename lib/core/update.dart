import 'dart:async';

import 'package:flutter/foundation.dart';

import 'net.dart';
import 'store.dart';
import 'tv.dart';

final update = Update();

/// New versions of Jellydroid for the TV. The app searches as long as it is open,
/// the TV downloads and installs by itself (docs/PHONE-INTERFACE.md, methods update and setup).
class Update extends ChangeNotifier {
  static const _repo = 'eletzaa/jellydroidtv';

  /// From this version on the TV can update itself.
  static const minVersion = '1.31';

  Update() {
    tv.addListener(_tv);
  }

  String? _latest;
  List<List<String>> _rows = [];
  DateTime _at = DateTime(0);
  Timer? _timer;
  bool _checking = false;

  /// Version on the TV, even if it is off right now.
  String? get installed {
    final j = Store.json('tvver') as Map?;
    return tv.state?['tv']?['ver'] ?? (tv.paired && j?['id'] == tv.id ? j!['ver'] as String? : null);
  }

  String? get version {
    final i = installed, l = _latest;
    return tv.paired && i != null && l != null && compare(l, i) > 0 ? l : null;
  }

  bool get supported => installed != null && compare(installed!, minVersion) >= 0;

  /// Names of the features that come with the new version.
  List<String> get newFeatures => version == null ? [] : featuresBetween(_rows, installed!, version!);

  Map? get _st => tv.connected ? (tv.state?['update'] as Map?) : null;
  String get phase => _st?['phase'] ?? 'idle';
  int get percent => (_st?['pct'] as num? ?? 0).toInt();
  String? get error => _st?['error'];

  /// Features on the TV that are not set up yet.
  int get pending => tv.connected ? (tv.state?['todo'] as num? ?? 0).toInt() : 0;

  /// Version being installed from here right now. The TV is away for a moment meanwhile.
  String? targetVersion;
  String? finished;

  void _tv() {
    final v = tv.state?['tv']?['ver'] as String?;
    if (v != null && (Store.json('tvver') as Map?)?['ver'] != v) Store.setJson('tvver', {'id': tv.id, 'ver': v});
    final z = targetVersion;
    if (z != null && tv.connected) {
      if (v != null && compare(v, z) >= 0) {
        finished = v;
        targetVersion = null;
      } else if (phase == 'idle' && _started) {
        targetVersion = null; // cancelled or failed
      } else if (phase != 'idle') {
        _started = true;
      }
    }
    notifyListeners();
  }

  bool _started = false;

  /// App in the foreground: search right away, then every 15 minutes.
  void resume() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 15), (_) => check());
    check();
  }

  void pause() => _timer?.cancel();

  /// GitHub allows 60 requests per hour without signing in.
  Future<bool> check({bool force = false}) async {
    if (_checking || !tv.paired || !force && DateTime.now().difference(_at) < const Duration(minutes: 2)) return true;
    _checking = true;
    try {
      final l = (await send('GET', 'https://api.github.com/repos/$_repo/contents/launcher/ausgabe')).json as List;
      final v = newest([for (final e in l) '${e['name']}']);
      try {
        // The old path stays, installed versions read it too
        _rows = rows((await send('GET', 'https://raw.githubusercontent.com/$_repo/main/installer/daten/funktionen.tsv')).body);
      } catch (_) {} // it works without the news too
      _latest = v;
      _at = DateTime.now();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Update: $e');
      return false;
    } finally {
      _checking = false;
    }
  }

  Future<void> install() async {
    targetVersion = version;
    finished = null;
    _started = false;
    notifyListeners();
    try {
      final r = await tv.call('update', {'do': 'install'}) as Map;
      if (r['phase'] == 'idle') targetVersion = null;
      tv.state?['update'] = r;
    } catch (_) {
      targetVersion = null;
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  static int compare(String a, String b) {
    final x = a.split('.').map((s) => int.tryParse(s) ?? 0).toList(), y = b.split('.').map((s) => int.tryParse(s) ?? 0).toList();
    for (var i = 0; i < x.length || i < y.length; i++) {
      final c = (i < x.length ? x[i] : 0).compareTo(i < y.length ? y[i] : 0);
      if (c != 0) return c;
    }
    return 0;
  }

  static String? newest(List<String> files) {
    final v = [for (final d in files) ?RegExp(r'^Jellydroid-V(\d+(\.\d+)+)\.apk$').firstMatch(d)?[1]]..sort(compare);
    return v.lastOrNull;
  }

  static List<List<String>> rows(String tsv) => [for (final l in tsv.split('\n')) if (l.trim().isNotEmpty && !l.startsWith('#') && l.split('\t').length > 3) l.trim().split('\t')];

  static List<String> featuresBetween(List<List<String>> rows, String from, String until) => [for (final z in rows) if (compare(z[1], from) > 0 && compare(z[1], until) <= 0) z[2]];
}
