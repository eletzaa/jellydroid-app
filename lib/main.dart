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
import 'pages/routes.dart';
import 'pages/setup.dart';
import 'pages/shell.dart';
import 'pages/start_playback.dart';
import 'player/native.dart';
import 'player/play.dart';
import 'ui/components.dart';
import 'ui/tiles.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Native.loadGlass();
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
  bool _pip = false, _wide = isWide;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    updateOrientation();
    play.onRestore = openPlayer;
    Native.events.listen((e) {
      if (e['ev'] == 'route') airplaySelected('${e['name']}');
    });
    // iPhone: picture in picture closed without returning to the app
    play.addListener(() {
      if (_pip && !play.pip && isIos && play.active && !play.far) {
        Timer(const Duration(milliseconds: 600), () {
          if (fullScreen != 'player' && !play.pip && !play.far) play.stop();
        });
      }
      _pip = play.pip;
    });
    Notify.onOpen = _openNotification;
    _link(WidgetsBinding.instance.platformDispatcher.defaultRouteName);
    tv.resume();
    update.resume();
    if (app.ready) app.refresh();
    Notify.init().catchError((Object e) => debugPrint('Notifications: $e'));
    downloads.sync().ignore();
  }

  /// The QR code on the TV can also be opened with the phone's camera.
  @override
  Future<bool> didPushRouteInformation(RouteInformation r) async {
    _link('${r.uri}');
    return true;
  }

  void _link(String s) {
    final l = PairLink.parse(s);
    if (l != null) WidgetsBinding.instance.addPostFrameCallback((_) => pairWith(l));
  }

  Future<void> _openNotification(String p) async {
    try {
      if (p.startsWith('jf:')) {
        final m = await app.jf.item(p.substring(3));
        goToTab(0);
        openDetail(m);
      } else if (p.startsWith('seerr-')) {
        final m = (await app.seerr.myRequests(limit: 40)).where((m) => m.id == p).firstOrNull;
        if (m != null) {
          goToTab(1);
          openDetail(m);
        }
      }
    } catch (e) {
      Notice.show(App.errorText(e));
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

  /// Foldables switch to the large display when unfolded.
  @override
  void didChangeMetrics() => isWide == _wide ? null : setState(() {
        _wide = isWide;
        updateOrientation(landscape: fullScreen == 'player');
      });

  @override
  void didChangePlatformBrightness() => setState(() {});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final light = app.prefs.design == 'LIGHT' || (app.prefs.design == 'SYS' && WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.light), f = light ? Palette.day : Palette.night;
          return CupertinoApp(
            title: 'Jellydroid', debugShowCheckedModeBanner: false, navigatorKey: outerNavigator, navigatorObservers: [_observer],
            theme: CupertinoThemeData(brightness: light ? Brightness.light : Brightness.dark, primaryColor: f.ink, scaffoldBackgroundColor: f.bg, textTheme: CupertinoTextThemeData(textStyle: txt(15, color: f.ink))),
            locale: const Locale('de'), supportedLocales: const [Locale('de')], localizationsDelegates: GlobalCupertinoLocalizations.delegates,
            builder: (context, child) => StatusBarStyle(
              light: !light,
              child: Design(
                colors: f,
                child: MediaQuery(
                  // Large type up to 130 %, beyond that buttons and bars would break
                  data: MediaQuery.of(context).copyWith(textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3)),
                  child: child!,
                ),
              ),
            ),
            home: app.ready ? const Shell() : const SetupPage(),
          );
        },
      );
}

final _observer = FullScreenObserver();
