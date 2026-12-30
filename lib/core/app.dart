import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../ui/bausteine.dart' show Meldung;
import 'cast.dart';
import 'jellyfin.dart';
import 'models.dart';
import 'net.dart';
import 'seerr.dart';
import 'store.dart';
import 'tv.dart';

/// Einstellungen der App. Reihenfolge der Listen = gespeicherter Wert.
class Wahlen {
  static const wege = ['Original', '1080p · 10 Mbit/s', '720p · 4 Mbit/s', '480p · 2 Mbit/s'];
  static const bitraten = <int?>[null, 10000000, 4000000, 2000000];
  static const laden = ['Original', '1080p', '720p'];
  static const ton = ['Deutsch', 'Englisch', 'Original'];
  static const untertitel = ['Aus', 'Erzwungene', 'Deutsch', 'Englisch'];
  static const sortierung = ['Titel A bis Z', 'Neueste zuerst', 'Beste Bewertung'];

  static const _i = {'wifi': 0, 'cell': 2, 'castq': 0, 'lang': 0, 'sub': 0, 'dlq': 1, 'sort': 0, 'subsize': 1, 'pad': 0};
  static const _b = {'next': true, 'intro': false, 'pip': true, 'dlw': true, 'auto': true, 'del': true, 'pReq': false, 'pEp': false, 'pDl': true, 'unseen': false};

  int i(String k) => Store.prefs.getInt('w.$k') ?? _i[k]!;
  bool b(String k) => Store.prefs.getBool('w.$k') ?? _b[k]!;
  String get design => Store.prefs.getString('w.design') ?? 'SYS';

  void set(String k, Object v) {
    if (v is int) Store.prefs.setInt('w.$k', v);
    if (v is bool) Store.prefs.setBool('w.$k', v);
    if (v is String) Store.prefs.setString('w.$k', v);
    app.changed();
  }
}

final app = App();

/// Zustand der App: Konten, Listen für die Seiten, Netz und Ziel der Wiedergabe.
class App extends ChangeNotifier {
  final jf = Jellyfin();
  final seerr = Seerr();
  final wahl = Wahlen();

  bool get ready => Store.prefs.getBool('fertig') ?? false;
  Future<void> finish() async {
    await Store.prefs.setBool('fertig', true);
    changed();
    refresh();
  }

  void changed() => notifyListeners();

  /// Auf welchem Gerät "Abspielen" startet: phone, tv oder der Name eines Chromecasts.
  String target = 'phone';

  List<ConnectivityResult> _net = [ConnectivityResult.wifi];
  bool get offline => _net.every((n) => n == ConnectivityResult.none);
  bool get wifi => _net.any((n) => n == ConnectivityResult.wifi || n == ConnectivityResult.ethernet || n == ConnectivityResult.other);

  /// Jellyfin: null = noch nicht gefragt.
  bool? jfOk;
  bool? srOk;

  List<Media> resume = [], next = [], latest = [], trending = [], requests = [], movies = [], series = [];
  Map<String, List<Media>> onService = {};
  List<(String, List<Media>)> genreRows = [];
  bool loadingHome = false, loadingDisc = false;
  DateTime _homeAt = DateTime(0), _discAt = DateTime(0);

  Set<String> hidden = {};
  List<String> searches = [];

  /// Merkliste für Titel, die noch fehlen. Vorhandene Titel stehen in Jellyfin als Favorit.
  Map<String, Map<String, dynamic>> marked = {};

  Future<void> init() async {
    hidden = (Store.prefs.getStringList('versteckt') ?? []).toSet();
    searches = Store.prefs.getStringList('suchen') ?? [];
    marked = {for (final e in (Store.json('merken') as Map? ?? {}).entries) e.key as String: Map<String, dynamic>.from(e.value)};
    jf.onLoggedOut = () {
      jfOk = false;
      changed();
      Meldung.zeige('Bitte neu bei Jellyfin anmelden');
    };
    final c = Connectivity();
    try {
      _net = await c.checkConnectivity();
      c.onConnectivityChanged.listen((n) {
        final was = offline, before = _net.toSet();
        _net = n;
        changed();
        if (setEquals(before, n.toSet())) return;
        tv.networkChanged();
        if (was && !offline) refresh(force: true);
      }, onError: (Object e) => debugPrint('Netz: $e'));
    } catch (_) {}
  }

  static bool _due(DateTime t) => DateTime.now().difference(t) > const Duration(minutes: 5);

  Future<void> refresh({bool force = false}) => Future.wait([home(force: force), discover(force: force)]);

  Future<void> home({bool force = false}) async {
    if (!jf.loggedIn) {
      jfOk = false;
      changed();
      return;
    }
    if (offline || loadingHome || (!force && !_due(_homeAt))) return;
    loadingHome = true;
    changed();
    try {
      final r = await Future.wait([jf.continueWatching(), jf.nextUp(), jf.latest()]);
      resume = r[0].where((m) => m.position > Duration.zero).toList();
      final have = resume.map((m) => m.id).toSet();
      next = r[1].where((m) => !have.contains(m.id)).toList();
      latest = r[2];
      jfOk = true;
      _homeAt = DateTime.now();
    } catch (e) {
      debugPrint('Start: $e');
      jfOk = false;
    }
    loadingHome = false;
    changed();
  }

