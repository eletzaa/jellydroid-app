import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/core/models.dart';
import 'package:jellydroid/core/store.dart';
import 'package:jellydroid/pages/einrichten.dart';
import 'package:jellydroid/pages/mediathek.dart';
import 'package:jellydroid/ui/bausteine.dart';
import 'package:jellydroid/ui/kacheln.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget huelle(Widget child, {double schrift = 1}) => CupertinoApp(
      locale: const Locale('de'), localizationsDelegates: GlobalCupertinoLocalizations.delegates, supportedLocales: const [Locale('de')],
      builder: (c, w) => Design(farben: Farben.tag, child: MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(schrift), disableAnimations: true), child: w!)),
      home: child,
    );

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Store.init();
    for (final (n, l) in [('Display', ['display_medium', 'display_semibold', 'display_bold']), ('Text', ['text_regular', 'text_medium', 'text_semibold'])]) {
      final f = FontLoader(n);
      for (final s in l) {
        f.addFont(rootBundle.load('assets/schrift/inter_$s.ttf'));
      }
      await f.load();
    }
  });

  void handy(WidgetTester t, {Size size = const Size(360, 640)}) {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.reset);
  }

  testWidgets('Tastatur verdeckt Weiter nicht', (t) async {
    handy(t);
    await t.pumpWidget(huelle(const EinrichtenSeite(), schrift: 1.3));
    await t.tap(find.text('Einrichten'));
    await t.pump(const Duration(seconds: 1));
    t.view.viewInsets = const FakeViewPadding(bottom: 290);
    await t.pump();
    expect(t.getRect(find.text('Weiter')).bottom, lessThan(350));
    expect(t.getRect(find.byType(CupertinoTextField)).bottom, lessThan(t.getRect(find.text('Weiter')).top));
    await t.pumpWidget(const SizedBox());
    // Suche im Heimnetz läuft aus
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('Fehlermeldung verschwindet beim Tippen', (t) async {
    handy(t);
    await t.pumpWidget(huelle(const EinrichtenSeite()));
    await t.tap(find.text('Einrichten'));
    await t.pump(const Duration(seconds: 1));
    await t.enterText(find.byType(CupertinoTextField), 'https://falsch.test');
    await t.pump();
    await t.runAsync(() async {
      await t.tap(find.text('Weiter'));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await t.pump();
    expect(find.text('Unter der Adresse antwortet kein Jellyfin'), findsOneWidget);
    await t.enterText(find.byType(CupertinoTextField), 'https://falsch2.test');
    await t.pump();
    expect(find.text('Unter der Adresse antwortet kein Jellyfin'), findsNothing);
    await t.pumpWidget(const SizedBox());
    // Suche im Heimnetz läuft aus
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('Große Schrift: Knopftext bleibt ganz', (t) async {
    handy(t);
    await t.pumpWidget(huelle(const EinrichtenSeite(), schrift: 1.3));
    final p = t.renderObject<RenderParagraph>(find.descendant(of: find.text('Vom Fernseher übernehmen'), matching: find.byType(RichText)));
    expect(p.didExceedMaxLines, isFalse);
    expect(t.takeException(), isNull);
  });

  testWidgets('Bausteine: 48 dp und Namen für Screenreader', (t) async {
    final s = t.ensureSemantics();
    handy(t, size: const Size(400, 900));
    void tu() {}
    await t.pumpWidget(huelle(Grund(
      child: Column(children: [
        Kopf('Mediathek', actions: [Rund('search', 'Suchen', onTap: tu)]),
        Unterkopf('Anmelden', onBack: tu),
        Chips(const ['Filme', 'Serien'], 0, (_) {}),
        Umschalter(const ['Quick Connect', 'Passwort'], 0, (_) {}),
        Rund('install', 'Folge 1 laden', size: 40, onTap: tu),
        Knopf('Abspann', h: 40, onTap: tu),
        Stufen('Größe', 'Mittel', (_) {}),
        Feld(label: 'Benutzer', controller: TextEditingController()),
        Feld(label: 'Passwort', controller: TextEditingController(), passwort: true),
        Feld(label: 'Adresse', hint: 'https://', controller: TextEditingController()),
      ]),
    )));
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    for (final n in ['Benutzer', 'Passwort', 'Adresse']) {
      final d = t.getSemantics(find.widgetWithText(Feld, n)).toStringDeep();
      expect(d, contains(n));
    }
    expect(find.semantics.byPredicate((n) => n.label.startsWith('Benutzer') && n.flagsCollection.isTextField), findsOne);
    expect(find.semantics.byPredicate((n) => n.label.startsWith('Passwort') && n.flagsCollection.isTextField), findsOne);
    s.dispose();
  });

  testWidgets('Lange Titel im Raster haben zwei Zeilen', (t) async {
    handy(t);
    await t.pumpWidget(huelle(Grund(child: Raster([Kachel(Media(id: '1', type: 'Movie', name: 'The Great Train Robbery'), sub: '1903')]))));
    final p = t.renderObject<RenderParagraph>(find.descendant(of: find.text('The Great Train Robbery'), matching: find.byType(RichText)));
    expect(p.didExceedMaxLines, isFalse);
  });

  testWidgets('Tablet nutzt die ganze Breite', (t) async {
    handy(t, size: const Size(1280, 800));
    await t.pumpWidget(huelle(Grund(child: Raster([for (var i = 0; i < 6; i++) Kachel(Media(id: '$i', type: 'Movie', name: 'Film $i'), sub: '1903')]))));
    expect(t.getTopLeft(find.text('Film 0')).dy, t.getTopLeft(find.text('Film 5')).dy);
    expect(t.getRect(find.byType(Kachel).last).right, 1260);
  });

  testWidgets('Blur oben erst beim Rollen', (t) async {
    handy(t);
    t.view.viewPadding = const FakeViewPadding(top: 50);
    await t.pumpWidget(huelle(Randblur(child: ListView(children: [for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('$i'))]))));
    await t.pump();
    expect(find.byType(BackdropFilter), findsNothing);
    await t.drag(find.byType(ListView), const Offset(0, -200));
    await t.pump();
    expect(find.byType(BackdropFilter), findsWidgets);
  });

  testWidgets('Blur oben auch bei schon gerollter Seite', (t) async {
    handy(t);
    t.view.viewPadding = const FakeViewPadding(top: 50);
    await t.pumpWidget(huelle(Randblur(child: ListView(controller: ScrollController(initialScrollOffset: 60), children: [for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('$i'))]))));
    await t.pump();
    expect(find.byType(BackdropFilter), findsWidgets);
  });
}
