import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/app.dart';
import '../core/downloads.dart';
import '../core/tv.dart';
import '../player/native.dart';
import '../ui/components.dart';
import '../ui/tiles.dart';
import 'downloads.dart';
import 'routes.dart';
import 'settings.dart';
import 'shell.dart';
import 'start_playback.dart';
import 'tv.dart';
import 'update.dart';

class ProfileButton extends StatelessWidget {
  const ProfileButton({super.key});
  @override
  Widget build(BuildContext context) => Pressable(
        label: 'Profil und Einstellungen', scale: Native.glass ? 1.1 : .96, onTap: () => openPage(const SettingsPage()),
        child: SizedBox.square(dimension: Sizes.tapArea, child: Center(child: Avatar(app.jf.userName, 44, image: app.jf.loggedIn ? '${app.jf.url}/Users/${app.jf.userId}/Images/Primary?maxWidth=200' : null))),
      );
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, tv, downloads]),
        builder: (context, _) {
          if (app.offline) {
            return ScrollPage(children: [
              const PageHeader('Start', actions: [ProfileButton()]),
              const NoticeBox('Keine Verbindung. Downloads sind verfügbar.'),
              const DownloadList(doneOnly: true),
            ]);
          }
          final f = Palette.of(context), resume = app.visible(app.resume), next = app.visible(app.next), latest = app.visible(app.latest);
          if (app.jfOk == false && latest.isEmpty) {
            return ScrollPage(onRefresh: () => app.home(force: true), children: [
              const PageHeader('Start', actions: [ProfileButton()]),
              EmptyState('plug', app.jf.loggedIn ? 'Jellyfin ist nicht erreichbar' : 'Nicht bei Jellyfin angemeldet', children: [
                if (app.jf.loggedIn) PillButton('Erneut verbinden', icon: 'reset', primary: true, busy: app.loadingHome, onTap: () => app.refresh(force: true)),
                PillButton(app.jf.loggedIn ? 'Adresse prüfen' : 'Anmelden', icon: 'gear', onTap: () => openPage(const AccountsPage())),
              ]),
            ]);
          }
          final h = resume.firstOrNull ?? next.firstOrNull ?? latest.firstOrNull;
          if (h == null) {
            return ScrollPage(onRefresh: () => app.home(force: true), children: [
              const PageHeader('Start', actions: [DeviceButton(), ProfileButton()]),
              app.jfOk == null || app.loadingHome ? const Padding(padding: EdgeInsets.only(top: 180), child: Center(child: Spinner())) : const EmptyState('lib', 'Die Mediathek ist leer'),
            ]);
          }
          final rest = resume.skip(1).toList(), episodes = next.where((m) => m.id != h.id).toList();
          return ScrollPage(onRefresh: () => app.home(force: true), topInset: false, children: [
            SizedBox(
              height: 500,
              child: Stack(children: [
                Positioned.fill(child: Pressable(onTap: () => openDetail(h), label: h.title, scale: 1, child: HeroImage(h.backdrop, fallback: h.image))),
                Positioned(top: MediaQuery.viewPaddingOf(context).top, left: 0, right: 0, child: const Padding(
                  padding: EdgeInsets.fromLTRB(20, 6, 14, 0),
                  child: GlassGroup(child: Row(mainAxisAlignment: MainAxisAlignment.end, spacing: 4, children: [DeviceButton(glass: true), ProfileButton()])),
                )),
                Positioned(left: 20, right: 20, bottom: 4, child: FormWidth(alignLeft: true, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(h.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: disp(38, w: FontWeight.w700, line: 42, spacing: -.03, color: f.ink)),
                  if (h.subtitle.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(h.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(15, line: 20, color: f.dim))),
                  if (h.progress > 0) Padding(padding: const EdgeInsets.only(top: 14), child: RemainingTime(h)),
                  const SizedBox(height: 16),
                  GlassGroup(child: Row(spacing: 10, children: [
                    Expanded(child: PillButton(h.progress > 0 ? 'Weiterschauen' : 'Abspielen', icon: 'play', primary: true, wide: true, onTap: () => startPlayback(h))),
                    RoundButton('info', 'Details', size: 48, onTap: () => openDetail(h)),
                  ])),
                ]))),
              ]),
            ),
            const SizedBox(height: 26),
            const UpdateNotice(),
            if (rest.isNotEmpty) MediaRow('Weiterschauen', h: MediaTile.heightOf(236), children: [for (final m in rest) MediaTile(m, w: 236, showProgress: true, plays: true)]),
            if (episodes.isNotEmpty) MediaRow('Nächste Folgen', h: MediaTile.heightOf(200), children: [for (final m in episodes) MediaTile(m, w: 200, plays: true)]),
            if (tv.connected) const AppRow(),
            if (latest.isNotEmpty) MediaRow('Neu in der Mediathek', h: MediaTile.heightOf(200), onTap: () {
              librarySection.value = 0;
              app.prefs.set('sort', 1);
              goToTab(2);
            }, children: [for (final m in latest) MediaTile(m, w: 200)]),
          ]);
        },
      );
}

class NoticeBox extends StatelessWidget {
  const NoticeBox(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 18), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), decoration: BoxDecoration(color: f.a(.08), borderRadius: BorderRadius.circular(20)),
      child: Row(spacing: 12, children: [Ic('info', size: 20, color: f.ink), Expanded(child: Text(text, style: txt(15, line: 20, color: f.ink)))]),
    );
  }
}