  /// Nach dem Ansehen nur die Reihen neu holen, die sich ändern.
  void watched() {
    _homeAt = DateTime(0);
    Timer(const Duration(seconds: 1), () => home(force: true));
  }

  Future<void> discover({bool force = false}) async {
    if (offline || loadingDisc || (!force && !_due(_discAt))) return;
    loadingDisc = true;
    changed();
    Future<List<Media>> safe(Future<List<Media>> f) => f.catchError((Object e) {
          debugPrint('Entdecken: $e');
          return <Media>[];
        });
    if (seerr.loggedIn) {
      srOk = await seerr.check();
      if (srOk!) {
        final r = await Future.wait([safe(seerr.trending()), safe(seerr.myRequests()), safe(seerr.popularMovies()), safe(seerr.popularSeries()), for (final s in services) safe(seerr.newOn(s))]);
        trending = r[0];
        requests = r[1];
        movies = r[2];
        series = r[3];
        onService = {for (final (i, s) in services.indexed) s.name: r[4 + i]};
      }
    } else {
      srOk = false;
      trending = requests = movies = series = [];
      onService = {};
    }
    if (jf.loggedIn) {
      try {
        final g = (await jf.genres()).take(8).toList(), l = await Future.wait(g.map((x) => safe(jf.byGenre(x))));
        genreRows = [for (final (i, n) in g.indexed) if (l[i].length > 2) (n, l[i])];
      } catch (e) {
        debugPrint('Genres: $e');
      }
    }
    _discAt = DateTime.now();
    loadingDisc = false;
    changed();
  }

  Future<void> loadRequests() async {
    if (!seerr.loggedIn) return;
    try {
      requests = await seerr.myRequests();
      changed();
    } catch (_) {}
  }

  static String keyOf(Media m) => '${m.isSeries ? 's' : 'f'}:${m.title.toLowerCase()}';
  List<Media> visible(List<Media> l) => hidden.isEmpty ? l : l.where((m) => !hidden.contains(keyOf(m))).toList();

  void hide(Media m) {
    hidden.add(keyOf(m));
    Store.prefs.setStringList('versteckt', hidden.toList());
    changed();
  }

  void unhideAll() {
    hidden.clear();
    Store.prefs.remove('versteckt');
    changed();
  }

  void searched(String q) {
    q = q.trim();
    if (q.length < 2) return;
    searches = [q, ...searches.where((s) => s.toLowerCase() != q.toLowerCase())].take(6).toList();
    Store.prefs.setStringList('suchen', searches);
  }

  bool isMarked(Media m) => m.isSeerr && !m.inLibrary ? marked.containsKey(m.id) : m.favorite;

  Future<void> mark(Media m, bool on) async {
    if (m.isSeerr && !m.inLibrary) {
      on ? marked[m.id] = {...m.toJson(), 'seerr': m.seerr} : marked.remove(m.id);
      Store.setJson('merken', marked);
      changed();
      try {
        await seerr.setWatchlist(m, on);
      } catch (_) {} // Merkliste gilt auch ohne Seerr
      return;
    }
    m.favorite = on;
    changed();
    try {
      await jf.setFavorite(m.jellyfinId ?? m.id, on);
    } catch (_) {
      m.favorite = !on;
      changed();
      rethrow;
    }
  }

  List<Media> get markedMissing => [
        for (final j in marked.values)
          Media(
            id: j['id'], type: j['type'], name: j['name'], year: j['year'], overview: j['overview'], rating: (j['rating'] as num?)?.toDouble(), runtime: Duration(milliseconds: j['runtime'] ?? 0),
            genres: List<String>.from(j['genres'] ?? []), image: j['image'], backdrop: j['backdrop'], tmdb: j['tmdb'], seerr: j['seerr'] ?? 1,
          ),
      ];

  Future<void> logout() async {
    await tvOff();
    await jf.logout(server: true);
    await seerr.logout();
    await Store.prefs.setBool('fertig', false);
    resume = next = latest = trending = requests = movies = series = [];
    genreRows = [];
    onService = {};
    jfOk = srOk = null;
    _homeAt = _discAt = DateTime(0);
    changed();
  }

  Future<void> tvOff() async {
    if (cast.active) await cast.stop();
  }

  /// Verständlicher Text zu einem Fehler.
  static String fehler(Object e) => switch (e) {
        TvError(code: 'keys_blocked') => 'Diese App lässt sich nur mit der Fernbedienung am Fernseher steuern',
        TvError(code: 'not_found') => 'Der Fernseher findet den Titel nicht',
        TvError(code: 'no_account') => 'Am Fernseher ist kein Konto angemeldet',
        TvError(code: 'closed') || TvError(code: 'failed') => 'Der Fernseher antwortet nicht',
        TvError(:final code) => 'Fernseher: $code',
        HttpError(code: 401) => 'Benutzer oder Passwort falsch',
        HttpError(code: 403) => 'Keine Berechtigung auf dem Server',
        HttpError(code: 409) => 'Schon angefragt',
        HttpError(:final code) => 'Der Server meldet Fehler $code',
        TimeoutException() || SocketException() || HandshakeException() => 'Der Server antwortet nicht',
        StateError(:final message) => message,
        _ => 'Das hat nicht geklappt',
      };
}
