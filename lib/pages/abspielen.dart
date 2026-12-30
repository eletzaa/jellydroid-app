import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/app.dart';
import '../core/cast.dart';
import '../core/discovery.dart';
import '../core/downloads.dart';
import '../core/models.dart';
import '../core/tv.dart';
import '../player/native.dart';
import '../player/play.dart';
import '../ui/bausteine.dart';
import 'einrichten.dart';
import 'laeuft.dart';
import 'player.dart';
import 'wege.dart';

/// Wo gerade abgespielt würde: phone, tv oder ein Chromecast in Reichweite.
String get ziel {
  final t = app.target;
  if (t == 'tv') return tv.connected ? 'tv' : 'phone';
  if (t == 'phone') return t;
  return chromecast(t) != null ? t : 'phone';
}

Found? chromecast(String name) => play.chromecast?.name == name ? play.chromecast : cast.devices.where((f) => f.name == name).firstOrNull;
String get diesesGeraet => istIos ? 'Dieses iPhone' : 'Dieses Telefon';
String zielName(String z) => z == 'phone' ? diesesGeraet : z == 'tv' ? tv.name : Cast.nameOf(chromecast(z)!);

void oeffnePlayer() {
  if (vollbild == 'player') return;
  aussen.currentState!.push(Vollbild('player', const PlayerSeite()));
}

void oeffneLaeuft() {
  if (vollbild == 'laeuft') return;
  aussen.currentState!.push(Vollbild('laeuft', const LaeuftSeite()));
}

/// Startet einen Titel auf dem gewählten Gerät.
Future<void> abspielen(Media m, {Duration? from, String? auf}) async {
  final z = auf ?? ziel;
  HapticFeedback.lightImpact();
  try {
    if (z == 'tv') {
      if (play.active) await play.stop();
      await tv.play(m.isSeerr ? m.jellyfinId! : m.id, pos: from);
      oeffneLaeuft();
    } else if (z != 'phone') {
      final f = play.start(m, from: from, on: chromecast(z));
      oeffneLaeuft();
      await f;
    } else {
      final f = play.start(m, from: from);
      play.airplay ? oeffneLaeuft() : oeffnePlayer();
      await f;
    }
  } catch (e) {
    Meldung.zeige(App.fehler(e));
    if (vollbild == 'laeuft' && !play.active && tv.player == null) aussen.currentState!.pop();
  }
}

/// Wechselt das Gerät. Läuft gerade etwas, geht es dort an derselben Stelle weiter.
Future<void> wechsle(String z) async {
  final von = tv.player != null && !play.active ? 'tv' : play.chromecast?.name ?? 'phone', lief = play.active || (von == 'tv' && app.target == 'tv');
  app.target = z;
  app.changed();
  if (!lief || z == von) return;
  try {
    if (von == 'tv') {
      final (id, pos, _, _) = await tv.take();
      await abspielen(await app.jf.item(id), from: pos, auf: z);
    } else {
      final alt = await play.stop();
      if (alt == null) return;
      final (m, pos, a, s) = alt;
      if (z == 'tv') {
        await tv.play(m.id, pos: pos, audio: a < 0 ? null : a, sub: s);
        _ersetze(Vollbild('laeuft', const LaeuftSeite()));
      } else {
        final f = play.start(m, from: pos, on: z == 'phone' ? null : chromecast(z), audioIndex: a, subIndex: s);
        _ersetze(z == 'phone' ? Vollbild('player', const PlayerSeite()) : Vollbild('laeuft', const LaeuftSeite()));
        await f;
      }
    }
  } catch (e) {
    Meldung.zeige(App.fehler(e));
  }
}

/// AirPlay hängt an gleiche Namen im Netz eine Zahl an: "Wohnzimmer (2)".
bool gleicherFernseher(String a, String b) {
  String n(String s) => s.replaceFirst(RegExp(r'\s*\(\d+\)\s*$'), '').trim().toLowerCase();
  return n(a).isNotEmpty && n(a) == n(b);
}

bool _uebergabe = false;

