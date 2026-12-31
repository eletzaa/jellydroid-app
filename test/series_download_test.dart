import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/core/downloads.dart';
import 'package:jellydroid/core/models.dart';
import 'package:jellydroid/core/store.dart';
import 'package:jellydroid/pages/start_playback.dart';
import 'package:jellydroid/ui/components.dart';
import 'package:shared_preferences/shared_preferences.dart';

Media episode(int s, int f, {bool watched = false}) => Media(id: 's${s}f$f', type: 'Episode', name: 'Folge $f', seriesName: 'Nordlicht', seriesId: 'n', season: s, episode: f, runtime: const Duration(minutes: 52), played: watched);

void main() {
  final l = [for (var i = 1; i <= 6; i++) episode(1, i, watched: true), for (var i = 1; i <= 6; i++) episode(2, i, watched: i < 5), episode(0, 1)];

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Store.init();
    for (final (n, w) in [('Display', ['display_medium', 'display_semibold', 'display_bold']), ('Text', ['text_regular', 'text_medium', 'text_semibold'])]) {
      final f = FontLoader(n);
      for (final s in w) {
        f.addFont(rootBundle.load('assets/schrift/inter_$s.ttf'));
      }
      await f.load();
    }
  });
  tearDown(downloads.list.clear);

  test('next episodes: from the current one, without downloaded, watched and extras', () {
    List<String> ids(Media? from, [Set<String> added = const {}]) => [for (final e in nextEpisodes(l, from, (e) => added.contains(e.id))) e.id];
    expect(ids(l[10]), ['s2f5', 's2f6']);
    expect(ids(l[3]), ['s1f4', 's2f5', 's2f6']);
    expect(ids(l[10], {'s2f5'}), ['s2f6']);
    expect(ids(null), ['s2f5', 's2f6']);
  });

  testWidgets('series download: whole series, next episodes, own selection', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(393, 852);
    addTearDown(t.view.reset);
    downloads.list.add(Download(l[0], 1, state: 'done'));
    late BuildContext c;
    await t.pumpWidget(CupertinoApp(
      builder: (c, w) => Design(colors: Palette.night, child: MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: w!)),
      home: Builder(builder: (x) {
        c = x;
        return const SizedBox();
      }),
    ));
    Future<void> waitFor() async {
      await t.pump();
      await t.pump(const Duration(seconds: 1));
    }

    showSeriesDownloadSheet(c, Media(id: 'n', type: 'Series', name: 'Nordlicht'), l, l[10]).ignore();
    await waitFor();
    expect(find.text('11 Folgen'), findsOneWidget);
    expect(find.text('2 Folgen laden'), findsOneWidget);
    await t.tap(find.text('Ganze Serie'));
    await waitFor();
    expect(find.text('11 Folgen laden'), findsOneWidget);
    await t.tap(find.text('Folgen auswählen'));
    await waitFor();
    await t.tap(find.text('5. Folge 5'));
    await waitFor();
    await t.tap(find.text('Staffel 1'));
    await waitFor();
    expect(find.text('Geladen'), findsOneWidget);
    await t.tap(find.text('Ganze Staffel'));
    await waitFor();
    expect(find.text('6 Folgen laden'), findsOneWidget);
    expect(find.text('Staffel 1 · 5'), findsOneWidget);
    await t.tap(find.text('1. Folge 1'));
    await waitFor();
    expect(find.text('6 Folgen laden'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Zurück'));
    await waitFor();
    expect(find.text('6 gewählt'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
