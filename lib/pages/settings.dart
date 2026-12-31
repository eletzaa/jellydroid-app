import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app.dart';
import '../core/downloads.dart';
import '../core/jellyfin.dart';
import '../core/notify.dart';
import '../core/tv.dart';
import '../player/play.dart';
import '../ui/components.dart';
import 'downloads.dart';
import 'routes.dart';
import 'setup.dart';
import 'shell.dart';
import 'tv.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, tv]),
        builder: (context, _) {
          final f = Palette.of(context), count = ['pReq', 'pEp', 'pDl'].where(app.prefs.b).length;
          return ScrollPage(narrow: true, children: [
            const SubpageHeader('Einstellungen'),
            Pressable(
              onTap: () => showProfileSheet(context), scale: .985,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 26),
                child: Row(spacing: 16, children: [
                  Avatar(app.jf.userName, 64, image: app.jf.loggedIn ? '${app.jf.url}/Users/${app.jf.userId}/Images/Primary?maxWidth=200' : null),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(app.jf.loggedIn ? app.jf.userName : 'Nicht angemeldet', style: disp(20, line: 26, color: f.ink)), Text('Jellyfin-Profil', style: txt(13, line: 18, color: f.dim))])),
                  Ic('chevR', size: 14, color: f.a(.5)),
                ]),
              ),
            ),
            RowBox([ChipBox(const ['System', 'Dunkel', 'Hell'], const ['SYS', 'DARK', 'LIGHT'].indexOf(app.prefs.design), (i) => app.prefs.set('design', const ['SYS', 'DARK', 'LIGHT'][i]))], title: 'Design'),
            RowBox([
              ListRow('Jellyfin', icon: 'play', right: ConnectionStatus(app.jf.loggedIn && app.jfOk != false), onTap: () => openPage(const AccountsPage())),
              ListRow('Seerr', icon: 'plus', right: ConnectionStatus(app.seerr.loggedIn && app.seerrOk != false), onTap: () => openPage(const AccountsPage())),
            ], title: 'Konten'),
            RowBox([
              ListRow('Wiedergabe', icon: 'sliders', onTap: () => openPage(const PlaybackSettingsPage())),
              ListRow('Downloads', icon: 'install', value: Preferences.downloadQualities[app.prefs.i('dlq')], onTap: () => openPage(const DownloadSettings())),
              ListRow('Mitteilungen', icon: 'bell', value: '$count an', onTap: () => openPage(const NotificationsPage())),
              if (app.hidden.isNotEmpty) ListRow('Ausgeblendete Titel', icon: 'eyeoff', value: '${app.hidden.length}', onTap: () => showSheet(context, 'Ausgeblendete Titel', (c) => PillButton('Wieder anzeigen', icon: 'reset', primary: true, wide: true, onTap: () {
                    app.unhideAll();
                    Navigator.of(c).pop();
                  }))),
            ], title: 'App'),
            RowBox([
              if (tv.paired) ListRow(tv.name, icon: 'tv', value: tv.connected ? (tv.on ? 'An' : 'Aus') : 'Nicht erreichbar', onTap: () => openPage(const TvSettings())),
              ListRow(tv.paired ? 'Anderen Fernseher verbinden' : 'Fernseher hinzufügen', icon: 'plus', onTap: openTvPairing),
            ], title: 'Fernseher'),
            RowBox([
              const ListRow('Version', value: appVersion),
              ListRow('Quellcode', onTap: () => launchUrl(Uri.parse('https://github.com/eletzaa/jellydroidtv'), mode: LaunchMode.externalApplication).ignore()),
              ListRow('Lizenzen', onTap: () => openPage(const LicensesPage())),
            ], title: 'Info'),
          ]);
        },
      );
}

