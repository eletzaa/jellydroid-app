// Alle Bedienelemente auf einer Seite, für das Bild aus dem Simulator (pruefen.yml).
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
          Randblur(child: ListView(controller: ScrollController(initialScrollOffset: 60), padding: const EdgeInsets.only(top: 8), children: [
            GridView.count(
              crossAxisCount: 4, shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), crossAxisSpacing: 10, mainAxisSpacing: 10, physics: const NeverScrollableScrollPhysics(),
              children: [for (var n = 0; n < 8; n++) Container(alignment: Alignment.center, decoration: BoxDecoration(color: Farben.avatare[n], borderRadius: BorderRadius.circular(16)), child: Text('$n', style: disp(34, color: Farben.weiss)))],
            ),
            Unterkopf('Testfilm', right: Rund('cast', 'Abspielen auf', onTap: () {})),
            Chips(const ['Alle', 'Filme', 'Serien', 'Dokus', 'Kinder'], 1, (_) {}),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Row(spacing: 8, children: [Knopf('Abspielen', icon: 'play', primary: true, onTap: () {}), Knopf('Laden', icon: 'install', onTap: () {}), Rund('check', 'Gesehen', size: 48, on: true, onTap: () {}), const Rund('trash', 'Löschen', size: 48)]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(children: [
                Kasten([Schalter('Automatisch weiter', true, (_) {}), Schalter('Nur im WLAN', false, (_) {}), Auswahl('Qualität', const ['Original', '1080p'], 0, (_) {}), Stufen('Tempo', '1×', (_) {})]),
                Umschalter(const ['Wischfeld', 'Tasten'], 0, (_) {}),
                const SizedBox(height: 12),
                Feld(controller: TextEditingController(), hint: 'Filme, Serien, Personen', lead: const Padding(padding: EdgeInsets.only(left: 16), child: Ic('search', size: 19))),
                Schieber(.4, onChange: (_) {}),
              ]),
            ),
            Row(spacing: 12, children: [
              const SizedBox(width: 4),
              for (final (n, k) in [Rund('back', 'Zurück', glas: true, onTap: () {}), Rund('play', 'Abspielen', glas: true, size: 76, onTap: () {}), Knopf('Trailer', icon: 'play', glas: true, onTap: () {})].indexed)
                Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Farben.avatare[n + 2], borderRadius: BorderRadius.circular(16)), child: k),
            ]),
          ])),
          const Positioned(left: 0, right: 0, bottom: 0, child: Leiste()),
        ]),
      ),
    ),
  ));
}
