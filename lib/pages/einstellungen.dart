import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app.dart';
import '../core/downloads.dart';
import '../core/jellyfin.dart';
import '../core/notify.dart';
import '../core/tv.dart';
import '../player/play.dart';
import '../ui/bausteine.dart';
import 'downloads.dart';
import 'einrichten.dart';
import 'fernseher.dart';
import 'shell.dart';
import 'wege.dart';

class EinstellungenSeite extends StatelessWidget {
  const EinstellungenSeite({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, tv]),
        builder: (context, _) {
          final f = Farben.of(context), an = ['pReq', 'pEp', 'pDl'].where(app.wahl.b).length;
          return Seite(schmal: true, children: [
            const Unterkopf('Einstellungen'),
            Druck(
              onTap: () => profilBlatt(context), scale: .985,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 26),
                child: Row(spacing: 16, children: [
                  Avatar(app.jf.userName, 64, image: app.jf.loggedIn ? '${app.jf.url}/Users/${app.jf.userId}/Images/Primary?maxWidth=200' : null),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(app.jf.loggedIn ? app.jf.userName : 'Nicht angemeldet', style: disp(20, line: 26, color: f.ink)), Text('Jellyfin-Profil', style: txt(13, line: 18, color: f.dim))])),
                  Ic('chevR', size: 14, color: f.a(.5)),
                ]),
              ),
            ),
            Kasten([ChipKasten(const ['System', 'Dunkel', 'Hell'], const ['SYS', 'DARK', 'LIGHT'].indexOf(app.wahl.design), (i) => app.wahl.set('design', const ['SYS', 'DARK', 'LIGHT'][i]))], title: 'Design'),
            Kasten([
              Zeile('Jellyfin', icon: 'play', right: Verbunden(app.jf.loggedIn && app.jfOk != false), onTap: () => seite(const KontenSeite())),
              Zeile('Seerr', icon: 'plus', right: Verbunden(app.seerr.loggedIn && app.srOk != false), onTap: () => seite(const KontenSeite())),
            ], title: 'Konten'),
            Kasten([
              Zeile('Wiedergabe', icon: 'sliders', onTap: () => seite(const WiedergabeSeite())),
              Zeile('Downloads', icon: 'install', value: Wahlen.laden[app.wahl.i('dlq')], onTap: () => seite(const DownloadsEinstellen())),
              Zeile('Mitteilungen', icon: 'bell', value: '$an an', onTap: () => seite(const MitteilungenSeite())),
              if (app.hidden.isNotEmpty) Zeile('Ausgeblendete Titel', icon: 'eyeoff', value: '${app.hidden.length}', onTap: () => zeigeBlatt(context, 'Ausgeblendete Titel', (c) => Knopf('Wieder anzeigen', icon: 'reset', primary: true, wide: true, onTap: () {
                    app.unhideAll();
                    Navigator.of(c).pop();
                  }))),
            ], title: 'App'),
            Kasten([
              if (tv.paired) Zeile(tv.name, icon: 'tv', value: tv.connected ? (tv.on ? 'An' : 'Aus') : 'Nicht erreichbar', onTap: () => seite(const TvEinstellungen())),
              Zeile(tv.paired ? 'Anderen Fernseher verbinden' : 'Fernseher hinzufügen', icon: 'plus', onTap: fernseherKoppeln),
            ], title: 'Fernseher'),
            Kasten([
              const Zeile('Version', value: appVersion),
              Zeile('Quellcode', onTap: () => launchUrl(Uri.parse('https://github.com/eletzaa/jellydroidtv'), mode: LaunchMode.externalApplication).ignore()),
              Zeile('Lizenzen', onTap: () => seite(const LizenzenSeite())),
            ], title: 'Info'),
          ]);
        },
      );
}

