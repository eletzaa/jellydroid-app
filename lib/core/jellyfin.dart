import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'models.dart';
import 'net.dart';
import 'store.dart';

const appVersion = '0.1.0';

/// Jellyfin-Zugang: Anmeldung, Mediathek, Wiedergabe-Infos. Adresse und Token bleiben auf dem Gerät.
class Jellyfin {
  String url = Store.prefs.getString('jf.url') ?? '';
  String? get token => Store.secret('jf.token');
  String? get userId => Store.prefs.getString('jf.user');
  String get userName => Store.prefs.getString('jf.name') ?? '';
  bool get loggedIn => url.isNotEmpty && token != null && userId != null;

  /// Wird aufgerufen, wenn der Server das Token nicht mehr annimmt.
  void Function()? onLoggedOut;

  String get _device => Platform.isIOS ? 'iPhone' : Platform.isAndroid ? 'Android' : 'Jellydroid';

  String auth([String? t]) {
    final k = t ?? token;
    return 'MediaBrowser Client="Jellydroid", Device="$_device", DeviceId="${Store.deviceId}", Version="$appVersion"${k == null ? '' : ', Token="$k"'}';
  }

  Map<String, String> get headers => {'Authorization': auth()};

  Future<dynamic> _req(String path, {String method = 'GET', Object? body, String? base}) async {
    try {
      final r = await send(method, (base ?? url) + path, headers: {'Authorization': auth()}, body: body);
      return r.json;
    } on HttpError catch (e) {
      if (e.code == 401 && base == null && loggedIn) {
        await logout();
        onLoggedOut?.call();
      }
      rethrow;
    }
  }

  // ---------- Anmeldung ----------

  /// Prüft die Adresse und gibt den Namen des Servers zurück.
  Future<String> probe(String address) async {
    final u = cleanUrl(address);
    try {
      return await _probe(u);
    } catch (_) {
      // Ohne Angabe erst https, dann http versuchen
      if (address.contains('://')) rethrow;
      final other = u.startsWith('https') ? u.replaceFirst('https', 'http') : u.replaceFirst('http', 'https');
      return _probe(other);
    }
  }

  Future<String> _probe(String u) async {
    final j = await _req('/System/Info/Public', base: u);
    if (j is! Map || j['Id'] == null) throw const FormatException('kein Jellyfin');
    if (u != url) {
      await logout();
      url = u;
      await Store.prefs.setString('jf.url', u);
    }
    return j['ServerName'] ?? 'Jellyfin';
  }

  Future<(String code, String secret)> quickStart() async {
    final j = await _req('/QuickConnect/Initiate', method: 'POST');
    return (j['Code'] as String, j['Secret'] as String);
  }

  Future<bool> quickCheck(String secret) async => (await _req('/QuickConnect/Connect?secret=${enc(secret)}'))['Authenticated'] == true;

  Future<void> quickFinish(String secret) async => _signIn(await _req('/Users/AuthenticateWithQuickConnect', method: 'POST', body: {'Secret': secret}));

  Future<void> login(String user, String password) async =>
      _signIn(await _req('/Users/AuthenticateByName', method: 'POST', body: {'Username': user, 'Pw': password}));

  /// Bestätigt einen Quick-Connect-Code im Namen des angemeldeten Benutzers (für Seerr).
  Future<void> quickApprove(String code) => _req('/QuickConnect/Authorize?code=${enc(code)}&userId=$userId', method: 'POST');

  Future<void> _signIn(dynamic j) async {
    await Store.setSecret('jf.token', j['AccessToken']);
    await Store.prefs.setString('jf.user', j['User']['Id']);
    await Store.prefs.setString('jf.name', j['User']['Name'] ?? '');
  }

  Future<void> logout({bool server = false}) async {
    if (server && loggedIn) {
      try {
        await send('POST', '$url/Sessions/Logout', headers: headers, timeout: const Duration(seconds: 4));
      } catch (_) {}
    }
    await Store.setSecret('jf.token', null);
    await Store.prefs.remove('jf.user');
  }

