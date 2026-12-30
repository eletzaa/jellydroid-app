import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/app.dart';
import '../core/models.dart';
import '../ui/bausteine.dart';
import '../ui/liquid.dart';
import '../ui/kacheln.dart';
import 'abspielen.dart';
import 'anfragen.dart';
import 'shell.dart';
import 'start.dart';
import 'wege.dart';

class EntdeckenSeite extends StatefulWidget {
  const EntdeckenSeite({super.key});
  @override
  State<EntdeckenSeite> createState() => _EntdeckenSeiteState();
}

class _EntdeckenSeiteState extends State<EntdeckenSeite> {
  int _art = 0;

  List<Media> _f(List<Media> l) => app.visible(l).where((m) => _art == 0 || (_art == 2) == m.isSeries).toList();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final f = Farben.of(context);
          if (app.offline) return Seite(children: [const Kopf('Entdecken', actions: [ProfilKnopf()]), Leer('plug', 'Keine Verbindung', children: [Knopf('Zu den Downloads', icon: 'install', primary: true, onTap: zuDownloads)])]);
          final rows = <Widget>[];
          void add(String t, List<Media> l, {double w = 200, VoidCallback? onTap}) {
            final x = _f(l);
            if (x.isNotEmpty) rows.add(Reihe(t, h: Kachel.hoehe(w), onTap: onTap, children: [for (final m in x) Kachel(m, w: w)]));
          }

          if (app.seerr.loggedIn) {
            add('Beliebt', app.trending, w: 280);
            add('Deine Anfragen', app.requests, onTap: () => seite(const AnfragenSeite()));
            app.onService.forEach((n, l) => add('Neu bei $n', l));
            add('Beliebte Filme', app.movies);
            add('Beliebte Serien', app.series);
          } else {
            add('Neu in deiner Mediathek', app.latest, w: 280);
          }
          for (final (n, l) in app.genreRows) {
            add(n, l);
          }
          return Seite(onRefresh: () => app.discover(force: true), children: [
            const Kopf('Entdecken', actions: [GeraeteKnopf(), ProfilKnopf()]),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Druck(
                onTap: () => seite(const SucheSeite()), scale: .985, label: 'Suchen',
                child: Griff(
                  r: 24, flach: BoxDecoration(color: f.a(.08), borderRadius: BorderRadius.circular(24), border: Border.all(color: f.a(.2))),
                  child: Container(height: 48, padding: const EdgeInsets.symmetric(horizontal: 18), child: Row(spacing: 12, children: [Ic('search', size: 20, color: f.ink), Text('Filme, Serien, Personen', style: txt(16, line: 21, color: f.dim))])),
                ),
              ),
            ),
            Chips(const ['Alle', 'Filme', 'Serien'], _art, (i) => setState(() => _art = i)),
            ...rows,
            if (rows.isEmpty) app.loadingDisc ? const Padding(padding: EdgeInsets.only(top: 140), child: Center(child: Dreher())) : const Leer('compass', 'Hier gibt es noch nichts'),
          ]);
        },
      );
}

class SucheSeite extends StatefulWidget {
  const SucheSeite({super.key, this.q = ''});
  final String q;
  @override
  State<SucheSeite> createState() => _SucheSeiteState();
}

class _SucheSeiteState extends State<SucheSeite> {
  late final _c = TextEditingController(text: widget.q);
  Timer? _t;
  int _art = 0, _lauf = 0;
  List<Media> _da = [], _fehlt = [];
  bool _laedt = false;
  List<String> _genres = [];

  String get _q => _c.text.trim();

  @override
  void initState() {
    super.initState();
    if (_q.isNotEmpty) _suche();
    if (app.jf.loggedIn && !app.offline) app.jf.genres().then((g) => mounted ? setState(() => _genres = g.take(8).toList()) : null).catchError((_) => null);
  }

  @override
  void dispose() {
    _t?.cancel();
    if (_da.isNotEmpty || _fehlt.isNotEmpty) app.searched(_q);
    _c.dispose();
    super.dispose();
  }

  void _tippt() {
    _t?.cancel();
    setState(() {});
    if (_q.isEmpty) {
      _lauf++;
      setState(() => _da = _fehlt = []);
      return;
    }
    _t = Timer(const Duration(milliseconds: 300), _suche);
  }

