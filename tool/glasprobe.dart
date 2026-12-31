// Probe: Wie sieht Glas aus, wenn es nach einem Seitenwechsel wieder erscheint?
import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:jellydroid/core/app.dart';
import 'package:jellydroid/core/store.dart';
import 'package:jellydroid/player/native.dart';
import 'package:jellydroid/ui/bausteine.dart';

final nav = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Native.ladeGlas();
  await Store.init();
  await app.init();
  runApp(CupertinoApp(
    navigatorKey: nav, debugShowCheckedModeBanner: false,
    builder: (_, c) => Design(farben: Farben.nacht, child: c!),
    home: DecoratedBox(
      decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFFFB050), Color(0xFFE05060), Color(0xFF60A0FF)])),
      child: Padding(padding: const EdgeInsets.fromLTRB(16, 100, 16, 0), child: Column(spacing: 16, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (var i = 0; i < 6; i++) Rund('cast', 'P$i', glas: true, onTap: () {})]),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (var i = 0; i < 6; i++) Rund('tv', 'P$i', on: true, onTap: () {})]),
      ])),
    ),
  ));
  Timer.periodic(const Duration(seconds: 5), (_) {
    nav.currentState!.push(CupertinoPageRoute<void>(builder: (_) => const ColoredBox(color: Color(0xFF103040), child: SizedBox.expand())));
    Timer(const Duration(milliseconds: 2200), () => nav.currentState!.pop());
  });
}