  /// Weitere Profile des Servers, soweit sie öffentlich sind.
  Future<List<(String id, String name, bool password)>> publicUsers() async {
    final a = await _req('/Users/Public') as List;
    return [for (final u in a) (u['Id'] as String, u['Name'] as String, u['HasPassword'] == true)];
  }

  // ---------- Mediathek ----------

  static const _fields = 'Overview,Genres,ProviderIds,RemoteTrailers,People,ChildCount,RecursiveItemCount';
  static const _img = '&EnableImageTypes=Thumb,Backdrop,Primary&ImageTypeLimit=1';

  Future<List<Media>> _items(String path) async {
    final j = await _req(path);
    final a = (j is Map ? j['Items'] : j) as List? ?? [];
    return [for (final o in a) parse(o)];
  }

  /// Weiterschauen: angefangene Titel, danach nächste Folgen. Pro Serie nur die neueste Folge.
  Future<List<Media>> continueWatching() async {
    final r = await Future.wait([
      _items('/UserItems/Resume?userId=$userId&Limit=24&MediaTypes=Video&Fields=$_fields$_img').catchError((_) => _items('/Users/$userId/Items/Resume?Limit=24&MediaTypes=Video&Fields=$_fields$_img')),
      nextUp().catchError((_) => <Media>[]),
    ]);
    final resume = r[0].where((m) => m.runtime - m.position > const Duration(minutes: 1)).toList(), all = [...resume, ...r[1]];
    final newest = <String, Media>{};
    for (final m in all.where((m) => m.seriesId != null)) {
      final o = newest[m.seriesId!];
      if (o == null || (m.season ?? 0) * 10000 + (m.episode ?? 0) > (o.season ?? 0) * 10000 + (o.episode ?? 0)) newest[m.seriesId!] = m;
    }
    final seen = <String>{};
    return [for (final m in all) if (seen.add(m.seriesId ?? m.id)) m.seriesId == null ? m : newest[m.seriesId]!].take(20).toList();
  }

  Future<List<Media>> nextUp() => _items('/Shows/NextUp?UserId=$userId&Limit=24&Fields=$_fields$_img&EnableResumable=false');

  Future<List<Media>> latest({int limit = 20}) =>
      _items('/Users/$userId/Items?IncludeItemTypes=Movie,Series&Recursive=true&SortBy=DateCreated&SortOrder=Descending&Limit=$limit&Fields=$_fields$_img');

  /// Zuletzt hinzugefügte Folgen, für Mitteilungen.
  Future<List<Media>> latestEpisodes() => _items('/Users/$userId/Items?IncludeItemTypes=Episode&Recursive=true&SortBy=DateCreated&SortOrder=Descending&Limit=40&IsMissing=false');

  static const sorts = ['SortName&SortOrder=Ascending', 'DateCreated,SortName&SortOrder=Descending', 'CommunityRating,SortName&SortOrder=Descending'];

  Future<(List<Media>, int)> library(String type, {int sort = 0, bool unseen = false, bool favorites = false, int start = 0, int limit = 60, String? parent}) async {
    final j = await _req('/Users/$userId/Items?${parent == null ? '' : 'ParentId=$parent&'}IncludeItemTypes=$type&Recursive=true&SortBy=${sorts[sort]}'
        '${unseen ? '&IsPlayed=false' : ''}${favorites ? '&IsFavorite=true' : ''}&StartIndex=$start&Limit=$limit&Fields=$_fields$_img');
    return ([for (final o in j['Items'] as List) parse(o)], j['TotalRecordCount'] as int? ?? 0);
  }

  Future<List<Media>> boxItems(String id) => _items('/Users/$userId/Items?ParentId=$id&SortBy=PremiereDate,SortName&Fields=$_fields$_img');

  Future<List<Media>> byGenre(String g) =>
      _items('/Users/$userId/Items?Genres=${enc(g)}&IncludeItemTypes=Movie,Series&Recursive=true&SortBy=CommunityRating,SortName&SortOrder=Descending&Limit=24&Fields=$_fields$_img');

