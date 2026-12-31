import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/core/models.dart';
import 'package:jellydroid/core/store.dart';
import 'package:jellydroid/pages/library.dart';
import 'package:jellydroid/pages/setup.dart';
import 'package:jellydroid/ui/components.dart';
import 'package:jellydroid/ui/tiles.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget wrap(Widget child, {double textScale = 1}) => CupertinoApp(
      locale: const Locale('de'), localizationsDelegates: GlobalCupertinoLocalizations.delegates, supportedLocales: const [Locale('de')],
      builder: (c, w) => Design(colors: Palette.day, child: MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(textScale), disableAnimations: true), child: w!)),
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

  void isMobile(WidgetTester t, {Size size = const Size(360, 640)}) {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.reset);
  }

  testWidgets('keyboard does not cover the next button', (t) async {
    isMobile(t);
    await t.pumpWidget(wrap(const SetupPage(), textScale: 1.3));
    await t.tap(find.text('Einrichten'));
    await t.pump(const Duration(seconds: 1));
    t.view.viewInsets = const FakeViewPadding(bottom: 290);
    await t.pump();
    expect(t.getRect(find.text('Weiter')).bottom, lessThan(350));
    expect(t.getRect(find.byType(CupertinoTextField)).bottom, lessThan(t.getRect(find.text('Weiter')).top));
    await t.pumpWidget(const SizedBox());
    // Search on the home network runs out
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('error message disappears while typing', (t) async {
    isMobile(t);
    await t.pumpWidget(wrap(const SetupPage()));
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
    // Search on the home network runs out
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('large type: button text stays complete', (t) async {
    isMobile(t);
    await t.pumpWidget(wrap(const SetupPage(), textScale: 1.3));
    final p = t.renderObject<RenderParagraph>(find.descendant(of: find.text('Vom Fernseher übernehmen'), matching: find.byType(RichText)));
    expect(p.didExceedMaxLines, isFalse);
    expect(t.takeException(), isNull);
  });

  testWidgets('components: 48 dp and names for screen readers', (t) async {
    final s = t.ensureSemantics();
    isMobile(t, size: const Size(400, 900));
    void noop() {}
    await t.pumpWidget(wrap(PageBackground(
      child: Column(children: [
        PageHeader('Mediathek', actions: [RoundButton('search', 'Suchen', onTap: noop)]),
        SubpageHeader('Anmelden', onBack: noop),
        Chips(const ['Filme', 'Serien'], 0, (_) {}),
        SegmentSwitch(const ['Quick Connect', 'Passwort'], 0, (_) {}),
        RoundButton('install', 'Folge 1 laden', size: 40, onTap: noop),
        PillButton('Abspann', h: 40, onTap: noop),
        StepperRow('Größe', 'Mittel', (_) {}),
        InputField(label: 'Benutzer', controller: TextEditingController()),
        InputField(label: 'Passwort', controller: TextEditingController(), password: true),
        InputField(label: 'Adresse', hint: 'https://', controller: TextEditingController()),
      ]),
    )));
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    for (final n in ['Benutzer', 'Passwort', 'Adresse']) {
      final d = t.getSemantics(find.widgetWithText(InputField, n)).toStringDeep();
      expect(d, contains(n));
    }
    expect(find.semantics.byPredicate((n) => n.label.startsWith('Benutzer') && n.flagsCollection.isTextField), findsOne);
    expect(find.semantics.byPredicate((n) => n.label.startsWith('Passwort') && n.flagsCollection.isTextField), findsOne);
    s.dispose();
  });

  testWidgets('long titles in the grid have two lines', (t) async {
    isMobile(t);
    await t.pumpWidget(wrap(PageBackground(child: TileGrid([MediaTile(Media(id: '1', type: 'Movie', name: 'The Great Train Robbery'), sub: '1903')]))));
    final p = t.renderObject<RenderParagraph>(find.descendant(of: find.text('The Great Train Robbery'), matching: find.byType(RichText)));
    expect(p.didExceedMaxLines, isFalse);
  });

  testWidgets('tablet uses the full width', (t) async {
    isMobile(t, size: const Size(1280, 800));
    await t.pumpWidget(wrap(PageBackground(child: TileGrid([for (var i = 0; i < 6; i++) MediaTile(Media(id: '$i', type: 'Movie', name: 'Film $i'), sub: '1903')]))));
    expect(t.getTopLeft(find.text('Film 0')).dy, t.getTopLeft(find.text('Film 5')).dy);
    expect(t.getRect(find.byType(MediaTile).last).right, 1260);
  });

  testWidgets('blur at the top only when scrolling', (t) async {
    isMobile(t);
    t.view.viewPadding = const FakeViewPadding(top: 50);
    await t.pumpWidget(wrap(EdgeBlur(child: ListView(children: [for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('$i'))]))));
    await t.pump();
    expect(find.byType(BackdropFilter), findsNothing);
    await t.drag(find.byType(ListView), const Offset(0, -200));
    await t.pump();
    expect(find.byType(BackdropFilter), findsWidgets);
  });

  testWidgets('blur at the top also on an already scrolled page', (t) async {
    isMobile(t);
    t.view.viewPadding = const FakeViewPadding(top: 50);
    await t.pumpWidget(wrap(EdgeBlur(child: ListView(controller: ScrollController(initialScrollOffset: 60), children: [for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('$i'))]))));
    await t.pump();
    expect(find.byType(BackdropFilter), findsWidgets);
  });
}