/// In der AirPlay-Auswahl von iOS steht auch der Jellydroid-Fernseher. Er nimmt darüber nur
/// je nach Version nur die Bildschirmspiegelung an, deshalb spielt er den Titel selbst ab.
Future<void> airplayGewaehlt(String name) async {
  if (_uebergabe || play.chromecast != null) return;
  _uebergabe = true;
  try {
    if (!tv.paired) {
      await tv.finder.start();
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!tv.paired && !play.airplay && tv.finder.found.any((f) => gleicherFernseher(f.name, name))) Meldung.zeige('$name zuerst unter „Fernseher“ verbinden');
      return;
    }
    if (!gleicherFernseher(tv.name, name)) return;
    for (var i = 0; i < 20 && tv.link == TvLink.searching; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    if (!tv.connected) {
      if (!play.airplay) Meldung.zeige('${tv.name} ist gerade nicht erreichbar');
      return;
    }
    await Native.hierbleiben();
    await wechsle('tv');
  } finally {
    _uebergabe = false;
  }
}

void _ersetze(Vollbild r) {
  if (vollbild == r.name) return;
  vollbild == null ? aussen.currentState!.push(r) : aussen.currentState!.pushReplacement(r);
}

/// Holt die Wiedergabe vom Fernseher oder Chromecast auf dieses Gerät.
Future<void> hierWeiter() async {
  if (play.airplay) return Native.airplay();
  if (play.active) return wechsle('phone');
  app.target = 'tv';
  await wechsle('phone');
}

/// Knopf "Abspielen auf" in den Kopfzeilen, grün bei einem anderen Gerät.
class GeraeteKnopf extends StatelessWidget {
  const GeraeteKnopf({super.key, this.glas = false});
  final bool glas;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, tv, cast]),
        builder: (context, _) {
          if (app.offline) return const SizedBox();
          final z = ziel;
          return Rund(z == 'tv' ? 'tv' : 'cast', 'Abspielen auf', on: z != 'phone', glas: glas, onTap: () => geraeteBlatt(context));
        },
      );
}

Future<void> geraeteBlatt(BuildContext context) => zeigeBlatt(context, 'Abspielen auf', (c) => GeraeteListe(onPick: (z) {
      Navigator.of(c).pop();
      wechsle(z);
    }));

/// Geräteliste, im Blatt und im Player gleich. AirPlay öffnet die Auswahl von iOS.
class GeraeteListe extends StatefulWidget {
  const GeraeteListe({super.key, required this.onPick});
  final ValueChanged<String> onPick;
  @override
  State<GeraeteListe> createState() => _GeraeteListeState();
}

class _GeraeteListeState extends State<GeraeteListe> {
  @override
  void initState() {
    super.initState();
    cast.finder.start();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([tv, cast, cast.finder, app, play]),
        builder: (context, _) {
          final z = play.chromecast?.name ?? (tv.player != null && !play.active ? 'tv' : ziel);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            WahlKasten([
              Wahl(diesesGeraet, icon: 'phone', sel: z == 'phone' && !play.airplay, onTap: () => widget.onPick('phone')),
              if (tv.paired) Wahl(tv.name, icon: 'tv', value: tv.connected ? (tv.on ? 'Jellydroid' : 'Schaltet ein') : tv.link == TvLink.searching ? 'Sucht' : 'Nur im Heimnetz', sel: z == 'tv', onTap: tv.connected ? () => widget.onPick('tv') : null),
            ]),
            if (cast.devices.isNotEmpty) WahlKasten([for (final f in cast.devices) Wahl(Cast.nameOf(f), icon: 'cast', value: 'Chromecast', sel: z == f.name, onTap: () => widget.onPick(f.name))]),
            if (istIos)
              play.airplay
                  ? WahlKasten([Wahl(play.airplayName, icon: 'airplay', value: 'AirPlay', sel: true, onTap: Native.airplay)], unten: 0)
                  : Kasten([Zeile('AirPlay', icon: 'airplay', onTap: Native.airplay)], pad: EdgeInsets.zero),
            if (!tv.paired)
              Padding(padding: const EdgeInsets.only(top: 18), child: Center(child: Knopf('Fernseher verbinden', icon: 'plus', onTap: () {
                Navigator.of(context).pop();
                fernseherKoppeln();
              }))),
          ]);
        },
      );
}