  Future<List<String>> genres() async {
    final j = await _req('/Genres?UserId=$userId&IncludeItemTypes=Movie,Series&Recursive=true&Fields=ItemCounts');
    final a = [for (final o in j['Items'] as List) (o['Name'] as String, (o['MovieCount'] ?? 0) + (o['SeriesCount'] ?? 0) as int)];
    a.sort((x, y) => y.$2.compareTo(x.$2));
    return [for (final g in a) if (g.$1.isNotEmpty) g.$1];
  }

  Future<List<Media>> search(String q) async {
    final byName = _items('/Users/$userId/Items?searchTerm=${enc(q)}&IncludeItemTypes=Movie,Series&Recursive=true&Limit=30&Fields=$_fields$_img');
    final byPerson = _items('/Users/$userId/Items?Person=${enc(q)}&IncludeItemTypes=Movie,Series&Recursive=true&Limit=30&Fields=$_fields$_img').catchError((_) => <Media>[]);
    final byGenre = _items('/Users/$userId/Items?Genres=${enc(q)}&IncludeItemTypes=Movie,Series&Recursive=true&Limit=30&Fields=$_fields$_img').catchError((_) => <Media>[]);
    final seen = <String>{};
    return [for (final l in await Future.wait([byName, byPerson, byGenre])) ...l].where((m) => seen.add(m.id)).toList();
  }

  Future<Media> item(String id) async => parse(await _req('/Users/$userId/Items/$id'));

  Future<dynamic> raw(String id) => _req('/Users/$userId/Items/$id?Fields=Trickplay,MediaSources,Chapters');

  Future<List<Media>> similar(String id) => _items('/Items/$id/Similar?UserId=$userId&Limit=12&Fields=$_fields$_img');

  Future<List<Media>> episodes(String seriesId) async =>
      (await _items('/Shows/$seriesId/Episodes?UserId=$userId&Fields=Overview&IsMissing=false$_img')).where((e) => (e.season ?? 0) > 0 || true).toList();

  /// Dateien aller Folgen einer Serie, für die Größe beim Laden.
  Future<Map<String, Source>> sources(String seriesId) async {
    final j = await _req('/Shows/$seriesId/Episodes?UserId=$userId&Fields=MediaSources&IsMissing=false');
    return {
      for (final o in j['Items'] as List)
        if ((o['MediaSources'] as List? ?? []).firstOrNull case final s?) o['Id'] as String: parseSource(o['Id'], s),
    };
  }

  /// Bei einer Serie die Folge, mit der es weitergeht.
  Future<Media> playable(Media m) async {
    final id = m.isSeerr ? m.jellyfinId! : m.id;
    if (m.type != 'Series') return m.isSeerr ? item(id) : m;
    final next = await _items('/Shows/NextUp?UserId=$userId&SeriesId=$id&Limit=1&EnableResumable=true&Fields=$_fields$_img');
    if (next.isNotEmpty) return next.first;
    final e = (await episodes(id)).where((e) => (e.season ?? 0) > 0);
    if (e.isEmpty) throw StateError('Keine Folgen gefunden');
    return e.first;
  }

  Future<void> setPlayed(String id, bool on) => _req('/Users/$userId/PlayedItems/$id', method: on ? 'POST' : 'DELETE');
  Future<void> setFavorite(String id, bool on) => _req('/Users/$userId/FavoriteItems/$id', method: on ? 'POST' : 'DELETE');

  String image(String id, String type, {int width = 720}) => '$url/Items/$id/Images/$type?maxWidth=$width&quality=85';

