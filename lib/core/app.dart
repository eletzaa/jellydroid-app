import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../ui/components.dart' show Notice;
import 'cast.dart';
import 'jellyfin.dart';
import 'models.dart';
import 'net.dart';
import 'seerr.dart';
import 'store.dart';
import 'tv.dart';

/// App settings. The order of the lists is the stored value.
class Preferences {
  static const qualities = ['Original', '1080p · 10 Mbit/s', '720p · 4 Mbit/s', '480p · 2 Mbit/s'];
  static const bitrates = <int?>[null, 10000000, 4000000, 2000000];
  static const downloadQualities = ['Original', '1080p', '720p'];
  static const audioLanguages = ['Deutsch', 'Englisch', 'Original'];
  static const subtitleModes = ['Aus', 'Erzwungene', 'Deutsch', 'Englisch'];
  static const sortings = ['Titel A bis Z', 'Neueste zuerst', 'Beste Bewertung'];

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

/// State of the app: accounts, lists for the pages, network and playback target.
class App extends ChangeNotifier {
  final jf = Jellyfin();
  final seerr = Seerr();
  final prefs = Preferences();

  bool get ready => Store.prefs.getBool('setup_done') ?? false;
  Future<void> finish() async {
    await Store.prefs.setBool('setup_done', true);
    changed();
    refresh();
  }

  void changed() => notifyListeners();

  /// Which device "play" starts on: phone, tv or the name of a Chromecast.
  String target = 'phone';

  List<ConnectivityResult> _net = [ConnectivityResult.wifi];
  bool get offline => _net.every((n) => n == ConnectivityResult.none);
  bool get wifi => _net.any((n) => n == ConnectivityResult.wifi || n == ConnectivityResult.ethernet || n == ConnectivityResult.other);

  /// Jellyfin: null = not asked yet.
  bool? jfOk;
  bool? seerrOk;

  List<Media> resume = [], next = [], latest = [], trending = [], requests = [], movies = [], series = [];
  Map<String, List<Media>> onService = {};
  List<(String, List<Media>)> genreRows = [];
  bool loadingHome = false, loadingDisc = false;
  DateTime _homeAt = DateTime(0), _discAt = DateTime(0);

  Set<String> hidden = {};
  List<String> searches = [];

  /// Watchlist for titles that are still missing. Titles in the library are favourites in Jellyfin.
  Map<String, Map<String, dynamic>> marked = {};

  Future<void> init() async {
    hidden = (Store.prefs.getStringList('hidden') ?? []).toSet();
    searches = Store.prefs.getStringList('searches') ?? [];
    marked = {for (final e in (Store.json('marked') as Map? ?? {}).entries) e.key as String: Map<String, dynamic>.from(e.value)};
    jf.onLoggedOut = () {
      jfOk = false;
      changed();
      Notice.show('Bitte neu bei Jellyfin anmelden');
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
      }, onError: (Object e) => debugPrint('Network: $e'));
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

  /// After watching, reload only the rows that change.
  void watched() {
    _homeAt = DateTime(0);
    Timer(const Duration(seconds: 1), () => home(force: true));
  }

  Future<void> discover({bool force = false}) async {
    if (offline || loadingDisc || (!force && !_due(_discAt))) return;
    loadingDisc = true;
    changed();
    Future<List<Media>> safe(Future<List<Media>> f) => f.catchError((Object e) {
          debugPrint('Discover: $e');
          return <Media>[];
        });
    if (seerr.loggedIn) {
      seerrOk = await seerr.check();
      if (seerrOk!) {
        final r = await Future.wait([safe(seerr.trending()), safe(seerr.myRequests()), safe(seerr.popularMovies()), safe(seerr.popularSeries()), for (final s in services) safe(seerr.newOn(s))]);
        trending = r[0];
        requests = r[1];
        movies = r[2];
        series = r[3];
        onService = {for (final (i, s) in services.indexed) s.name: r[4 + i]};
      }
    } else {
      seerrOk = false;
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

  void unhideAll() {
    hidden.clear();
    Store.prefs.remove('hidden');
    changed();
  }

  void searched(String q) {
    q = q.trim();
    if (q.length < 2) return;
    searches = [q, ...searches.where((s) => s.toLowerCase() != q.toLowerCase())].take(6).toList();
    Store.prefs.setStringList('searches', searches);
  }

  bool isMarked(Media m) => m.isSeerr && !m.inLibrary ? marked.containsKey(m.id) : m.favorite;

  Future<void> mark(Media m, bool on) async {
    if (m.isSeerr && !m.inLibrary) {
      on ? marked[m.id] = {...m.toJson(), 'seerr': m.seerr} : marked.remove(m.id);
      Store.setJson('marked', marked);
      changed();
      try {
        await seerr.setWatchlist(m, on);
      } catch (_) {} // The watchlist works without Seerr too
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
    await Store.prefs.setBool('setup_done', false);
    resume = next = latest = trending = requests = movies = series = [];
    genreRows = [];
    onService = {};
    jfOk = seerrOk = null;
    _homeAt = _discAt = DateTime(0);
    changed();
  }

  Future<void> tvOff() async {
    if (cast.active) await cast.stop();
  }

  /// Readable text for an error.
  static String errorText(Object e) => switch (e) {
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