Future<void> profilBlatt(BuildContext context) => zeigeBlatt(context, 'Profil', (c) => FutureBuilder(
      future: app.jf.publicUsers().catchError((_) => <(String, String, bool)>[]),
      builder: (c, s) {
        final f = Farben.of(c), l = [if (!(s.data ?? []).any((u) => u.$1 == app.jf.userId) && app.jf.loggedIn) (app.jf.userId!, app.jf.userName, true), ...?s.data];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Wrap(alignment: WrapAlignment.spaceEvenly, spacing: 14, runSpacing: 16, children: [
              for (final (id, name, _) in l)
                Druck(
                  label: name, selected: id == app.jf.userId,
                  onTap: () {
                    Navigator.of(c).pop();
                    if (id != app.jf.userId) seite(AnmeldenSeite(benutzer: name));
                  },
                  child: Column(spacing: 8, children: [
                    Container(padding: const EdgeInsets.all(3), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(width: 3, color: id == app.jf.userId ? Farben.ok : const Color(0x00000000))), child: Avatar(name, 64, image: '${app.jf.url}/Users/$id/Images/Primary?maxWidth=200')),
                    Text(name, style: txt(13, line: 18, color: f.ink)),
                  ]),
                ),
            ]),
          ),
          Knopf('Mit anderem Profil anmelden', icon: 'plus', wide: true, onTap: () {
            Navigator.of(c).pop();
            seite(const AnmeldenSeite());
          }),
        ]);
      },
    ));

class KontenSeite extends StatefulWidget {
  const KontenSeite({super.key});
  @override
  State<KontenSeite> createState() => _KontenSeiteState();
}

class _KontenSeiteState extends State<KontenSeite> {
  late final _jf = TextEditingController(text: app.jf.url), _sr = TextEditingController(text: app.seerr.url);
  bool _prueft = false;

  Future<void> _speichern(bool jellyfin) async {
    setState(() => _prueft = true);
    try {
      if (jellyfin) {
        await app.jf.probe(_jf.text);
        _jf.text = app.jf.url;
        if (!app.jf.loggedIn && mounted) await seite(const AnmeldenSeite());
      } else {
        if (_sr.text.trim().isEmpty) {
          await app.seerr.logout();
        } else {
          await app.seerr.probe(_sr.text);
          _sr.text = app.seerr.url;
          if (!app.seerr.loggedIn) await seerrAnmelden();
        }
      }
      Meldung.zeige('Gespeichert');
    } on FormatException {
      Meldung.zeige(jellyfin ? 'Unter der Adresse antwortet kein Jellyfin' : 'Unter der Adresse antwortet kein Seerr');
    } catch (e) {
      Meldung.zeige(App.fehler(e));
    }
    if (mounted) setState(() => _prueft = false);
    app.refresh(force: true);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) => Seite(schmal: true, children: [
          const Unterkopf('Konten'),
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 14), child: Feld(label: 'Jellyfin', controller: _jf, hint: 'https://', adresse: true, action: TextInputAction.done, onChanged: (_) => setState(() {}), onDone: (_) => _speichern(true))),
          Kasten([
            Zeile('Angemeldet als', value: app.jf.loggedIn ? app.jf.userName : 'Niemand', onTap: () => app.jf.loggedIn ? profilBlatt(context) : seite(const AnmeldenSeite())),
            Zeile('Verbindung', right: Verbunden(app.jf.loggedIn && app.jfOk != false), onTap: () => app.home(force: true)),
          ]),
          if (_jf.text.trim() != app.jf.url) Padding(padding: const EdgeInsets.only(bottom: 26), child: Center(child: Knopf('Adresse speichern', icon: 'check', primary: true, busy: _prueft, onTap: () => _speichern(true)))),
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 14), child: Feld(label: 'Seerr', controller: _sr, hint: 'https://', adresse: true, action: TextInputAction.done, onChanged: (_) => setState(() {}), onDone: (_) => _speichern(false))),
          Kasten([Zeile('Verbindung', right: Verbunden(app.seerr.loggedIn && app.srOk != false), onTap: () => app.discover(force: true))]),
          if (_sr.text.trim() != app.seerr.url || (!app.seerr.loggedIn && _sr.text.isNotEmpty))
            Padding(padding: const EdgeInsets.only(bottom: 26), child: Center(child: Knopf(_sr.text.trim() == app.seerr.url ? 'Bei Seerr anmelden' : 'Adresse speichern', icon: 'check', primary: true, busy: _prueft, onTap: () => _speichern(false)))),
          Center(child: Knopf('Abmelden', icon: 'close', onTap: () => zeigeBlatt(context, 'Abmelden', (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
                Knopf('Abmelden', icon: 'close', primary: true, wide: true, onTap: () async {
                  Navigator.of(c).pop();
                  if (play.active) await play.stop();
                  await app.logout();
                }),
                if (downloads.list.isNotEmpty) Knopf('Abmelden und Downloads löschen', icon: 'trash', wide: true, onTap: () async {
                  Navigator.of(c).pop();
                  if (play.active) await play.stop();
                  await downloads.removeAll();
                  await app.logout();
                }),
              ])))),
        ]),
      );
}