  Media parse(dynamic o) {
    final id = o['Id'] as String, type = o['Type'] as String? ?? '', tags = o['ImageTags'] as Map? ?? {};
    final back = o['BackdropImageTags'] as List? ?? [];
    final ep = type == 'Episode', series = o['SeriesId'] as String?;
    final backdrop = back.isNotEmpty
        ? image(id, 'Backdrop', width: 1280)
        : o['ParentBackdropItemId'] != null
            ? image(o['ParentBackdropItemId'], 'Backdrop', width: 1280)
            : null;
    final thumb = ep && tags.containsKey('Primary')
        ? image(id, 'Primary', width: 560)
        : tags.containsKey('Thumb')
            ? image(id, 'Thumb', width: 560)
            : backdrop?.replaceFirst('maxWidth=1280', 'maxWidth=560') ??
                (o['ParentThumbItemId'] != null ? image(o['ParentThumbItemId'], 'Thumb', width: 560) : tags.containsKey('Primary') ? image(id, 'Primary', width: 560) : null);
    final ud = o['UserData'] as Map? ?? {}, ids = o['ProviderIds'] as Map? ?? {}, trailers = o['RemoteTrailers'] as List? ?? [];
    final fsk = o['OfficialRating'] as String?;
    return Media(
      id: id, type: type, name: o['Name'] ?? '', seriesName: o['SeriesName'], seriesId: series, seasonId: o['SeasonId'],
      season: o['ParentIndexNumber'], episode: o['IndexNumber'], year: o['ProductionYear'], overview: o['Overview'],
      runtime: Duration(microseconds: ((o['RunTimeTicks'] ?? 0) as int) ~/ 10), position: Duration(microseconds: ((ud['PlaybackPositionTicks'] ?? 0) as int) ~/ 10),
      played: ud['Played'] == true, favorite: ud['IsFavorite'] == true, rating: (o['CommunityRating'] as num?)?.toDouble(),
      fsk: fsk == null || fsk.isEmpty ? null : fsk.replaceFirstMapped(RegExp(r'^(DE-|de/|de-)?(FSK[ -]?)?(\d+)$', caseSensitive: false), (m) => 'FSK ${m[3]}'),
      genres: List<String>.from(o['Genres'] ?? []),
      people: [
        for (final p in o['People'] as List? ?? [])
          if (p['Type'] == 'Actor') Person(p['Name'] ?? '', p['Role'], p['PrimaryImageTag'] == null ? null : image(p['Id'], 'Primary', width: 200)),
      ].take(12).toList(),
      trailer: trailers.isEmpty ? null : trailers.first['Url'],
      image: thumb ?? backdrop, backdrop: backdrop ?? thumb, tmdb: ids['Tmdb'], childCount: o['ChildCount'],
    );
  }

  // ---------- Wiedergabe ----------

  /// Fragt Jellyfin, wie gestreamt wird. [bitrate] null = Original.
  /// Bild-Untertitel lassen sich nicht als Text laden und werden vom Server eingebrannt.
  Future<Source> playback(String id, Map<String, dynamic> profile, {int? bitrate, int? audio, int? burnSub, Duration start = Duration.zero}) async {
    final j = await _req('/Items/$id/PlaybackInfo?userId=$userId', method: 'POST', body: {
      'UserId': userId, 'DeviceProfile': profile, 'MaxStreamingBitrate': bitrate ?? 200000000,
      'EnableDirectPlay': bitrate == null && burnSub == null, 'EnableDirectStream': bitrate == null, 'EnableTranscoding': true,
      'AllowVideoStreamCopy': bitrate == null, 'AllowAudioStreamCopy': true, 'AutoOpenLiveStream': true,
      'AudioStreamIndex': ?audio, 'SubtitleStreamIndex': burnSub ?? -1,
    });
    final list = j['MediaSources'] as List? ?? [];
    if (list.isEmpty) {
      throw StateError(switch (j['ErrorCode']) { 'NotAllowed' => 'Wiedergabe auf dem Server nicht erlaubt', 'RateLimitExceeded' => 'Server ausgelastet', _ => 'Titel nicht abspielbar' });
    }
    return parseSource(id, list.first, session: j['PlaySessionId'], allowDirect: bitrate == null && burnSub == null);
  }

