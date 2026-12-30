import 'dart:async';

import 'jellyfin.dart';
import 'models.dart';
import 'net.dart';
import 'store.dart';

class StreamService {
  const StreamService(this.key, this.name, this.provider);
  final String key, name;
  final int provider;
}

/// Dieselben Anbieter-Nummern wie im Launcher (TMDB, Deutschland).
const services = [StreamService('netflix', 'Netflix', 8), StreamService('prime', 'Prime Video', 9), StreamService('disney', 'Disney+', 337)];

/// Anfragen und Trends über Seerr. Gespeichert wird nur das Sitzungs-Cookie, nie das Passwort.
class Seerr {
  String url = Store.prefs.getString('sr.url') ?? '';
  String? get _cookie => Store.secret('sr.cookie');
  int get userId => Store.prefs.getInt('sr.user') ?? -1;
  bool get loggedIn => url.isNotEmpty && _cookie != null && userId >= 0;

  Future<dynamic> _req(String path, {String method = 'GET', Object? body, bool login = false}) async {
    try {
      final r = await send(method, '$url/api/v1$path', headers: {if (_cookie != null && !login) 'Cookie': _cookie!}, body: body, timeout: const Duration(seconds: 25));
      // Die Sitzung erneuert sich bei jeder Antwort
      final c = r.cookies.where((c) => c.startsWith('connect.sid=')).firstOrNull?.split(';').first;
      if (c != null && c != _cookie) await Store.setSecret('sr.cookie', c);
      return r.json;
    } on HttpError catch (e) {
      // 403 kommt auch bei Kontingent oder fehlenden Rechten; nur ein gescheitertes Lesen heißt "Sitzung weg"
      if (!login && method == 'GET' && (e.code == 401 || e.code == 403)) await logout();
      rethrow;
    }
  }

  Future<void> probe(String address) async {
    final wanted = cleanUrl(address), before = url;
    for (final u in {wanted, if (!address.contains('://')) wanted.startsWith('https') ? wanted.replaceFirst('https', 'http') : wanted.replaceFirst('http', 'https')}) {
      try {
        final r = await send('GET', '$u/api/v1/status');
        if (r.json['version'] == null) throw const FormatException('kein Seerr');
        if (u != before) await logout();
        url = u;
        await Store.prefs.setString('sr.url', u);
        return;
      } catch (_) {}
    }
    throw const FormatException('nicht erreichbar');
  }

  Future<void> login(String user, String password) async {
    await Store.setSecret('sr.cookie', null);
    // Mit E-Mail ist es ein Konto von Seerr selbst
    await _finish(user.contains('@')
        ? await _req('/auth/local', method: 'POST', body: {'email': user, 'password': password}, login: true)
        : await _req('/auth/jellyfin', method: 'POST', body: {'username': user, 'password': password}, login: true));
  }

