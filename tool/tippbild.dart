// Knöpfe unter dem oberen Rand und in der Liste, für echte Klicks im Simulator (tippen.yml).
// Schreibt Mittelpunkte und gezählte Tipps nach Documents/tippen.json.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:jellydroid/core/app.dart';
import 'package:jellydroid/core/store.dart';
import 'package:jellydroid/player/native.dart';
import 'package:jellydroid/ui/bausteine.dart';
import 'package:path_provider/path_provider.dart';

final _orte = <String, GlobalKey>{};
final _zahl = <String, int>{};
var _an = false;

Widget _ort(String n, Widget Function(VoidCallback) b) => KeyedSubtree(key: _orte[n] ??= GlobalKey(), child: b(() => _zahl[n] = (_zahl[n] ?? 0) + 1));

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Native.ladeGlas();
  await Store.init();
  await app.init();
  final datei = File('${(await getApplicationDocumentsDirectory()).path}/tippen.json'), rolle = ScrollController(initialScrollOffset: 30);
  Timer.periodic(const Duration(milliseconds: 300), (_) {
    final p = {
      for (final e in _orte.entries)
        if (e.value.currentContext?.findRenderObject() case final RenderBox b when b.hasSize) e.key: [b.localToGlobal(b.size.center(Offset.zero)).dx, b.localToGlobal(b.size.center(Offset.zero)).dy],
    };
    final m = MediaQueryData.fromView(WidgetsBinding.instance.platformDispatcher.views.first).size;
    // Umbenennen, damit tippen.py nie eine halbe Datei liest
    (File('${datei.path}.neu')..writeAsStringSync(jsonEncode({'groesse': [m.width, m.height], 'orte': p, 'zahl': _zahl, 'rolle': rolle.hasClients ? rolle.offset : 0}))).renameSync(datei.path);
  });
  runApp(CupertinoApp(
    debugShowCheckedModeBanner: false,
    builder: (_, c) => Design(farben: Farben.nacht, child: c!),
    home: Grund(
      child: Randblur(
        child: ListView(controller: rolle, padding: const EdgeInsets.fromLTRB(20, 90, 20, 0), children: [
          GlasGruppe(child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            _ort('zurueck', (t) => Rund('back', 'Zurück', glas: true, ic: 20, onTap: t)),
            _ort('cast', (t) => Rund('cast', 'Abspielen auf', glas: true, onTap: t)),
          ])),
          const SizedBox(height: 40),
          GlasGruppe(child: Row(spacing: 8, children: [_ort('chip', (t) => Chip2('Filme', sel: true, onTap: t)), Chip2('Serien', sel: false, onTap: () {})])),
          const SizedBox(height: 16),
          _ort('breit', (t) => Knopf('Abspielen', icon: 'play', primary: true, wide: true, onTap: t)),
          const SizedBox(height: 16),
          _ort('neutral', (t) => Knopf('Bei Netflix suchen', icon: 'search', wide: true, onTap: t)),
          const SizedBox(height: 16),
          GlasGruppe(child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            _ort('klapp', (t) => Klappknopf('Staffel 1', open: false, onTap: t)),
            _ort('halten', (t) => Rund('pause', 'Anhalten', size: 52, onTap: () {}, onLong: t)),
            Rund('play', 'Abspielen', size: 52, hell: true, onTap: () {}),
            Rund('tv', 'Phil', on: true, onTap: () {}),
            _ort('laden', (t) => Rund('install', 'Laden', size: 40, onTap: t)),
          ])),
          const SizedBox(height: 16),
          StatefulBuilder(builder: (_, set) => Kasten(pad: EdgeInsets.zero, [
                _ort('schalter', (t) => Schalter('Nur im WLAN', _an, (v) {
                      t();
                      set(() => _an = v);
                    })),
                _ort('auswahl', (t) => Auswahl('Qualität', const ['Original · 1080p · 9,9 Mbit/s und mehr', '1080p'], 0, (_) => t())),
                Stufen('Tempo', '1×', (_) {}),
              ])),
          Builder(builder: (c) => GlasGruppe(child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                _ort('weiter', (t) => Knopf('Seite öffnen', onTap: () => _oeffne(c, t))),
                for (final i in ['tv', 'mark', 'check', 'info']) Rund(i, i, size: 40, onTap: () {}),
              ]))),
          for (var i = 1; i < 60; i++) Bildzeile2(i),
        ]),
      ),
    ),
  ));
}

/// Seitenwechsel in Zeitlupe, damit Bilder mittendrin gelingen.
void _oeffne(BuildContext c, VoidCallback t) {
  t();
  timeDilation = 12;
  Navigator.of(c).push(CupertinoPageRoute<void>(
    builder: (c) => Grund(
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 90, 20, 0), children: [
        Align(alignment: Alignment.centerLeft, child: _ort('raus', (t) => Rund('back', 'Zurück', onTap: () => Navigator.of(c).pop()))),
        const SizedBox(height: 20),
        Kasten(title: 'Phil', pad: EdgeInsets.zero, [
          for (var i = 1; i < 6; i++) Zeile('Eine Zeile mit längerem Text $i', value: 'V1.$i'),
          Schalter('Schalter', true, (_) {}),
        ]),
        const SizedBox(height: 20),
        Knopf('Weiterschauen', icon: 'play', primary: true, wide: true, onTap: () {}),
        for (var i = 1; i < 6; i++) Bildzeile2(i),
      ]),
    ),
  )).then((_) => Future.delayed(const Duration(seconds: 8), () => timeDilation = 1));
}

/// Folgenzeile mit Ladeknopf wie auf der Serienseite.
class Bildzeile2 extends StatelessWidget {
  const Bildzeile2(this.i, {super.key});
  final int i;
  @override
  Widget build(BuildContext context) => SizedBox(height: 76, child: Row(children: [Expanded(child: Text('$i. Folge')), Rund('install', 'Folge $i laden', size: 40, onTap: () {})]));
}