  Future<void> _suche() async {
    final run = ++_lauf, q = _q;
    setState(() => _laedt = true);
    var offen = 2;
    void fertig(void Function() f) {
      if (!mounted || run != _lauf) return;
      setState(() {
        f();
        if (--offen == 0) _laedt = false;
      });
    }

    unawaited((app.jf.loggedIn ? app.jf.search(q) : Future.value(<Media>[])).catchError((_) => <Media>[]).then((l) => fertig(() => _da = l)));
    unawaited((app.seerr.loggedIn ? app.seerr.search(q) : Future.value(<Media>[])).catchError((_) => <Media>[]).then((l) => fertig(() => _fehlt = l)));
  }

  void _nimm(String q) {
    _c.text = q;
    _suche();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final f = Farben.of(context), ids = {for (final m in _da) if (m.tmdb != null) '${m.type}${m.tmdb}'};
          final alle = [..._da, ..._fehlt.where((m) => !ids.contains('${m.type}${m.tmdb}'))];
          final hits = alle.where((m) => _art == 0 || (_art == 1) == m.inLibrary).toList();
          return Seite(leiste: false, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 16, 14),
              child: Row(spacing: 10, children: [
                Glaskopf(child: Rund('back', 'Zurück', ic: 20, onTap: () => Navigator.of(context).pop())),
                Expanded(child: Feld(
                  controller: _c, hint: 'Filme, Serien, Personen', h: 48, auto: widget.q.isEmpty, action: TextInputAction.search, onChanged: (_) => _tippt(), onDone: (_) => app.searched(_q),
                  lead: Padding(padding: const EdgeInsets.only(left: 16), child: Ic('search', size: 19, color: f.ink)),
                  trail: _q.isEmpty ? null : Druck(label: 'Löschen', onTap: () {
                    _c.clear();
                    _tippt();
                  }, child: Padding(padding: const EdgeInsets.all(10), child: Container(width: 28, height: 28, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: f.a(.16)), child: Ic('close', size: 13, color: f.ink)))),
                )),
              ]),
            ),
            if (_q.isEmpty) ...[
              if (app.searches.isNotEmpty) Kasten([for (final s in app.searches) Zeile(s, icon: 'clock', onTap: () => _nimm(s))], title: 'Zuletzt gesucht'),
              if (_genres.isNotEmpty) ...[
                const Titelzeile('Genres'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: GridView.extent(
                    maxCrossAxisExtent: 240, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 2.2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), padding: EdgeInsets.zero,
                    children: [for (final (i, g) in _genres.indexed) _Genre(g, i, () => _nimm(g))],
                  ),
                ),
              ],
            ] else ...[
              Chips(const ['Alle', 'Vorhanden', 'Anfragen'], _art, (i) => setState(() => _art = i)),
              if (hits.isEmpty) _laedt ? const Padding(padding: EdgeInsets.only(top: 120), child: Center(child: Dreher())) : Leer('search', 'Nichts zu „$_q“ gefunden'),
              for (final (i, m) in hits.take(40).indexed)
                Padding(
                  key: ValueKey(m.id), padding: const EdgeInsets.fromLTRB(20, 0, 16, 4),
                  child: Auftritt(i, child: Bildzeile(
                    image: m.image, title: m.title, sub: [m.kind, if (!m.inLibrary) m.statusLabel ?? 'Nicht in der Mediathek'].join(' · '),
                    onTap: () {
                      app.searched(_q);
                      zeigeDetail(m);
                    },
                    right: m.inLibrary
                        ? Rund('play', 'Abspielen', size: 40, onTap: () => abspielen(m))
                        : m.statusLabel != null ? SizedBox.square(dimension: Mass.tipp, child: Center(child: Ic(m.seerr == 5 ? 'check' : 'clock', size: 18, color: m.seerr == 5 ? f.okText : f.warm))) : Rund('plus', 'Anfragen', size: 40, onTap: () => anfrageBlatt(context, m, onDone: () => setState(() {}))),
                  )),
                ),
            ],
          ]);
        },
      );
}

class _Genre extends StatelessWidget {
  const _Genre(this.name, this.i, this.onTap);
  final String name;
  final int i;
  final VoidCallback onTap;
  static const _b = ['wald', 'neon', 'weltall', 'meer', 'schnee', 'canyon', 'stadt', 'polarlicht'];
  @override
  Widget build(BuildContext context) => Druck(
        onTap: onTap, label: name,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(fit: StackFit.expand, children: [
            Image.asset('assets/bilder/${_b[i % _b.length]}.jpg', fit: BoxFit.cover),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x4006080E), Color(0xB806080E)]))),
            Positioned(left: 14, right: 14, bottom: 10, child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(16, line: 20, color: Farben.weiss))),
          ]),
        ),
      );
}