  /// Anmeldung ohne Passwort: Seerr startet Quick Connect, die App bestätigt den Code mit ihrem Jellyfin-Konto.
  Future<void> loginWith(Jellyfin jf) async {
    await Store.setSecret('sr.cookie', null);
    final j = await _req('/auth/jellyfin/quickconnect/initiate', method: 'POST', login: true);
    await jf.quickApprove(j['code']);
    for (var i = 0; i < 8; i++) {
      if ((await _req('/auth/jellyfin/quickconnect/check?secret=${enc(j['secret'])}', login: true))['authenticated'] == true) {
        return _finish(await _req('/auth/jellyfin/quickconnect/authenticate', method: 'POST', body: {'secret': j['secret']}, login: true));
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    throw TimeoutException('Quick Connect');
  }

  /// Sitzung vom Fernseher übernehmen.
  Future<void> adopt(String address, String cookie, int user) async {
    url = cleanUrl(address);
    await Store.prefs.setString('sr.url', url);
    await Store.setSecret('sr.cookie', cookie);
    await Store.prefs.setInt('sr.user', user);
  }

  Future<void> _finish(dynamic user) async {
    if (_cookie == null) throw const FormatException('keine Sitzung');
    await Store.prefs.setInt('sr.user', user['id']);
  }

  Future<void> logout() async {
    await Store.setSecret('sr.cookie', null);
    await Store.prefs.remove('sr.user');
  }

  Future<bool> check() async {
    try {
      await _req('/auth/me');
      return true;
    } catch (_) {
      return false;
    }
  }

  List<Media> _list(dynamic j, {String? type, String? service}) => [for (final o in j['results'] as List? ?? []) ?parse(o, type: type, service: service)];

  static String _ago(int days) => DateTime.now().subtract(Duration(days: days)).toIso8601String().substring(0, 10);

  Future<List<Media>> trending() async => _list(await _req('/discover/trending?page=1&language=de'));

  /// Beliebte Filme, die es fürs Heimkino gibt, wie auf Entdecken am Fernseher.
  Future<List<Media>> popularMovies() async => _list(
      await _req('/discover/movies?page=1&sortBy=popularity.desc&voteAverageGte=6&voteCountGte=100&primaryReleaseDateLte=${_ago(60)}&watchRegion=DE&watchProviders=2|3|10|35|130|8|9|337|30'.replaceAll('|', '%7C')),
      type: 'movie');
  Future<List<Media>> popularSeries() async => _list(await _req('/discover/tv?page=1&sortBy=popularity.desc&voteAverageGte=6.5&voteCountGte=100'), type: 'tv');

  Future<List<Media>> newOn(StreamService s) async {
    final q = 'page=1&watchRegion=DE&watchProviders=${s.provider}&sortBy=popularity.desc&voteAverageGte=6.5&voteCountGte=20';
    final r = await Future.wait([_req('/discover/movies?$q&primaryReleaseDateGte=${_ago(730)}'), _req('/discover/tv?$q&firstAirDateGte=${_ago(730)}')]);
    final m = _list(r[0], type: 'movie', service: s.key), t = _list(r[1], type: 'tv', service: s.key);
    return [for (var i = 0; i < m.length || i < t.length; i++) ...[if (i < m.length) m[i], if (i < t.length) t[i]]].take(20).toList();
  }

  Future<List<Media>> search(String q) async => _list(await _req('/search?query=${enc(q)}&page=1&language=de'));

  Future<Media?> detail(Media m) async {
    final tv = m.type == 'Series';
    final j = await _req('/${tv ? 'tv' : 'movie'}/${m.tmdb}?language=de');
    return parse(j, type: tv ? 'tv' : 'movie', service: m.service)?..requestStatus = m.requestStatus;
  }

  Future<List<Media>> similar(Media m) async => _list(await _req('/${m.type == 'Series' ? 'tv' : 'movie'}/${m.tmdb}/recommendations?page=1&language=de'), type: m.type == 'Series' ? 'tv' : 'movie');

  /// Eigene Anfragen, neueste zuerst.
  Future<List<Media>> myRequests({int limit = 20}) async {
    final a = (await _req('/request?take=$limit&skip=0&filter=all&sort=added&requestedBy=$userId'))['results'] as List? ?? [];
    final list = await Future.wait([
      for (final r in a)
        () async {
          try {
            final media = r['media'], type = media['mediaType'] ?? r['type'];
            final d = await _req('/$type/${media['tmdbId']}?language=de');
            d['mediaInfo'] ??= media;
            return parse(d, type: type)?..requestStatus = r['status'];
          } catch (_) {
            return null;
          }
        }(),
    ]);
    final seen = <String>{};
    return list.whereType<Media>().where((m) => seen.add(m.id)).toList();
  }

  Future<void> request(Media m, {List<int>? seasons, bool uhd = false}) => _req('/request', method: 'POST', body: {
        'mediaId': int.parse(m.tmdb!), 'mediaType': m.type == 'Series' ? 'tv' : 'movie',
        if (m.type == 'Series') 'seasons': seasons ?? 'all', if (uhd) 'is4k': true,
      });

  Future<void> setWatchlist(Media m, bool on) => on
      ? _req('/watchlist', method: 'POST', body: {'tmdbId': int.parse(m.tmdb!), 'mediaType': m.type == 'Series' ? 'tv' : 'movie', 'title': m.name})
      : _req('/watchlist/${m.tmdb}?mediaType=${m.type == 'Series' ? 'tv' : 'movie'}', method: 'DELETE');

  Media? parse(dynamic o, {String? type, String? service}) {
    final t = o['mediaType'] ?? type;
    if (t != 'movie' && t != 'tv') return null;
    final tv = t == 'tv', name = (o[tv ? 'name' : 'title'] ?? '') as String;
    if (name.isEmpty) return null;
    final info = o['mediaInfo'], date = (o[tv ? 'firstAirDate' : 'releaseDate'] ?? '') as String, back = o['backdropPath'] as String?, poster = o['posterPath'] as String?;
    String? img(String? p, String size) => p == null || p.isEmpty ? null : 'https://image.tmdb.org/t/p/$size$p';
    final have = {for (final s in info?['seasons'] as List? ?? []) s['seasonNumber'] as int: s['status'] as int};
    for (final r in info?['requests'] as List? ?? []) {
      for (final s in r['seasons'] as List? ?? []) {
        if ((have[s['seasonNumber']] ?? 1) < 2 && r['status'] != 3) have[s['seasonNumber'] as int] = 2;
      }
    }
    final jfId = info?['jellyfinMediaId'] as String?;
    return Media(
      id: 'seerr-$t-${o['id']}', type: tv ? 'Series' : 'Movie', name: name, year: date.length >= 4 ? int.tryParse(date.substring(0, 4)) : null,
      overview: (o['overview'] as String?)?.isEmpty == true ? null : o['overview'], runtime: Duration(minutes: tv ? 0 : o['runtime'] ?? 0),
      rating: (o['voteAverage'] as num?)?.toDouble(), genres: [for (final g in o['genres'] as List? ?? []) g['name'] as String],
      people: [for (final p in (o['credits']?['cast'] as List? ?? []).take(12)) Person(p['name'] ?? '', p['character'], img(p['profilePath'], 'w185'))],
      trailer: (o['relatedVideos'] as List? ?? []).where((v) => v['type'] == 'Trailer').firstOrNull?['url'],
      image: img(back, 'w780') ?? img(poster, 'w500'), backdrop: img(back, 'w1280') ?? img(poster, 'w780'), tmdb: '${o['id']}',
      seerr: info?['status'] ?? 1, jellyfinId: jfId?.isEmpty == true ? null : jfId, service: service,
      seasons: [for (final s in o['seasons'] as List? ?? []) if ((s['seasonNumber'] ?? 0) > 0) SeerrSeason(s['seasonNumber'], s['episodeCount'] ?? 0, have[s['seasonNumber']] ?? 1)],
    );
  }
}
