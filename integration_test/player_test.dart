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

/// Checks the system's player with real files from a server on the computer (tool/test_films.sh).
const server = String.fromEnvironment('SERVER', defaultValue: 'http://127.0.0.1:9123');

Map state = {};
final kinds = <String>[];
String? error;

Future<void> waitFor(bool Function() ok, String what, {int s = 25}) async {
  final until = DateTime.now().add(Duration(seconds: s));
  while (!ok()) {
    if (DateTime.now().isAfter(until)) fail('$what not reached. State $state, events ${kinds.toSet()}, error $error');
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

int get pos => (state['pos'] as num? ?? 0).toInt();

Future<void> open(String url, {bool hls = false, int start = 0, int audio = -1}) async {
  state = {};
  kinds.clear();
  error = null;
  await Native.open(url: url.startsWith('/') ? url : '$server/$url', start: Duration(milliseconds: start), playing: true, title: 'Test', hls: hls, audio: audio);
}

void main() {
  // Frames run as in the real app, otherwise Android never gets a video surface
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  setUpAll(() {
    Native.events.listen((e) {
      kinds.add(e['ev']);
      if (e['ev'] == 'state') state = e;
      if (e['ev'] == 'error') error = '${e['text']}';
    });
  });

  Future<void> showVideo(WidgetTester t) => t.pumpWidget(const Directionality(textDirection: TextDirection.ltr, child: VideoSurface()));

  for (final (name, file, hls) in [('MP4 direct', 'film.mp4', false), ('HLS', 'ts.m3u8', true), ('HLS with HEVC', 'fmp4.m3u8', true), if (Platform.isAndroid) ('MKV direct', 'film.mkv', false)]) {
    testWidgets(name, (t) async {
      await t.runAsync(() async {
        await showVideo(t);
        await open(file, hls: hls, start: 3000);
        await waitFor(() => pos > 3800 && state['playing'] == true && state['loading'] == false, 'playback from 3 s');
        expect(state['dur'], closeTo(20000, 400));
        await waitFor(() => kinds.contains('size'), 'aspect ratio');
        await Native.pause();
        await waitFor(() => state['playing'] == false, 'pause');
        // On slow emulators the player reports the exact position only shortly after pausing
        await Future<void>.delayed(const Duration(seconds: 2));
        final p = pos;
        await Future<void>.delayed(const Duration(milliseconds: 900));
        expect(pos, closeTo(p, 250));
        await Native.seek(const Duration(seconds: 12));
        await waitFor(() => pos > 11500 && pos < 12600, 'jump to 12 s');
        await Native.speed(2);
        await Native.play();
        await waitFor(() => pos > 14000 && state['playing'] == true, 'playing after the jump');
        await Native.speed(1);
        await Native.seek(const Duration(milliseconds: 18500));
        await waitFor(() => kinds.contains('ended'), 'end');
        await Native.close();
        expect(error, null);
      });
    });
  }

  testWidgets('switches the audio track', (t) async {
    await t.runAsync(() async {
      await showVideo(t);
      await open('film.mp4', audio: 1);
      await waitFor(() => pos > 800, 'playback');
      await Native.audio(0);
      final p = pos;
      await waitFor(() => pos > p + 1000 && state['playing'] == true, 'playing after the switch');
      await Native.close();
      expect(error, null);
    });
  });

  testWidgets('reports an error for a missing file', (t) async {
    await t.runAsync(() async {
      await showVideo(t);
      await open('missing.mp4');
      await waitFor(() => kinds.contains('error'), 'error message');
      await Native.close();
    });
  });

  testWidgets('downloaded HEVC film', (t) async {
    await t.runAsync(() async {
      await showVideo(t);
      final dir = (await getApplicationSupportDirectory()).path, f = File('$dir/fragment.mp4');
      final r = await (await HttpClient().getUrl(Uri.parse('$server/fragment.mp4'))).close();
      await r.pipe(f.openWrite());
      var path = f.path;
      if (Platform.isIOS) {
        await Downloads.hvc1(f);
        path = '$dir/new.mp4';
        expect(await Native.remux(f.path, path), true);
        await Native.noBackup(path);
      }
      await open(path, start: 10000);
      await waitFor(() => pos > 10800 && state['playing'] == true, 'playback from 10 s');
      await Native.close();
      expect(error, null);
      final (total, free) = await Native.space();
      expect(total, greaterThan(free));
      expect(free, greaterThan(0));
    });
  });

  testWidgets('downloads a film and plays it without a server', (t) async {
    await t.runAsync(() async {
      await showVideo(t);
      await Store.init();
      app.jf.url = '$server/jf';
      await Store.setSecret('jf.token', 'test');
      await Store.prefs.setString('jf.user', 'lena');
      await downloads.init();
      await downloads.removeAll();
      await downloads.add(Media(id: 'film', type: 'Movie', name: 'Test', runtime: const Duration(seconds: 20)), 1);
      final d = downloads.of('film')!;
      await waitFor(() => d.done || d.state == 'failed', 'Download (${d.state})', s: 60);
      expect(d.state, 'done');
      expect((d.subs.length, d.audios.length), (1, 1));
      expect(d.size, greaterThan(100000));
      await open(downloads.path(d), start: 10000);
      await waitFor(() => pos > 10800 && state['playing'] == true, 'playback from 10 s');
      await Native.close();
      expect(error, null);
      await downloads.remove(d);
      expect(File(downloads.path(d)).existsSync(), false);
    });
  });
}
