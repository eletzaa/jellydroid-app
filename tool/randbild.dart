// Nur der Rand oben, für den Vergleich mit randvergleich.swift. Wechselt alle 8 Sekunden.
import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:jellydroid/core/store.dart';
import 'package:jellydroid/player/native.dart';
import 'package:jellydroid/ui/bausteine.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Native.ladeGlas();
  await Store.init();
  final n = ValueNotifier(0);
  Timer.periodic(const Duration(seconds: 8), (_) => n.value++);
  runApp(ValueListenableBuilder(
    valueListenable: n,
    builder: (_, n, _) => CupertinoApp(
      debugShowCheckedModeBanner: false,
      builder: (_, c) => Design(farben: n.isOdd ? Farben.tag : Farben.nacht, child: c!),
      home: Builder(
        builder: (c) => ColoredBox(
          color: Farben.of(c).bg,
          child: Randblur(
            key: ValueKey(n ~/ 2),
            child: ListView(controller: ScrollController(initialScrollOffset: 60), padding: const EdgeInsets.only(top: 8), children: [
              GridView.count(
                crossAxisCount: 4, shrinkWrap: true, padding: const EdgeInsets.symmetric(horizontal: 16), crossAxisSpacing: 10, mainAxisSpacing: 10, physics: const NeverScrollableScrollPhysics(),
                children: [for (var i = 0; i < 32; i++) Container(alignment: Alignment.center, decoration: BoxDecoration(color: Farben.avatare[i % 8], borderRadius: BorderRadius.circular(16)), child: Text('${i % 8}', style: disp(34, color: Farben.weiss)))],
              ),
              Text('Rand ${MediaQuery.viewPaddingOf(c).top}'),
              // Ab dem dritten Bild mit Glas auf der Seite
              if (n > 1) Center(child: Knopf('Laden', icon: 'install', onTap: () {})),
              const SizedBox(height: 900),
            ]),
          ),
        ),
      ),
    ),
  ));
}