/// Blatt "Laden" mit Qualität und Größe.
Future<void> ladeBlatt(BuildContext context, Media m) {
  final f = () async {
    final x = await app.jf.playable(m);
    return (x, await downloads.info(x));
  }();
  var q = app.wahl.i('dlq');
  final neu = ValueNotifier(0);
  return zeigeBlatt(
    context, 'Laden',
    (c) => FutureBuilder(
      future: f,
      builder: (c, s) => ListenableBuilder(
        listenable: neu,
        builder: (_, _) => WahlKasten([
          for (final (i, l) in Wahlen.laden.indexed)
            Wahl(l, sel: q == i, value: s.hasData ? gigabytes(Downloads.estimate(s.data!.$2, s.data!.$1.runtime, i)) : s.hasError ? null : '…', onTap: () {
              q = i;
              neu.value++;
            }),
        ], unten: 0),
      ),
    ),
    footer: (c) => FutureBuilder(
      future: f,
      builder: (c, s) => Knopf(
        s.hasError ? App.fehler(s.error!) : s.hasData && s.data!.$1.isEpisode ? '${s.data!.$1.label} laden' : m.isSeries ? 'Folge laden' : 'Film laden',
        icon: 'install', primary: true, wide: true,
        onTap: !s.hasData ? null : () async {
          Navigator.of(c).pop();
          Meldung.zeige(app.wahl.b('dlw') && !app.wifi ? 'Lädt, sobald WLAN da ist' : 'Wird geladen');
          try {
            await downloads.add(s.data!.$1, q);
          } catch (e) {
            Meldung.zeige(App.fehler(e));
          }
        },
      ),
    ),
  );
}

/// Blatt zum Anfragen: Staffeln bei Serien, Qualität bei Filmen.
Future<void> anfrageBlatt(BuildContext context, Media m, {VoidCallback? onDone}) async {
  if (!app.seerr.loggedIn) return Meldung.zeige('Seerr ist nicht verbunden');
  final f = m.seasons.isEmpty && m.type == 'Series' ? app.seerr.detail(m) : Future.value(m);
  final sel = <int>{};
  var uhd = 0, erst = true;
  final neu = ValueNotifier(0), sendet = ValueNotifier(false);
  await zeigeBlatt(
    context, m.name,
    (c) => FutureBuilder(
      future: f,
      builder: (c, s) {
        if (m.type != 'Series') {
          return ListenableBuilder(listenable: neu, builder: (_, _) => Kasten([Auswahl('Qualität', const ['1080p', '4K'], uhd, (i) {
            uhd = i;
            neu.value++;
          })], pad: EdgeInsets.zero));
        }
        if (s.hasError) return Text(App.fehler(s.error!), textAlign: TextAlign.center, style: txt(15, line: 20, color: Farben.of(c).dim));
        if (!s.hasData) return const Padding(padding: EdgeInsets.all(30), child: Center(child: Dreher()));
        final st = s.data!.seasons;
        if (erst) {
          erst = false;
          final frei = st.where((x) => x.status <= 1).firstOrNull;
          if (frei != null) sel.add(frei.number);
          WidgetsBinding.instance.addPostFrameCallback((_) => neu.value++);
        }
        return ListenableBuilder(
          listenable: neu,
          builder: (_, _) => WahlKasten([
            for (final x in st)
              Wahl('Staffel ${x.number}', value: x.status >= 5 ? 'Vorhanden' : x.status == 4 ? 'Teilweise' : x.status >= 2 ? 'Angefragt' : '${x.episodes} Folgen', sel: sel.contains(x.number), onTap: x.status > 1 ? null : () {
                sel.contains(x.number) ? sel.remove(x.number) : sel.add(x.number);
                neu.value++;
              }),
          ], unten: 0),
        );
      },
    ),
    footer: (c) => ListenableBuilder(
      listenable: Listenable.merge([neu, sendet]),
      builder: (_, _) => Knopf(
        m.type != 'Series' ? 'Anfragen' : sel.isEmpty ? 'Staffel wählen' : sel.length == 1 ? '1 Staffel anfragen' : '${sel.length} Staffeln anfragen', icon: 'plus', primary: true, wide: true, busy: sendet.value,
        onTap: m.type == 'Series' && sel.isEmpty ? null : () async {
          sendet.value = true;
          try {
            await app.seerr.request(m, seasons: m.type == 'Series' ? (sel.toList()..sort()) : null, uhd: uhd == 1);
            m.seerr = m.seerr == 4 ? 4 : 2;
            m.requestStatus = 1;
            app.changed();
            app.loadRequests();
            onDone?.call();
            if (c.mounted) Navigator.of(c).pop();
            Meldung.zeige('„${m.name}“ angefragt');
          } catch (e) {
            sendet.value = false;
            Meldung.zeige(App.fehler(e));
          }
        },
      ),
    ),
  );
}
