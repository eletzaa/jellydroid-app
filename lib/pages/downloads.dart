import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/app.dart';
import '../core/downloads.dart';
import '../core/models.dart';
import '../ui/bausteine.dart';
import '../ui/kacheln.dart';
import 'abspielen.dart';
import 'wege.dart';

class DownloadListe extends StatelessWidget {
  const DownloadListe({super.key, this.nurFertige = false});
  final bool nurFertige;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: downloads,
        builder: (context, _) {
          final l = downloads.list.where((d) => !nurFertige || d.done).toList(), f = Farben.of(context);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!nurFertige) const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 14), child: Speicher()),
            if (l.isEmpty) Leer('install', 'Noch keine Downloads', children: [if (!nurFertige) Knopf('Zur Mediathek', icon: 'lib', primary: true, onTap: () => mediathekTeil.value = 0)]),
            for (final d in l)
              Padding(
                key: ValueKey(d.id), padding: const EdgeInsets.fromLTRB(20, 0, 16, 4),
                child: Bildzeile(
                  image: downloads.poster(d) ?? d.media.image, title: d.media.title,
                  sub: [
                    if (d.media.isEpisode) d.media.subtitle else Wahlen.laden[d.quality],
                    switch (d.state) { 'fertig' => gigabytes(d.size), 'fehler' => 'Fehler, tippen für neuen Versuch', 'pause' => 'Angehalten', 'warten' => app.wahl.b('dlw') && !app.wifi ? 'Wartet auf WLAN' : 'Wartet', _ => '${gigabytes(d.got)} von ${gigabytes(d.size)}' },
                  ].join(' · '),
                  onTap: () => d.done ? abspielen(d.media, auf: 'phone') : _tu(d),
                  unter: d.done ? null : Padding(padding: const EdgeInsets.only(top: 7), child: Balken(d.progress, color: Farben.ok, back: f.a(.16))),
                  auf: [if (d.media.played) const Positioned(right: 6, top: 6, child: Gesehen()), if (d.done && d.media.progress > 0) Positioned(left: 8, right: 8, bottom: 8, child: Balken(d.media.progress, color: Farben.weiss, back: Farben.weiss.withValues(alpha: .32)))],
                  right: d.done
                      ? Rund('trash', 'Löschen', size: 40, onTap: () => loeschen(context, d))
                      : Rund(d.state == 'pause' || d.state == 'fehler' ? 'install' : 'pause', d.state == 'pause' ? 'Fortsetzen' : 'Anhalten', size: 40, onTap: () => _tu(d), onLong: () => loeschen(context, d)),
                ),
              ),
          ]);
        },
      );

  void _tu(Download d) => downloads.toggle(d).catchError((Object e) => Meldung.zeige(App.fehler(e)));

  static Future<void> loeschen(BuildContext context, Download d) => zeigeBlatt(context, d.media.title, (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
        Knopf('Download löschen', icon: 'trash', primary: true, wide: true, onTap: () {
          Navigator.of(c).pop();
          downloads.remove(d);
          Meldung.zeige('„${d.media.title}“ gelöscht');
        }),
        Knopf('Behalten', wide: true, onTap: () => Navigator.of(c).pop()),
      ]));
}

/// Belegter Speicher: Jellydroid, anderes, frei.
class Speicher extends StatelessWidget {
  const Speicher({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: downloads,
        builder: (context, _) {
          final f = Farben.of(context), t = downloads.total == 0 ? 1 : downloads.total, u = downloads.used, frei = downloads.free, rest = (t - frei - u).clamp(0, t);
          Widget p(Color? c, String s) => Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [if (c != null) Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: c)), Text(s, style: txt(12, line: 16, color: f.dim, ziffern: true))]);
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16), decoration: BoxDecoration(color: f.a(.07), borderRadius: BorderRadius.circular(26)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: Container(
                  height: 10, color: f.a(.12),
                  child: LayoutBuilder(builder: (_, b) => Row(spacing: 3, children: [
                    Container(width: (b.maxWidth * u / t).clamp(6, b.maxWidth), color: Farben.ok),
                    Container(width: ((b.maxWidth - 9) * rest / t).clamp(0, b.maxWidth - 9 - (b.maxWidth * u / t).clamp(6, b.maxWidth - 9)), color: f.a(.35)),
                  ])),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(alignment: WrapAlignment.spaceBetween, spacing: 10, runSpacing: 4, children: [p(Farben.ok, 'Jellydroid ${gigabytes(u)}'), p(f.a(.35), 'Anderes ${gigabytes(rest)}'), p(null, 'Frei ${gigabytes(frei)}')]),
            ]),
          );
        },
      );
}