Future<void> showProfileSheet(BuildContext context) => showSheet(context, 'Profil', (c) => FutureBuilder(
      future: app.jf.publicUsers().catchError((_) => <(String, String, bool)>[]),
      builder: (c, s) {
        final f = Palette.of(c), l = [if (!(s.data ?? []).any((u) => u.$1 == app.jf.userId) && app.jf.loggedIn) (app.jf.userId!, app.jf.userName, true), ...?s.data];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Wrap(alignment: WrapAlignment.spaceEvenly, spacing: 14, runSpacing: 16, children: [
              for (final (id, name, _) in l)
                Pressable(
                  label: name, selected: id == app.jf.userId,
                  onTap: () {
                    Navigator.of(c).pop();
                    if (id != app.jf.userId) openPage(SignInPage(user: name));
                  },
                  child: Column(spacing: 8, children: [
                    Container(padding: const EdgeInsets.all(3), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(width: 3, color: id == app.jf.userId ? Palette.ok : const Color(0x00000000))), child: Avatar(name, 64, image: '${app.jf.url}/Users/$id/Images/Primary?maxWidth=200')),
                    Text(name, style: txt(13, line: 18, color: f.ink)),
                  ]),
                ),
            ]),
          ),
          PillButton('Mit anderem Profil anmelden', icon: 'plus', wide: true, onTap: () {
            Navigator.of(c).pop();
            openPage(const SignInPage());
          }),
        ]);
      },
    ));

class AccountsPage extends StatefulWidget {
  const AccountsPage({super.key});
  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  late final _jf = TextEditingController(text: app.jf.url), _sr = TextEditingController(text: app.seerr.url);
  bool _checking = false;

  Future<void> _save(bool jellyfin) async {
    setState(() => _checking = true);
    try {
      if (jellyfin) {
        await app.jf.probe(_jf.text);
        _jf.text = app.jf.url;
        if (!app.jf.loggedIn && mounted) await openPage(const SignInPage());
      } else {
        if (_sr.text.trim().isEmpty) {
          await app.seerr.logout();
        } else {
          await app.seerr.probe(_sr.text);
          _sr.text = app.seerr.url;
          if (!app.seerr.loggedIn) await signInToSeerr();
        }
      }
      Notice.show('Gespeichert');
    } on FormatException {
      Notice.show(jellyfin ? 'Unter der Adresse antwortet kein Jellyfin' : 'Unter der Adresse antwortet kein Seerr');
    } catch (e) {
      Notice.show(App.errorText(e));
    }
    if (mounted) setState(() => _checking = false);
    app.refresh(force: true);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) => ScrollPage(narrow: true, children: [
          const SubpageHeader('Konten'),
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 14), child: InputField(label: 'Jellyfin', controller: _jf, hint: 'https://', address: true, action: TextInputAction.done, onChanged: (_) => setState(() {}), onDone: (_) => _save(true))),
          RowBox([
            ListRow('Angemeldet als', value: app.jf.loggedIn ? app.jf.userName : 'Niemand', onTap: () => app.jf.loggedIn ? showProfileSheet(context) : openPage(const SignInPage())),
            ListRow('Verbindung', right: ConnectionStatus(app.jf.loggedIn && app.jfOk != false), onTap: () => app.home(force: true)),
          ]),
          if (_jf.text.trim() != app.jf.url) Padding(padding: const EdgeInsets.only(bottom: 26), child: Center(child: PillButton('Adresse speichern', icon: 'check', primary: true, busy: _checking, onTap: () => _save(true)))),
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 14), child: InputField(label: 'Seerr', controller: _sr, hint: 'https://', address: true, action: TextInputAction.done, onChanged: (_) => setState(() {}), onDone: (_) => _save(false))),
          RowBox([ListRow('Verbindung', right: ConnectionStatus(app.seerr.loggedIn && app.seerrOk != false), onTap: () => app.discover(force: true))]),
          if (_sr.text.trim() != app.seerr.url || (!app.seerr.loggedIn && _sr.text.isNotEmpty))
            Padding(padding: const EdgeInsets.only(bottom: 26), child: Center(child: PillButton(_sr.text.trim() == app.seerr.url ? 'Bei Seerr anmelden' : 'Adresse speichern', icon: 'check', primary: true, busy: _checking, onTap: () => _save(false)))),
          Center(child: PillButton('Abmelden', icon: 'close', onTap: () => showSheet(context, 'Abmelden', (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
                PillButton('Abmelden', icon: 'close', primary: true, wide: true, onTap: () async {
                  Navigator.of(c).pop();
                  if (play.active) await play.stop();
                  await app.logout();
                }),
                if (downloads.list.isNotEmpty) PillButton('Abmelden und Downloads löschen', icon: 'trash', wide: true, onTap: () async {
                  Navigator.of(c).pop();
                  if (play.active) await play.stop();
                  await downloads.removeAll();
                  await app.logout();
                }),
              ])))),
        ]),
      );
}

