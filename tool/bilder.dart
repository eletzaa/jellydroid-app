// Führt die App mit erfundenen Titeln vor, für die Bilder im README (bilder.yml).
// Jede Szene meldet ihren Namen in Documents/szene.txt und wartet, bis tool/bilder.py fotografiert und die Datei löscht.
// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';
import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:jellydroid/core/app.dart';
import 'package:jellydroid/core/downloads.dart';
import 'package:jellydroid/core/models.dart';
import 'package:jellydroid/core/store.dart';
import 'package:jellydroid/core/tv.dart';
import 'package:jellydroid/pages/abspielen.dart';
import 'package:jellydroid/pages/anfragen.dart';
import 'package:jellydroid/pages/entdecken.dart';
import 'package:jellydroid/pages/fernseher.dart';
import 'package:jellydroid/pages/shell.dart';
import 'package:jellydroid/pages/wege.dart';
import 'package:jellydroid/player/native.dart';
import 'package:jellydroid/player/play.dart';
import 'package:jellydroid/ui/bausteine.dart';
import 'package:jellydroid/ui/kacheln.dart';
import 'package:path_provider/path_provider.dart';

/// Testfilm vom Mac, siehe bilder.yml.
const _film = 'http://127.0.0.1:9123/film.mp4';

int _ticks(num min) => (min * 60 * 1e7).round();

Map<String, dynamic> _titel(String name, String bild, int jahr, String genre, double note, {int min = 0, int fsk = 12, double gesehen = 0, String text = '', List<String> leute = const []}) => {
      'Id': bild, 'Type': min > 0 ? 'Movie' : 'Series', 'Name': name, 'ProductionYear': jahr, 'Genres': [genre], 'CommunityRating': note, 'OfficialRating': 'DE-$fsk', 'Overview': text, 'RunTimeTicks': _ticks(min), 'ChildCount': min > 0 ? null : 2,
      'BackdropImageTags': ['1'], 'People': [for (final p in leute) {'Type': 'Actor', 'Name': p, 'Id': p}], 'RemoteTrailers': [{'Url': 'https://example.org'}], 'UserData': {'PlaybackPositionTicks': _ticks(min * gesehen)},
    };

final _titelliste = [
  _titel('Der Leuchtturm', 'meer', 2023, 'Drama', 7.4, min: 118, gesehen: .65, text: 'Ein Winter allein auf der Insel: Der neue Wärter merkt bald, dass das Licht nicht nur Schiffe lenkt.', leute: ['Hanno Albers', 'Greta Sommer']),
  _titel('Gipfelsturm', 'berge', 2021, 'Abenteuer', 7.1, min: 97),
  _titel('Mord am Kanal', 'stadt', 2025, 'Krimi', 7.6),
  _titel('Neonstadt', 'neon', 2024, 'Science-Fiction', 8.0),
  _titel('Nordlicht', 'polarlicht', 2024, 'Krimi', 8.1, text: 'Während über dem Fjord die Polarnacht beginnt, findet Ida im alten Funkhaus eine Nachricht, die zwanzig Jahre zu spät angekommen ist.', leute: ['Ida Lund', 'Jonas Berg', 'Mara Holm', 'Erik Dahl']),
  _titel('Sternenstaub', 'weltall', 2025, 'Science-Fiction', 7.9, min: 131),
  _titel('Stille Wasser', 'see', 2025, 'Krimi', 7.2, min: 104),
  _titel('Wüstenwind', 'wueste', 2022, 'Abenteuer', 6.9, min: 112),
];
Map<String, dynamic> _von(String bild) => _titelliste.firstWhere((t) => t['Id'] == bild);

const _namen = ['Funkstille', 'Das Eis', 'Zeichen', 'Unter dem Fjord', 'Die lange Nacht', 'Nordwind'];
final _folgen = [
  for (final s in [1, 2])
    for (final (i, n) in _namen.indexed)
      {
        'Id': 'f$s${i + 1}', 'Type': 'Episode', 'Name': n, 'SeriesName': 'Nordlicht', 'SeriesId': 'polarlicht', 'ParentIndexNumber': s, 'IndexNumber': i + 1, 'RunTimeTicks': _ticks(52), 'ParentBackdropItemId': 'polarlicht',
        'ImageTags': {'Primary': '1'}, 'UserData': {'Played': s == 1 || i < 4, 'PlaybackPositionTicks': s == 2 && i == 4 ? _ticks(22) : 0},
      },
];
const _folgenbild = ['neon', 'schnee', 'stadt', 'see', 'polarlicht', 'berge'];

const _quelle = {
  'MediaSources': [
    {
      'Id': 'q', 'Container': 'mp4', 'Bitrate': 12000000, 'Size': 4700000000, 'SupportsDirectPlay': true, 'DefaultAudioStreamIndex': 1,
      'MediaStreams': [
        {'Type': 'Video', 'Index': 0, 'Codec': 'hevc', 'Width': 3840, 'Height': 2160, 'VideoRangeType': 'DOVI'},
        {'Type': 'Audio', 'Index': 1, 'Codec': 'eac3', 'Language': 'ger', 'Channels': 6, 'Title': 'Dolby Atmos'},
        {'Type': 'Subtitle', 'Index': 2, 'Codec': 'subrip', 'Language': 'ger'},
      ],
    }
  ],
};

