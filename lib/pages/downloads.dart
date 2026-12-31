import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/app.dart';
import '../core/downloads.dart';
import '../core/models.dart';
import '../ui/components.dart';
import '../ui/tiles.dart';
import 'routes.dart';
import 'start_playback.dart';

class DownloadList extends StatelessWidget {
  const DownloadList({super.key, this.doneOnly = false});
  final bool doneOnly;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: downloads,
        builder: (context, _) {
          final l = downloads.list.where((d) => !doneOnly || d.done).toList(), f = Palette.of(context);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!doneOnly) const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 14), child: StorageBar()),
            if (l.isEmpty) EmptyState('install', 'Noch keine Downloads', children: [if (!doneOnly) PillButton('Zur Mediathek', icon: 'lib', primary: true, onTap: () => librarySection.value = 0)]),
            for (final d in l)
              Padding(
                key: ValueKey(d.id), padding: const EdgeInsets.fromLTRB(20, 0, 16, 4),
                child: ImageRow(
                  image: downloads.poster(d) ?? d.media.image, title: d.media.title,
                  sub: [
                    if (d.media.isEpisode) d.media.subtitle else Preferences.downloadQualities[d.quality],
                    switch (d.state) { 'done' => gigabytes(d.size), 'failed' => 'Fehler, tippen für neuen Versuch', 'paused' => 'Angehalten', 'waiting' => app.prefs.b('dlw') && !app.wifi ? 'Wartet auf WLAN' : 'Wartet', _ => '${gigabytes(d.got)} von ${gigabytes(d.size)}' },
                  ].join(' · '),
                  onTap: () => d.done ? startPlayback(d.media, on: 'phone') : _toggle(d),
                  below: d.done ? null : Padding(padding: const EdgeInsets.only(top: 7), child: ProgressLine(d.progress, color: Palette.ok, back: f.a(.16))),
                  overlays: [if (d.media.played) const Positioned(right: 6, top: 6, child: WatchedMark()), if (d.done && d.media.progress > 0) Positioned(left: 8, right: 8, bottom: 8, child: ProgressLine(d.media.progress, color: Palette.white, back: Palette.white.withValues(alpha: .32)))],
                  right: d.done
                      ? RoundButton('trash', 'Löschen', size: 40, onTap: () => confirmDelete(context, d))
                      : RoundButton(d.state == 'paused' || d.state == 'failed' ? 'install' : 'pause', d.state == 'paused' ? 'Fortsetzen' : 'Anhalten', size: 40, onTap: () => _toggle(d), onLong: () => confirmDelete(context, d)),
                ),
              ),
          ]);
        },
      );

  void _toggle(Download d) => downloads.toggle(d).catchError((Object e) => Notice.show(App.errorText(e)));

  static Future<void> confirmDelete(BuildContext context, Download d) => showSheet(context, d.media.title, (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
        PillButton('Download löschen', icon: 'trash', primary: true, wide: true, onTap: () {
          Navigator.of(c).pop();
          downloads.remove(d);
          Notice.show('„${d.media.title}“ gelöscht');
        }),
        PillButton('Behalten', wide: true, onTap: () => Navigator.of(c).pop()),
      ]));
}

/// Used storage: Jellydroid, other, free.
class StorageBar extends StatelessWidget {
  const StorageBar({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: downloads,
        builder: (context, _) {
          final f = Palette.of(context), t = downloads.total == 0 ? 1 : downloads.total, u = downloads.used, free = downloads.free, rest = (t - free - u).clamp(0, t);
          Widget p(Color? c, String s) => Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [if (c != null) Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: c)), Text(s, style: txt(12, line: 16, color: f.dim, tabular: true))]);
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16), decoration: BoxDecoration(color: f.a(.07), borderRadius: BorderRadius.circular(26)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: Container(
                  height: 10, color: f.a(.12),
                  child: LayoutBuilder(builder: (_, b) => Row(spacing: 3, children: [
                    Container(width: (b.maxWidth * u / t).clamp(6, b.maxWidth), color: Palette.ok),
                    Container(width: ((b.maxWidth - 9) * rest / t).clamp(0, b.maxWidth - 9 - (b.maxWidth * u / t).clamp(6, b.maxWidth - 9)), color: f.a(.35)),
                  ])),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(alignment: WrapAlignment.spaceBetween, spacing: 10, runSpacing: 4, children: [p(Palette.ok, 'Jellydroid ${gigabytes(u)}'), p(f.a(.35), 'Anderes ${gigabytes(rest)}'), p(null, 'Frei ${gigabytes(free)}')]),
            ]),
          );
        },
      );
}