class PlaybackSettingsPage extends StatelessWidget {
  const PlaybackSettingsPage({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          Widget d(String k, String t, List<String> o) => Dropdown(t, o, app.prefs.i(k), (i) => app.prefs.set(k, i));
          Widget s(String k, String t) => ToggleRow(t, app.prefs.b(k), (v) => app.prefs.set(k, v));
          return ScrollPage(narrow: true, children: [
            const SubpageHeader('Wiedergabe'),
            RowBox([d('wifi', 'Im WLAN', Preferences.qualities), d('cell', 'Mobilfunk', Preferences.qualities), d('castq', 'Beim Übertragen', Preferences.qualities)], title: 'Qualität'),
            RowBox([d('lang', 'Ton', Preferences.audioLanguages), d('sub', 'Untertitel', Preferences.subtitleModes)], title: 'Sprache'),
            RowBox([s('next', 'Nächste Folge automatisch'), s('intro', 'Intro automatisch überspringen'), s('pip', 'Bild in Bild')], title: 'Ablauf'),
          ]);
        },
      );
}

class DownloadSettings extends StatelessWidget {
  const DownloadSettings({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          Widget s(String k, String t) => ToggleRow(t, app.prefs.b(k), (v) => app.prefs.set(k, v));
          return ScrollPage(narrow: true, children: [
            const SubpageHeader('Downloads'),
            RowBox([Dropdown('Qualität', Preferences.downloadQualities, app.prefs.i('dlq'), (i) => app.prefs.set('dlq', i)), s('dlw', 'Nur im WLAN laden')]),
            RowBox([s('auto', 'Nächste 3 Folgen automatisch laden'), s('del', 'Gesehene Folgen löschen')], title: 'Serien'),
            Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 10), child: Text('Speicher', style: disp(17, line: 22, color: Palette.of(context).ink))),
            const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 26), child: StorageBar()),
          ]);
        },
      );
}

/// Switches for notifications. Turning one on makes the system ask for permission.
class NotificationSettings extends StatelessWidget {
  const NotificationSettings({super.key, this.all = true});
  final bool all;
  static Future<void> choose(String k, bool v) async {
    if (v && !await Notify.ask()) {
      Notice.show('Mitteilungen sind in den Einstellungen des Handys gesperrt');
      return;
    }
    app.prefs.set(k, v);
    Notify.plan().ignore();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) => RowBox([
          ToggleRow('Anfrage ist verfügbar', app.prefs.b('pReq'), (v) => choose('pReq', v), icon: 'check'),
          ToggleRow('Neue Folge einer Serie', app.prefs.b('pEp'), (v) => choose('pEp', v), icon: 'play'),
          if (all) ToggleRow('Download fertig', app.prefs.b('pDl'), (v) => choose('pDl', v), icon: 'install'),
        ], pad: EdgeInsets.symmetric(horizontal: all ? Sizes.margin : 0)),
      );
}

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});
  @override
  Widget build(BuildContext context) => const ScrollPage(narrow: true, children: [SubpageHeader('Mitteilungen'), NotificationSettings()]);
}

class LicensesPage extends StatefulWidget {
  const LicensesPage({super.key});
  @override
  State<LicensesPage> createState() => _LicensesPageState();
}

class _LicensesPageState extends State<LicensesPage> {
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
    return ScrollPage(narrow: true, children: [
      const SubpageHeader('Lizenzen'),
      const RowBox([ListRow('Jellydroid', value: 'GPL-3.0')]),
      if (k.isNotEmpty) RowBox([for (final p in k) ListRow(p, onTap: () => showSheet(context, p, (c) => Text(_p[p]!.map((e) => e.paragraphs.map((x) => x.text).join('\n\n')).join('\n\n\n'), style: txt(13, line: 18, color: Palette.of(c).dim))))]),
    ]);
  }
}
