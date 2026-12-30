import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/app.dart';
import '../core/models.dart';
import '../ui/bausteine.dart';
import '../ui/kacheln.dart';
import 'abspielen.dart';
import 'downloads.dart';
import 'entdecken.dart';
import 'shell.dart';
import 'start.dart';
import 'wege.dart';

const _teile = ['Filme', 'Serien', 'Sammlungen', 'Merkliste', 'Downloads'];
const _typ = ['Movie', 'Series', 'BoxSet', 'Movie,Series'];

String _unter(Media m) => [if (m.year != null) '${m.year}', if (m.type == 'Movie' && m.runtime.inMinutes > 0) '${m.runtime.inMinutes} Min', if (m.type == 'Series' && (m.childCount ?? 0) > 0) m.childCount == 1 ? '1 Staffel' : '${m.childCount} Staffeln'].join(' · ');

class MediathekSeite extends StatefulWidget {
  const MediathekSeite({super.key});
  @override
  State<MediathekSeite> createState() => _MediathekSeiteState();
}

class _MediathekSeiteState extends State<MediathekSeite> {
  List<Media>? _l;
  int _anzahl = 0, _lauf = 0;
  bool _mehr = false;
  String? _fehler;
  late String _stand = '';

  String get _soll => '${mediathekTeil.value} ${app.wahl.i('sort')} ${app.wahl.b('unseen')} ${app.jf.userId} ${app.offline}';

  @override
  void initState() {
    super.initState();
    mediathekTeil.addListener(_pruefe);
    app.addListener(_pruefe);
    _pruefe();
  }

  @override
  void dispose() {
    mediathekTeil.removeListener(_pruefe);
    app.removeListener(_pruefe);
    super.dispose();
  }

  void _pruefe() {
    if (_stand == _soll) return;
    _stand = _soll;
    _l = null;
    if (mounted && context.findRenderObject() != null) setState(() {});
    _lade();
  }

  Future<void> _lade({bool weiter = false}) async {
    final t = mediathekTeil.value;
    if (t == 4 || app.offline || !app.jf.loggedIn) return;
    if (weiter && (_mehr || _l == null || _l!.length >= _anzahl)) return;
    final run = weiter ? _lauf : ++_lauf;
    _mehr = true;
    try {
      final (l, n) = await app.jf.library(_typ[t], sort: t == 2 ? 0 : app.wahl.i('sort'), unseen: t < 2 && app.wahl.b('unseen'), favorites: t == 3, start: weiter ? _l!.length : 0);
      if (!mounted || run != _lauf) return;
      setState(() {
        _l = weiter ? [..._l!, ...l] : l;
        _anzahl = n;
        _fehler = null;
      });
    } catch (e) {
      if (mounted && run == _lauf) setState(() => _fehler = App.fehler(e));
    } finally {
      if (run == _lauf) _mehr = false;
    }
  }

  void _sortieren() => zeigeBlatt(context, 'Sortieren', (c) => ListenableBuilder(
        listenable: app,
        builder: (_, _) => Column(children: [
          WahlKasten([
            for (final (i, s) in Wahlen.sortierung.indexed)
              Wahl(s, sel: app.wahl.i('sort') == i, onTap: () {
                app.wahl.set('sort', i);
                Navigator.of(c).pop();
              }),
          ]),
          if (mediathekTeil.value < 2) Kasten([Schalter('Nur Ungesehenes', app.wahl.b('unseen'), (v) => app.wahl.set('unseen', v))], pad: EdgeInsets.zero),
        ]),
      ));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, mediathekTeil]),
        builder: (context, _) {
          final f = Farben.of(context), t = mediathekTeil.value, extra = t == 3 ? app.markedMissing : const <Media>[], l = [...extra, ...?_l];
          return NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 900) _lade(weiter: true);
              return false;
            },
            child: Seite(onRefresh: _lade, children: [
              Kopf('Mediathek', actions: [Rund('search', 'Suchen', onTap: () => seite(const SucheSeite())), const GeraeteKnopf(), const ProfilKnopf()]),
              Chips(_teile, t, (i) => mediathekTeil.value = i),
              if (t == 4)
                const DownloadListe()
              else if (app.offline)
                Leer('plug', 'Keine Verbindung', children: [Knopf('Zu den Downloads', icon: 'install', primary: true, onTap: () => mediathekTeil.value = 4)])
              else if (_fehler != null && l.isEmpty)
                Leer('plug', _fehler!, children: [Knopf('Erneut versuchen', icon: 'reset', primary: true, onTap: _lade)])
              else if (_l == null)
                const Padding(padding: EdgeInsets.only(top: 140), child: Center(child: Dreher()))
              else ...[
                if (t != 2)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Druck(onTap: _sortieren, label: 'Sortieren', child: SizedBox(height: Mass.tipp, child: Row(spacing: 8, children: [Text(Wahlen.sortierung[app.wahl.i('sort')], style: disp(15, w: FontWeight.w500, line: 20, color: f.ink)), const Winkel(false, size: 24)]))),
                      Text('${_anzahl + extra.length} Titel${t < 2 && app.wahl.b('unseen') ? ' ungesehen' : ''}', style: txt(13, line: 18, color: f.dim, ziffern: true)),
                    ]),
                  ),
                if (l.isEmpty)
                  t == 3 ? Leer('mark', 'Die Merkliste ist leer', children: [Knopf('Entdecken', icon: 'compass', primary: true, onTap: () => zuReiter(1))]) : Leer(t == 2 ? 'lib' : 'check', t == 2 ? 'Keine Sammlungen' : app.wahl.b('unseen') ? 'Alles gesehen' : 'Nichts gefunden')
                else
                  Raster([for (final m in l) t == 2 ? Kachel(m, sub: (m.childCount ?? 0) > 0 ? '${m.childCount} Titel' : ' ', onTap: () => seite(SammlungSeite(m))) : Kachel(m, sub: m.isSeerr ? null : _unter(m))]),
              ],
            ]),
          );
        },
      );
}

/// Zwei Spalten, auf breiten Geräten mehr.
class Raster extends StatelessWidget {
  const Raster(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, b) {
        final n = (b.maxWidth / 200).round().clamp(2, 6), w = (b.maxWidth - 40 - (n - 1) * 12) / n;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            for (var i = 0; i < children.length; i += n)
              Padding(padding: const EdgeInsets.only(bottom: 20), child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [for (final c in children.skip(i).take(n)) SizedBox(width: w, child: c)])),
          ]),
        );
      });
}

class SammlungSeite extends StatefulWidget {
  const SammlungSeite(this.m, {super.key});
  final Media m;
  @override
  State<SammlungSeite> createState() => _SammlungSeiteState();
}

class _SammlungSeiteState extends State<SammlungSeite> {
  late final _f = app.jf.boxItems(widget.m.id);
  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _f,
        builder: (context, s) => Seite(children: [
          Unterkopf(widget.m.name, right: const GeraeteKnopf()),
          if (s.hasError) Leer('plug', App.fehler(s.error!)) else if (!s.hasData) const Padding(padding: EdgeInsets.only(top: 140), child: Center(child: Dreher())) else Raster([for (final m in s.data!) Kachel(m, sub: _unter(m))]),
        ]),
      );
}