  Source parseSource(String id, dynamic ms, {String? session, bool allowDirect = true}) {
    final direct = allowDirect && ms['SupportsDirectPlay'] == true, trans = ms['TranscodingUrl'] as String?;
    if (!direct && trans == null && session != null) throw StateError('Titel nicht abspielbar');
    final streams = ms['MediaStreams'] as List? ?? [], v = streams.where((s) => s['Type'] == 'Video').firstOrNull;
    List<Track> tracks(String t) => [for (final s in streams) if (s['Type'] == t) _track(s)];
    return Source(
      id: ms['Id'], session: session, direct: direct, hls: !direct,
      url: direct || trans == null
          ? '$url/Videos/$id/stream?static=true&mediaSourceId=${ms['Id']}&deviceId=${Store.deviceId}${session == null ? '' : '&playSessionId=$session'}&ApiKey=$token'
          : '$url$trans',
      container: (ms['Container'] as String? ?? '').toUpperCase(), size: ms['Size'] ?? 0, bitrate: ms['Bitrate'] ?? 0,
      width: v?['Width'] ?? 0, height: v?['Height'] ?? 0, video: (v?['Codec'] as String? ?? '').toUpperCase(), range: _range(v?['VideoRangeType'] as String?),
      audio: tracks('Audio'), subs: tracks('Subtitle'), defaultAudio: ms['DefaultAudioStreamIndex'] ?? -1, defaultSub: ms['DefaultSubtitleStreamIndex'] ?? -1,
    );
  }

  static String? _range(String? r) => r == null
      ? null
      : r.startsWith('DOVI')
          ? 'Dolby Vision'
          : switch (r) { 'HDR10Plus' => 'HDR10+', 'HDR10' => 'HDR10', 'HLG' => 'HLG', _ => null };

  static const _langs = {'ger': 'Deutsch', 'deu': 'Deutsch', 'de': 'Deutsch', 'eng': 'Englisch', 'en': 'Englisch', 'fre': 'Französisch', 'fra': 'Französisch', 'spa': 'Spanisch', 'ita': 'Italienisch', 'jpn': 'Japanisch', 'tur': 'Türkisch', 'pol': 'Polnisch', 'rus': 'Russisch', 'dut': 'Niederländisch', 'nld': 'Niederländisch', 'swe': 'Schwedisch', 'dan': 'Dänisch', 'nor': 'Norwegisch', 'por': 'Portugiesisch', 'kor': 'Koreanisch', 'chi': 'Chinesisch', 'zho': 'Chinesisch'};

  Track _track(dynamic s) {
    final lang = s['Language'] as String?, codec = (s['Codec'] as String? ?? '').toLowerCase(), title = s['Title'] as String? ?? '';
    final name = _langs[lang] ?? (title.isNotEmpty ? title : s['DisplayTitle'] ?? lang ?? 'Spur ${s['Index']}');
    final ch = s['Channels'] as int? ?? 0, all = '$title ${s['Profile'] ?? ''} ${s['DisplayTitle'] ?? ''}';
    String label;
    if (s['Type'] == 'Audio') {
      final fmt = all.contains('Atmos') ? 'Dolby Atmos' : switch (codec) { 'truehd' => 'Dolby TrueHD', 'eac3' => 'Dolby Digital+', 'ac3' => 'Dolby Digital', 'dts' => 'DTS', _ => codec.toUpperCase() };
      final chs = switch (ch) { 1 => 'Mono', 2 => 'Stereo', 6 => '5.1', 8 => '7.1', 0 => null, _ => '$ch Kanäle' };
      label = [name, '$fmt${chs == null ? '' : ' $chs'}'].join(' · ');
    } else {
      final sdh = s['IsHearingImpaired'] == true || title.toUpperCase().contains('SDH');
      label = [name, if (s['IsForced'] == true) 'erzwungen', if (sdh) 'für Hörgeschädigte'].join(' · ');
    }
    return Track(index: s['Index'], label: label, codec: codec, language: lang, channels: ch, isDefault: s['IsDefault'] == true, forced: s['IsForced'] == true, external: s['IsExternal'] == true);
  }

