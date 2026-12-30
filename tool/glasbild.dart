// Leiste und kleiner Player über bunten Flächen, für das Bild aus dem Simulator (pruefen.yml).
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:jellydroid/core/app.dart';
import 'package:jellydroid/core/store.dart';
import 'package:jellydroid/core/tv.dart';
import 'package:jellydroid/pages/shell.dart';
import 'package:jellydroid/player/native.dart';
import 'package:jellydroid/ui/bausteine.dart';

final _nav = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Native.ladeGlas();
  await Store.init();
  await app.init();
  tv.player = TvPlayer(const {'title': 'Testfilm', 'dur': 7200000, 'pos': 2400000, 'playing': false});
  final hell = ValueNotifier(false);
  Timer(const Duration(seconds: 20), () => hell.value = true);
  Timer(const Duration(seconds: 40), () => zeigeBlatt(_nav.currentState!.overlay!.context, 'Abspielen auf', (_) => WahlKasten([Wahl('Dieses iPhone', icon: 'phone', sel: true, onTap: () {}), Wahl('Wohnzimmer', icon: 'tv', value: 'Jellydroid', sel: false, onTap: () {})])));
  runApp(ValueListenableBuilder(
    valueListenable: hell,
    builder: (_, h, _) => CupertinoApp(
      navigatorKey: _nav,
      debugShowCheckedModeBanner: false,
      builder: (_, c) => Design(farben: h ? Farben.tag : Farben.nacht, child: c!),
      home: Grund(
        child: Stack(children: [
          GridView.count(
            crossAxisCount: 3, padding: const EdgeInsets.all(12), mainAxisSpacing: 12, crossAxisSpacing: 12,
            children: [for (var n = 0; n < 30; n++) Container(alignment: Alignment.center, decoration: BoxDecoration(color: Farben.avatare[n % 8], borderRadius: BorderRadius.circular(16)), child: Text('$n', style: disp(34, color: Farben.weiss)))],
          ),
          Positioned(left: 0, right: 0, top: 60, child: Unterkopf('Testfilm', right: Rund('cast', 'Abspielen auf', onTap: () {}))),
          Center(child: Row(mainAxisSize: MainAxisSize.min, spacing: 16, children: [Rund('back', 'Zurück', glas: true, onTap: () {}), Rund('play', 'Abspielen', glas: true, size: 76, onTap: () {}), Knopf('Trailer', icon: 'play', glas: true, onTap: () {})])),
          const Positioned(left: 0, right: 0, bottom: 0, child: Leiste()),
        ]),
      ),
    ),
  ));
}
