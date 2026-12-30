import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:jellydroid/core/app.dart';
import 'package:jellydroid/core/downloads.dart';
import 'package:jellydroid/core/models.dart';
import 'package:jellydroid/core/store.dart';
import 'package:jellydroid/player/native.dart';
import 'package:path_provider/path_provider.dart';

/// Prüft den Player des Systems mit echten Dateien von einem Server auf dem Rechner (tool/testfilme.sh).
const server = String.fromEnvironment('SERVER', defaultValue: 'http://127.0.0.1:9123');

Map stand = {};
final arten = <String>[];
String? fehler;

Future<void> warte(bool Function() ok, String was, {int s = 25}) async {
  final bis = DateTime.now().add(Duration(seconds: s));
  while (!ok()) {
    if (DateTime.now().isAfter(bis)) fail('$was nicht erreicht. Stand $stand, Ereignisse ${arten.toSet()}, Fehler $fehler');
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

int get pos => (stand['pos'] as num? ?? 0).toInt();

Future<void> oeffne(String url, {bool hls = false, int start = 0, int audio = -1}) async {
  stand = {};
  arten.clear();
  fehler = null;
  await Native.open(url: url.startsWith('/') ? url : '$server/$url', start: Duration(milliseconds: start), playing: true, title: 'Test', hls: hls, audio: audio);
}

void main() {
  // Bilder laufen wie in der echten App, sonst bekommt Android nie eine Videofläche
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  setUpAll(() {
    Native.events.listen((e) {
      arten.add(e['ev']);
      if (e['ev'] == 'state') stand = e;
      if (e['ev'] == 'error') fehler = '${e['text']}';
    });
  });

  Future<void> bild(WidgetTester t) => t.pumpWidget(const Directionality(textDirection: TextDirection.ltr, child: Videobild()));

  for (final (name, datei, hls) in [('MP4 direkt', 'film.mp4', false), ('HLS', 'ts.m3u8', true), ('HLS mit HEVC', 'fmp4.m3u8', true), if (Platform.isAndroid) ('MKV direkt', 'film.mkv', false)]) {
    testWidgets(name, (t) async {
      await t.runAsync(() async {
        await bild(t);
        await oeffne(datei, hls: hls, start: 3000);
        await warte(() => pos > 3800 && stand['playing'] == true && stand['loading'] == false, 'Wiedergabe ab 3 s');
        expect(stand['dur'], closeTo(20000, 400));
        await warte(() => arten.contains('size'), 'Bildformat');
        await Native.pause();
        await warte(() => stand['playing'] == false, 'Pause');
        // Auf langsamen Emulatoren meldet der Player die genaue Stelle erst kurz nach der Pause
        await Future<void>.delayed(const Duration(seconds: 2));
        final p = pos;
        await Future<void>.delayed(const Duration(milliseconds: 900));
        expect(pos, closeTo(p, 250));
        await Native.seek(const Duration(seconds: 12));
        await warte(() => pos > 11500 && pos < 12600, 'Sprung auf 12 s');
        await Native.speed(2);
        await Native.play();
        await warte(() => pos > 14000 && stand['playing'] == true, 'Weiter nach dem Sprung');
        await Native.speed(1);
        await Native.seek(const Duration(milliseconds: 18500));
        await warte(() => arten.contains('ended'), 'Ende');
        await Native.close();
        expect(fehler, null);
      });
    });
  }

  testWidgets('Tonspur wechseln', (t) async {
    await t.runAsync(() async {
      await bild(t);
      await oeffne('film.mp4', audio: 1);
      await warte(() => pos > 800, 'Wiedergabe');
      await Native.audio(0);
      final p = pos;
      await warte(() => pos > p + 1000 && stand['playing'] == true, 'Weiter nach dem Wechsel');
      await Native.close();
      expect(fehler, null);
    });
  });

  testWidgets('Fehlende Datei meldet einen Fehler', (t) async {
    await t.runAsync(() async {
      await bild(t);
      await oeffne('gibtesnicht.mp4');
      await warte(() => arten.contains('error'), 'Fehlermeldung');
      await Native.close();
    });
  });

  testWidgets('Heruntergeladener HEVC-Film', (t) async {
    await t.runAsync(() async {
      await bild(t);
      final dir = (await getApplicationSupportDirectory()).path, f = File('$dir/fragment.mp4');
      final r = await (await HttpClient().getUrl(Uri.parse('$server/fragment.mp4'))).close();
      await r.pipe(f.openWrite());
      var pfad = f.path;
      if (Platform.isIOS) {
        await Downloads.hvc1(f);
        pfad = '$dir/neu.mp4';
        expect(await Native.remux(f.path, pfad), true);
        await Native.noBackup(pfad);
      }
      await oeffne(pfad, start: 10000);
      await warte(() => pos > 10800 && stand['playing'] == true, 'Wiedergabe ab 10 s');
      await Native.close();
      expect(fehler, null);
      final (gesamt, frei) = await Native.space();
      expect(gesamt, greaterThan(frei));
      expect(frei, greaterThan(0));
    });
  });

  testWidgets('Film laden und ohne Server abspielen', (t) async {
    await t.runAsync(() async {
      await bild(t);
      await Store.init();
      app.jf.url = '$server/jf';
      await Store.setSecret('jf.token', 'test');
      await Store.prefs.setString('jf.user', 'lena');
      await downloads.init();
      await downloads.removeAll();
      await downloads.add(Media(id: 'film', type: 'Movie', name: 'Test', runtime: const Duration(seconds: 20)), 1);
      final d = downloads.of('film')!;
      await warte(() => d.done || d.state == 'fehler', 'Download (${d.state})', s: 60);
      expect(d.state, 'fertig');
      expect((d.subs.length, d.audios.length), (1, 1));
      expect(d.size, greaterThan(100000));
      await oeffne(downloads.path(d), start: 10000);
      await warte(() => pos > 10800 && stand['playing'] == true, 'Wiedergabe ab 10 s');
      await Native.close();
      expect(fehler, null);
      await downloads.remove(d);
      expect(File(downloads.path(d)).existsSync(), false);
    });
  });
}