  String subtitleUrl(String id, String source, int index, [String ext = 'srt']) => '$url/Videos/$id/$source/Subtitles/$index/0/Stream.$ext?ApiKey=$token';

  Future<String> subtitle(String id, String source, int index) async => (await send('GET', subtitleUrl(id, source, index), headers: headers, timeout: const Duration(seconds: 60))).body;

  Trickplay? trickplay(dynamic raw) {
    final t = raw['Trickplay'] as Map?;
    if (t == null || t.isEmpty) return null;
    final by = t.values.first as Map, w = by.keys.map((k) => int.parse(k)).toList()..sort();
    if (w.isEmpty) return null;
    final i = by['${w.firstWhere((x) => x >= 300, orElse: () => w.last)}'];
    return Trickplay(i['Width'], i['Height'], i['TileWidth'], i['TileHeight'], i['ThumbnailCount'], Duration(milliseconds: i['Interval']));
  }

  String trickplayTile(String id, Trickplay t, int n) => '$url/Videos/$id/Trickplay/${t.width}/$n.jpg?ApiKey=$token';

  Future<(Segment?, Segment?)> segments(String id) async {
    try {
      final a = (await _req('/MediaSegments/$id?includeSegmentTypes=Intro&includeSegmentTypes=Outro'))['Items'] as List;
      Segment? seg(String t) {
        final o = a.where((x) => x['Type'] == t).firstOrNull;
        return o == null ? null : Segment(Duration(microseconds: o['StartTicks'] ~/ 10), Duration(microseconds: o['EndTicks'] ~/ 10));
      }

      return (seg('Intro'), seg('Outro'));
    } catch (_) {
      return (null, null);
    }
  }

  /// [event]: '' = gestartet, '/Progress', '/Stopped'
  Future<void> report(String event, String id, Source s, Duration pos, {bool paused = false, int? audio, int? sub}) => _req('/Sessions/Playing$event', method: 'POST', body: {
        'ItemId': id, 'MediaSourceId': s.id, 'PositionTicks': pos.inMicroseconds * 10, 'IsPaused': paused, 'CanSeek': true,
        'PlayMethod': s.direct ? 'DirectPlay' : 'Transcode', 'PlaySessionId': ?s.session, 'AudioStreamIndex': ?audio, 'SubtitleStreamIndex': ?sub,
      });

  /// Beendet eine laufende Umwandlung auf dem Server.
  Future<void> stopTranscode(Source s) async {
    if (s.direct || s.session == null) return;
    try {
      await _req('/Videos/ActiveEncodings?deviceId=${Store.deviceId}&playSessionId=${s.session}', method: 'DELETE');
    } catch (_) {}
  }

  /// Merkt eine Stelle ohne laufende Sitzung, z. B. nach dem Ansehen eines Downloads ohne Internet.
  Future<void> savePosition(String id, Duration pos, Duration total) async {
    if (total > Duration.zero && pos.inSeconds > total.inSeconds * .9) return setPlayed(id, true);
    await _req('/UserItems/$id/UserData?userId=$userId', method: 'POST', body: {'PlaybackPositionTicks': pos.inMicroseconds * 10, 'LastPlayedDate': DateTime.now().toUtc().toIso8601String()});
  }

  /// Server im Heimnetz (Jellyfin antwortet auf eine Rundfrage). Auf dem iPhone ist das Apps nicht erlaubt.
  static Future<List<(String name, String address)>> discover() async {
    if (Platform.isIOS) return [];
    final out = <String, (String, String)>{};
    try {
      final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      s.broadcastEnabled = true;
      s.listen((e) {
        final d = s.receive();
        if (d == null) return;
        try {
          final j = jsonDecode(utf8.decode(d.data));
          out[j['Id']] = (j['Name'], j['Address']);
        } catch (_) {}
      });
      s.send(utf8.encode('Who is JellyfinServer?'), InternetAddress('255.255.255.255'), 7359);
      await Future<void>.delayed(const Duration(seconds: 2));
      s.close();
    } catch (_) {}
    return out.values.toList();
  }
}
