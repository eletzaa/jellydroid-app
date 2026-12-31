import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/app.dart';
import '../core/downloads.dart';
import '../core/tv.dart';
import '../player/native.dart';
import '../ui/bausteine.dart';
import '../ui/kacheln.dart';
import 'abspielen.dart';
import 'downloads.dart';
import 'einstellungen.dart';
import 'fernseher.dart';
import 'shell.dart';
import 'update.dart';
import 'wege.dart';

class ProfilKnopf extends StatelessWidget {
  const ProfilKnopf({super.key});
  @override
  Widget build(BuildContext context) => Druck(
        label: 'Profil und Einstellungen', scale: Native.glas ? 1.1 : .96, onTap: () => seite(const EinstellungenSeite()),
        child: SizedBox.square(dimension: Mass.tipp, child: Center(child: Avatar(app.jf.userName, 44, image: app.jf.loggedIn ? '${app.jf.url}/Users/${app.jf.userId}/Images/Primary?maxWidth=200' : null))),
      );
}

class StartSeite extends StatelessWidget {
  const StartSeite({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, tv, downloads]),
        builder: (context, _) {
          if (app.offline) {
            return Seite(children: [
              const Kopf('Start', actions: [ProfilKnopf()]),
              const Hinweis('Keine Verbindung. Downloads sind verfügbar.'),
              const DownloadListe(nurFertige: true),
            ]);
          }
          final f = Farben.of(context), cw = app.visible(app.resume), next = app.visible(app.next), neu = app.visible(app.latest);
          if (app.jfOk == false && neu.isEmpty) {
            return Seite(onRefresh: () => app.home(force: true), children: [
              const Kopf('Start', actions: [ProfilKnopf()]),
              Leer('plug', app.jf.loggedIn ? 'Jellyfin ist nicht erreichbar' : 'Nicht bei Jellyfin angemeldet', children: [
                if (app.jf.loggedIn) Knopf('Erneut verbinden', icon: 'reset', primary: true, busy: app.loadingHome, onTap: () => app.refresh(force: true)),
                Knopf(app.jf.loggedIn ? 'Adresse prüfen' : 'Anmelden', icon: 'gear', onTap: () => seite(const KontenSeite())),
              ]),
            ]);
          }
          final h = cw.firstOrNull ?? next.firstOrNull ?? neu.firstOrNull;
          if (h == null) {
            return Seite(onRefresh: () => app.home(force: true), children: [
              const Kopf('Start', actions: [GeraeteKnopf(), ProfilKnopf()]),
              app.jfOk == null || app.loadingHome ? const Padding(padding: EdgeInsets.only(top: 180), child: Center(child: Dreher())) : const Leer('lib', 'Die Mediathek ist leer'),
            ]);
          }
          final rest = cw.skip(1).toList(), folgen = next.where((m) => m.id != h.id).toList();
          return Seite(onRefresh: () => app.home(force: true), oben: false, children: [
            SizedBox(
              height: 500,
              child: Stack(children: [
                Positioned.fill(child: Druck(onTap: () => zeigeDetail(h), label: h.title, scale: 1, child: Titelbild(h.backdrop, ersatz: h.image))),
                Positioned(top: MediaQuery.viewPaddingOf(context).top, left: 0, right: 0, child: const Padding(
                  padding: EdgeInsets.fromLTRB(20, 6, 14, 0),
                  child: GlasGruppe(child: Row(mainAxisAlignment: MainAxisAlignment.end, spacing: 4, children: [GeraeteKnopf(glas: true), ProfilKnopf()])),
                )),
                Positioned(left: 20, right: 20, bottom: 4, child: Schmal(links: true, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(h.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: disp(38, w: FontWeight.w700, line: 42, spacing: -.03, color: f.ink)),
                  if (h.subtitle.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(h.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(15, line: 20, color: f.dim))),
                  if (h.progress > 0) Padding(padding: const EdgeInsets.only(top: 14), child: Restzeit(h)),
                  const SizedBox(height: 16),
                  GlasGruppe(child: Row(spacing: 10, children: [
                    Expanded(child: Knopf(h.progress > 0 ? 'Weiterschauen' : 'Abspielen', icon: 'play', primary: true, wide: true, onTap: () => abspielen(h))),
                    Rund('info', 'Details', size: 48, onTap: () => zeigeDetail(h)),
                  ])),
                ]))),
              ]),
            ),
            const SizedBox(height: 26),
            const UpdateHinweis(),
            if (rest.isNotEmpty) Reihe('Weiterschauen', h: Kachel.hoehe(236), children: [for (final m in rest) Kachel(m, w: 236, fortschritt: true, spielt: true)]),
            if (folgen.isNotEmpty) Reihe('Nächste Folgen', h: Kachel.hoehe(200), children: [for (final m in folgen) Kachel(m, w: 200, spielt: true)]),
            if (tv.connected) const AppReihe(),
            if (neu.isNotEmpty) Reihe('Neu in der Mediathek', h: Kachel.hoehe(200), onTap: () {
              mediathekTeil.value = 0;
              app.wahl.set('sort', 1);
              zuReiter(2);
            }, children: [for (final m in neu) Kachel(m, w: 200)]),
          ]);
        },
      );
}

class Hinweis extends StatelessWidget {
  const Hinweis(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 18), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), decoration: BoxDecoration(color: f.a(.08), borderRadius: BorderRadius.circular(20)),
      child: Row(spacing: 12, children: [Ic('info', size: 20, color: f.ink), Expanded(child: Text(text, style: txt(15, line: 20, color: f.ink)))]),
    );
  }
}