/// Titel aus Seerr, die in der Mediathek fehlen. Das Bild heißt wie die Datei.
Map<String, dynamic> _fehlt(int id, String name, String bild, int jahr, String genre, {bool serie = false, int status = 1}) => {
      'id': id, 'mediaType': serie ? 'tv' : 'movie', serie ? 'name' : 'title': name, serie ? 'firstAirDate' : 'releaseDate': '$jahr-10-01', 'backdropPath': '/$bild.jpg', 'voteAverage': 8.2, 'genres': [{'name': genre}],
      'overview': 'Eine Familie, ein Weingut und der Herbst, in dem alles verkauft werden soll.', 'mediaInfo': {'status': status},
      if (serie) 'seasons': [{'seasonNumber': 1, 'episodeCount': 8}, {'seasonNumber': 2, 'episodeCount': 6}],
    };
final _herbst = _fehlt(1, 'Herbstlaub', 'herbst', 2024, 'Drama', serie: true), _wald = _fehlt(2, 'Waldgeister', 'wald', 2025, 'Fantasy');
Media _anfrage(Map<String, dynamic> j, int stand) => app.seerr.parse(j)!..requestStatus = stand;

/// Jellyfin und Seerr mit den Titeln von oben.
Future<int> _server() async {
  final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  s.listen((r) async {
    final p = r.uri.path, q = r.uri.queryParameters;
    Object? j;
    if (RegExp(r'^/Items/(\w+)/Images/').firstMatch(p)?[1] case final String id) {
      final bild = id.startsWith('f') ? _folgenbild[int.parse(id[2]) - 1] : id;
      r.response.headers.contentType = ContentType('image', 'jpeg');
      r.response.add((await rootBundle.load('assets/bilder/$bild.jpg')).buffer.asUint8List());
      await r.response.close();
      return;
    } else if (p.startsWith('/Videos/')) {
      await r.response.redirect(Uri.parse(_film));
      return;
    } else if (p == '/api/v1/search') {
      j = {'results': [_herbst, _wald]};
    } else if (p == '/api/v1/tv/1') {
      j = _herbst;
    } else if (p.contains('/PlaybackInfo')) {
      j = _quelle;
    } else if (p.endsWith('/Episodes')) {
      j = {'Items': _folgen};
    } else if (p.endsWith('/Similar')) {
      j = {'Items': [_von('neon'), _von('see'), _von('stadt')]};
    } else if (p == '/Genres') {
      j = {'Items': [for (final g in ['Krimi', 'Drama', 'Science-Fiction', 'Abenteuer']) {'Name': g, 'MovieCount': 2}]};
    } else if (p.endsWith('/Items')) {
      final t = q['IncludeItemTypes']!.split(','), l = q['Person'] != null || q['Genres'] != null
          ? const []
          : [for (final x in _titelliste) if (t.contains(x['Type']) && '${x['Name']}'.toLowerCase().contains((q['searchTerm'] ?? '').toLowerCase())) x];
      j = {'Items': l, 'TotalRecordCount': l.length};
    } else if (RegExp(r'^/Users/lena/Items/(\w+)$').firstMatch(p)?[1] case final String id) {
      j = {...(id.startsWith('f') ? _folgen.firstWhere((f) => f['Id'] == id) : _von(id)), ..._quelle};
    }
    r.response.statusCode = j == null ? 404 : 200;
    r.response.headers.contentType = ContentType.json;
    r.response.write(jsonEncode(j));
    await r.response.close();
  });
  return s.port;
}

late final File _datei;