class WiedergabeSeite extends StatelessWidget {
  const WiedergabeSeite({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          Widget d(String k, String t, List<String> o) => Auswahl(t, o, app.wahl.i(k), (i) => app.wahl.set(k, i));
          Widget s(String k, String t) => Schalter(t, app.wahl.b(k), (v) => app.wahl.set(k, v));
          return Seite(schmal: true, children: [
            const Unterkopf('Wiedergabe'),
            Kasten([d('wifi', 'Im WLAN', Wahlen.wege), d('cell', 'Mobilfunk', Wahlen.wege), d('castq', 'Beim Übertragen', Wahlen.wege)], title: 'Qualität'),
            Kasten([d('lang', 'Ton', Wahlen.ton), d('sub', 'Untertitel', Wahlen.untertitel)], title: 'Sprache'),
            Kasten([s('next', 'Nächste Folge automatisch'), s('intro', 'Intro automatisch überspringen'), s('pip', 'Bild in Bild')], title: 'Ablauf'),
          ]);
        },
      );
}

class DownloadsEinstellen extends StatelessWidget {
  const DownloadsEinstellen({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          Widget s(String k, String t) => Schalter(t, app.wahl.b(k), (v) => app.wahl.set(k, v));
          return Seite(schmal: true, children: [
            const Unterkopf('Downloads'),
            Kasten([Auswahl('Qualität', Wahlen.laden, app.wahl.i('dlq'), (i) => app.wahl.set('dlq', i)), s('dlw', 'Nur im WLAN laden')]),
            Kasten([s('auto', 'Nächste 3 Folgen automatisch laden'), s('del', 'Gesehene Folgen löschen')], title: 'Serien'),
            Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 10), child: Text('Speicher', style: disp(17, line: 22, color: Farben.of(context).ink))),
            const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 26), child: Speicher()),
          ]);
        },
      );
}

/// Schalter für Mitteilungen. Beim Einschalten fragt das System nach der Erlaubnis.
class MitteilungenListe extends StatelessWidget {
  const MitteilungenListe({super.key, this.alle = true});
  final bool alle;
  static Future<void> setze(String k, bool v) async {
    if (v && !await Notify.ask()) {
      Meldung.zeige('Mitteilungen sind in den Einstellungen des Handys gesperrt');
      return;
    }
    app.wahl.set(k, v);
    Notify.plan().ignore();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) => Kasten([
          Schalter('Anfrage ist verfügbar', app.wahl.b('pReq'), (v) => setze('pReq', v), icon: 'check'),
          Schalter('Neue Folge einer Serie', app.wahl.b('pEp'), (v) => setze('pEp', v), icon: 'play'),
          if (alle) Schalter('Download fertig', app.wahl.b('pDl'), (v) => setze('pDl', v), icon: 'install'),
        ], pad: EdgeInsets.symmetric(horizontal: alle ? Mass.rand : 0)),
      );
}

class MitteilungenSeite extends StatelessWidget {
  const MitteilungenSeite({super.key});
  @override
  Widget build(BuildContext context) => const Seite(schmal: true, children: [Unterkopf('Mitteilungen'), MitteilungenListe()]);
}

class LizenzenSeite extends StatefulWidget {
  const LizenzenSeite({super.key});
  @override
  State<LizenzenSeite> createState() => _LizenzenSeiteState();
}

class _LizenzenSeiteState extends State<LizenzenSeite> {
  final _p = <String, List<LicenseEntry>>{};
  @override
  void initState() {
    super.initState();
    LicenseRegistry.licenses.forEach((e) {
      for (final p in e.packages) {
        (_p[p] ??= []).add(e);
      }
    }).then((_) => mounted ? setState(() {}) : null);
  }

  @override
  Widget build(BuildContext context) {
    final k = _p.keys.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return Seite(schmal: true, children: [
      const Unterkopf('Lizenzen'),
      const Kasten([Zeile('Jellydroid', value: 'GPL-3.0')]),
      if (k.isNotEmpty) Kasten([for (final p in k) Zeile(p, onTap: () => zeigeBlatt(context, p, (c) => Text(_p[p]!.map((e) => e.paragraphs.map((x) => x.text).join('\n\n')).join('\n\n\n'), style: txt(13, line: 18, color: Farben.of(c).dim))))]),
    ]);
  }
}
