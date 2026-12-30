import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';


import 'core/app.dart';
import 'core/cast.dart';
import 'core/downloads.dart';
import 'core/notify.dart';
import 'core/store.dart';
import 'core/tv.dart';
import 'core/update.dart';
import 'pages/abspielen.dart';
import 'pages/einrichten.dart';
import 'pages/shell.dart';
import 'pages/wege.dart';
import 'player/native.dart';
import 'player/play.dart';
import 'ui/bausteine.dart';
import 'ui/kacheln.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Native.ladeGlas();
  await Store.init();
  await app.init();
  await downloads.init();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const ['Inter'], await rootBundle.loadString('assets/schrift/OFL.txt'));
  });
  runApp(const Jellydroid());
}

class Jellydroid extends StatefulWidget {
  const Jellydroid({super.key});
  @override
  State<Jellydroid> createState() => _JellydroidState();
}

class _JellydroidState extends State<Jellydroid> with WidgetsBindingObserver {
  bool _pip = false, _breit = breit;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    ausrichten();
    play.onRestore = oeffnePlayer;
    Native.events.listen((e) {
      if (e['ev'] == 'route') airplayGewaehlt('${e['name']}');
    });
    // iPhone: Bild in Bild geschlossen, ohne zur App zurückzukehren
    play.addListener(() {
      if (_pip && !play.pip && istIos && play.active && !play.far) {
        Timer(const Duration(milliseconds: 600), () {
          if (vollbild != 'player' && !play.pip && !play.far) play.stop();
        });
      }
      _pip = play.pip;
    });
    Notify.onOpen = _mitteilung;
    _link(WidgetsBinding.instance.platformDispatcher.defaultRouteName);
    tv.resume();
    update.resume();
    if (app.ready) app.refresh();
    Notify.init().catchError((Object e) => debugPrint('Mitteilungen: $e'));
    downloads.sync().ignore();
  }

  /// Der QR-Code am Fernseher kann auch mit der Kamera des Handys geöffnet werden.
  @override
  Future<bool> didPushRouteInformation(RouteInformation r) async {
    _link('${r.uri}');
    return true;
  }

  void _link(String s) {
    final l = PairLink.parse(s);
    if (l != null) WidgetsBinding.instance.addPostFrameCallback((_) => koppelnMit(l));
  }

  Future<void> _mitteilung(String p) async {
    try {
      if (p.startsWith('jf:')) {
        final m = await app.jf.item(p.substring(3));
        zuReiter(0);
        zeigeDetail(m);
      } else if (p.startsWith('seerr-')) {
        final m = (await app.seerr.myRequests(limit: 40)).where((m) => m.id == p).firstOrNull;
        if (m != null) {
          zuReiter(1);
          zeigeDetail(m);
        }
      }
    } catch (e) {
      Meldung.zeige(App.fehler(e));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      tv.resume();
      update.resume();
      cast.resume();
      if (app.ready) app.home();
      downloads.sync().ignore();
    } else if (s == AppLifecycleState.paused) {
      tv.pause();
      update.pause();
      cast.finder.stop();
    }
  }

  /// Faltgeräte wechseln beim Aufklappen auf das große Display.
  @override
  void didChangeMetrics() => breit == _breit ? null : setState(() {
        _breit = breit;
        ausrichten(quer: vollbild == 'player');
      });

  @override
  void didChangePlatformBrightness() => setState(() {});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final hell = app.wahl.design == 'LIGHT' || (app.wahl.design == 'SYS' && WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.light), f = hell ? Farben.tag : Farben.nacht;
          return CupertinoApp(
            title: 'Jellydroid', debugShowCheckedModeBanner: false, navigatorKey: aussen, navigatorObservers: [_wache],
            theme: CupertinoThemeData(brightness: hell ? Brightness.light : Brightness.dark, primaryColor: f.ink, scaffoldBackgroundColor: f.bg, textTheme: CupertinoTextThemeData(textStyle: txt(15, color: f.ink))),
            locale: const Locale('de'), supportedLocales: const [Locale('de')], localizationsDelegates: GlobalCupertinoLocalizations.delegates,
            builder: (context, child) => Statusleiste(
              hell: !hell,
              child: Design(
                farben: f,
                child: MediaQuery(
                  // Große Schrift bis 130 %, darüber würden Knöpfe und Leisten brechen
                  data: MediaQuery.of(context).copyWith(textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3)),
                  child: child!,
                ),
              ),
            ),
            home: app.ready ? const Shell() : const EinrichtenSeite(),
          );
        },
      );
}

final _wache = Vollbildwaechter();