Future<void> _bild(String name, {int warten = 1600}) async {
  await Future<void>.delayed(Duration(milliseconds: warten));
  _datei.writeAsStringSync(name, flush: true);
  while (_datei.existsSync()) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

Future<void> _vorfuehren() async {
  BuildContext oben() => innen.currentState!.overlay!.context;
  final folge = app.jf.parse(_folgen[10]);
  await _bild('start', warten: 4000);
  zuReiter(1);
  await _bild('entdecken');
  seite(const SucheSeite(q: 'st')).ignore();
  await _bild('suche', warten: 2500);
  zuReiter(0);
  zeigeDetail(folge);
  await _bild('detail', warten: 3000);
  zeigeDetail(app.jf.parse(_von('polarlicht')));
  await _bild('serie', warten: 3000);
  serienLadeBlatt(oben(), app.jf.parse(_von('polarlicht')), [for (final f in _folgen) app.jf.parse(f)], folge).ignore();
  await _bild('serie-laden', warten: 2500);
  zuReiter(1);
  zeigeDetail(app.seerr.parse(_herbst)!);
  await _bild('fehlt', warten: 2500);
  anfrageBlatt(oben(), app.seerr.parse(_herbst)!).ignore();
  await _bild('anfragen', warten: 2000);
  zuReiter(1);
  seite(const AnfragenSeite()).ignore();
  await _bild('deine-anfragen', warten: 2000);
  zuReiter(2);
  await _bild('mediathek', warten: 2500);
  mediathekTeil.value = 4;
  await _bild('downloads');
  zuReiter(0);
  geraeteBlatt(oben()).ignore();
  await _bild('abspielen-auf', warten: 2000);
  zuReiter(3);
  await _bild('fernseher');
  tv.player = TvPlayer({
    'itemId': 'meer', 'title': 'Der Leuchtturm', 'line': '2023 · 118 Min · Drama', 'type': 'Movie', 'dur': 118 * 60000, 'pos': 76 * 60000, 'playing': true, 'qualities': ['Original · 1080p · 12 Mbit/s'],
    'audios': [{'i': 1, 'label': 'Deutsch - Dolby Digital+ - 5.1'}], 'audio': 1, 'subs': [{'i': 2, 'label': 'Deutsch'}], 'sub': -1,
  });
  app.changed();
  oeffneLaeuft();
  await _bild('laeuft', warten: 2500);
  zuReiter(0);
  tv.player = null;
  play.start(folge).ignore();
  await Future<void>.delayed(const Duration(seconds: 6));
  while (play.loading) {
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
  oeffnePlayer();
  // Beim Abspielen blendet sich die Bedienung nach 5 Sekunden aus
  await play.toggle();
  await _bild('player', warten: 3000);
  await play.stop();
  await _bild('ende');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Native.ladeGlas();
  await Store.init();
  _datei = File('${(await getApplicationDocumentsDirectory()).path}/szene.txt');
  if (_datei.existsSync()) _datei.deleteSync();
  for (final b in ['herbst', 'wald', 'canyon', 'schnee']) {
    for (final g in ['w780', 'w1280']) {
      await DefaultCacheManager().putFile('https://image.tmdb.org/t/p/$g/$b.jpg', (await rootBundle.load('assets/bilder/$b.jpg')).buffer.asUint8List(), fileExtension: 'jpg');
    }
  }
  final url = 'http://127.0.0.1:${await _server()}';
  Future<void> geheim(String k, String v) => Store.setSecret(k, v).catchError((Object e) => debugPrint('Schlüsselbund: $e'));
  for (final (k, v) in [('jf.url', url), ('jf.user', 'lena'), ('jf.name', 'Lena'), ('sr.url', url), ('w.design', 'DARK')]) {
    await Store.prefs.setString(k, v);
  }
  await Store.prefs.setInt('sr.user', 1);
  await geheim('jf.token', 'demo');
  await geheim('sr.cookie', 'connect.sid=demo');
  await Store.setJson('tv', {'id': 'demo', 'name': 'Wohnzimmer', 'host': '127.0.0.1', 'port': 1});
  await app.init();

  Media m(String b) => app.jf.parse(_von(b));
  final jf = app.jf, canyon = _anfrage(_fehlt(3, 'Canyon Run', 'canyon', 2025, 'Action', status: 2), 2), schnee = _anfrage(_fehlt(4, 'Schneefall', 'schnee', 2025, 'Krimi', status: 3), 2);
  app
    ..jfOk = true
    ..srOk = true
    ..resume = [jf.parse(_folgen[10]), m('meer')]
    ..next = [jf.parse(_folgen[11])]
    ..latest = [m('weltall'), m('neon'), m('see'), m('stadt')]
    ..trending = [m('weltall'), _anfrage(_herbst, 0), m('neon')]
    ..requests = [canyon, schnee]
    ..onService = {'Netflix': [_anfrage(_wald, 0), m('stadt'), m('wueste')]}
    ..genreRows = [('Krimi', [m('polarlicht'), m('see'), m('stadt')])];
  downloads
    ..root = (await getApplicationSupportDirectory()).path
    ..total = 128000000000
    ..free = 47300000000
    ..list = [
      Download(m('meer'), 1, size: 4100000000, state: 'fertig'),
      Download(jf.parse(_folgen[11]), 1, size: 1900000000, state: 'fertig'),
      Download(m('berge'), 2, size: 1400000000, state: 'laden', progress: .62),
    ];
  tv
    ..link = TvLink.connected
    ..state = {'tv': {'name': 'Wohnzimmer', 'on': true, 'keys': 'all'}, 'vol': {'level': 34, 'mute': false}};
  tvApps.list = [TvApp('plezy', 'Plezy', true), TvApp('mediathek', 'Mediathek', true), TvApp('youtube', 'YouTube', true)];

  runApp(CupertinoApp(
    debugShowCheckedModeBanner: false, navigatorKey: aussen, navigatorObservers: [Vollbildwaechter()],
    theme: CupertinoThemeData(brightness: Brightness.dark, primaryColor: Farben.nacht.ink, scaffoldBackgroundColor: Farben.nacht.bg, textTheme: CupertinoTextThemeData(textStyle: txt(15, color: Farben.nacht.ink))),
    locale: const Locale('de'), supportedLocales: const [Locale('de')], localizationsDelegates: GlobalCupertinoLocalizations.delegates,
    builder: (_, c) => Statusleiste(hell: true, child: Design(farben: Farben.nacht, child: c!)),
    home: const Shell(),
  ));
  ausrichten();
  await _vorfuehren();
}
