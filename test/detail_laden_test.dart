import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/core/app.dart';
import 'package:jellydroid/core/store.dart';
import 'package:jellydroid/pages/detail.dart';
import 'package:jellydroid/ui/bausteine.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Während die Seite lädt, darf nichts verrutschen. Mit der Variable BILDER legt der Test Bilder ab.
void main() {
  Map<String, Object?> folge(int f) => {'Id': 'f$f', 'Type': 'Episode', 'Name': 'Folge $f', 'SeriesName': 'Nordlicht', 'SeriesId': 'n', 'ParentIndexNumber': 1, 'IndexNumber': f, 'ProductionYear': 2026, 'RunTimeTicks': 30600000000};
  final quelle = {'MediaSources': [{'Id': 'q', 'Container': 'mkv', 'MediaStreams': [
    {'Type': 'Video', 'Index': 0, 'Codec': 'hevc', 'Width': 1920, 'Height': 1080}, {'Type': 'Audio', 'Index': 1, 'Codec': 'eac3', 'Channels': 6, 'Title': 'Dolby Atmos'}]}]};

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

  testWidgets('Detailseite: Knöpfe und Folgen bleiben beim Laden an ihrem Platz', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(393, 852);
    addTearDown(t.view.reset);
    HttpOverrides.global = null;
    final frei = Completer<void>(), rand = GlobalKey();
    final s = (await t.runAsync(() => HttpServer.bind(InternetAddress.loopbackIPv4, 0)))!;
    s.listen((r) async {
      await frei.future;
      final p = r.uri.path;
      final j = p.endsWith('/Episodes') ? {'Items': [for (var i = 1; i < 9; i++) folge(i)]}
          : p.endsWith('/Similar') ? {'Items': <Object>[]}
          : p.endsWith('/n') ? {'Id': 'n', 'Type': 'Series', 'Name': 'Nordlicht', 'Genres': ['Drama'], 'Overview': 'In einem Dorf am Rand der Karte verschwindet im Winter das Licht und eine Lehrerin sucht den Grund.', 'RemoteTrailers': [{'Url': 'https://example.com/t'}]}
          : {...folge(1), ...quelle};
      r.response..headers.contentType = ContentType.json..write(jsonEncode(j));
      await r.response.close();
    });
    app.jf.url = 'http://127.0.0.1:${s.port}';
    Future<void> bild(String n) async {
      final o = Platform.environment['BILDER'];
      if (o == null) return;
      final b = rand.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async => File('$o/$n.png').writeAsBytesSync((await (await b.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List()));
    }

    Widget app0(Widget? w) => RepaintBoundary(key: rand, child: CupertinoApp(debugShowCheckedModeBanner: false, builder: (c, k) => Design(farben: Farben.nacht, child: k!), home: w == null ? const SizedBox() : Grund(child: w)));
    final m = app.jf.parse(folge(1));
    Future<void> warte(int ms) async {
      for (var i = 0; i < ms ~/ 50; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    await t.pumpWidget(app0(DetailSeite(m)));
    await warte(700);
    await bild('laedt');
    expect(find.byType(Schimmer), findsNWidgets(4));
    final knopf = t.getTopLeft(find.text('Abspielen')), merken = t.getTopLeft(find.text('Merken')).dy, staffel = t.getTopLeft(find.byWidgetPredicate((w) => w is Block && w.h == 48 && w.w == 128)).dy;
    frei.complete();
    await warte(1500);
    await bild('fertig');
    expect(find.byType(Schimmer), findsNothing);
    expect(find.text('Trailer'), findsOneWidget);
    expect(find.text('Atmos'), findsOneWidget);
    expect(t.getTopLeft(find.text('Abspielen')), knopf);
    expect(t.getTopLeft(find.text('Merken')).dy, merken);
    expect(t.getTopLeft(find.byType(Klappknopf)).dy, closeTo(staffel, 1));
    // Beim zweiten Öffnen steht alles sofort da
    await t.pumpWidget(app0(null));
    await t.pumpWidget(app0(DetailSeite(m)));
    expect(find.byType(Schimmer), findsNothing);
    expect(find.text('Trailer'), findsOneWidget);
    expect(find.text('1. Folge 1'), findsOneWidget);
    await warte(1000);
    await t.pumpWidget(app0(null));
    await t.runAsync(() => s.close(force: true));
    await t.pump(const Duration(minutes: 1));
    expect(t.takeException(), isNull);
  });
}
