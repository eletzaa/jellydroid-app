import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/app.dart';
import '../core/models.dart';
import '../ui/components.dart';
import '../ui/tiles.dart';
import 'home.dart';
import 'requests.dart';
import 'routes.dart';
import 'shell.dart';
import 'start_playback.dart';

class DiscoverPage extends StatefulWidget {
  const DiscoverPage({super.key});
  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  int _kind = 0;

  List<Media> _f(List<Media> l) => app.visible(l).where((m) => _kind == 0 || (_kind == 2) == m.isSeries).toList();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          if (app.offline) return ScrollPage(children: [const PageHeader('Entdecken', actions: [ProfileButton()]), EmptyState('plug', 'Keine Verbindung', children: [PillButton('Zu den Downloads', icon: 'install', primary: true, onTap: goToDownloads)])]);
          final rows = <Widget>[];
          void add(String t, List<Media> l, {double w = 200, VoidCallback? onTap}) {
            final x = _f(l);
            if (x.isNotEmpty) rows.add(MediaRow(t, h: MediaTile.heightOf(w), onTap: onTap, children: [for (final m in x) MediaTile(m, w: w)]));
          }

          if (app.seerr.loggedIn) {
            add('Beliebt', app.trending, w: 280);
            add('Deine Anfragen', app.requests, onTap: () => openPage(const RequestsPage()));
            app.onService.forEach((n, l) => add('Neu bei $n', l));
            add('Beliebte Filme', app.movies);
            add('Beliebte Serien', app.series);
          } else {
            add('Neu in deiner Mediathek', app.latest, w: 280);
          }
          for (final (n, l) in app.genreRows) {
            add(n, l);
          }
          return ScrollPage(onRefresh: () => app.discover(force: true), children: [
            const PageHeader('Entdecken', actions: [DeviceButton(), ProfileButton()]),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: SearchFieldButton('Filme, Serien, Personen', onTap: () => openPage(const SearchPage())),
            ),
            Chips(const ['Alle', 'Filme', 'Serien'], _kind, (i) => setState(() => _kind = i)),
            ...rows,
            if (rows.isEmpty) app.loadingDisc ? const Padding(padding: EdgeInsets.only(top: 140), child: Center(child: Spinner())) : const EmptyState('compass', 'Hier gibt es noch nichts'),
          ]);
        },
      );
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key, this.q = ''});
  final String q;
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late final _c = TextEditingController(text: widget.q);
  Timer? _t;
  int _kind = 0, _run = 0;
  List<Media> _loaded = [], _missing = [];
  bool _loading = false;
  List<String> _genres = [];

  String get _q => _c.text.trim();

  @override
  void initState() {
    super.initState();
    if (_q.isNotEmpty) _search();
    if (app.jf.loggedIn && !app.offline) app.jf.genres().then((g) => mounted ? setState(() => _genres = g.take(8).toList()) : null).catchError((_) => null);
  }

  @override
  void dispose() {
    _t?.cancel();
    if (_loaded.isNotEmpty || _missing.isNotEmpty) app.searched(_q);
    _c.dispose();
    super.dispose();
  }

  void _onTyping() {
    _t?.cancel();
    setState(() {});
    if (_q.isEmpty) {
      _run++;
      setState(() => _loaded = _missing = []);
      return;
    }
    _t = Timer(const Duration(milliseconds: 300), _search);
  }

  Future<void> _search() async {
    final run = ++_run, q = _q;
    setState(() => _loading = true);
    var open = 2;
    void finished(void Function() f) {
      if (!mounted || run != _run) return;
      setState(() {
        f();
        if (--open == 0) _loading = false;
      });
    }

    unawaited((app.jf.loggedIn ? app.jf.search(q) : Future.value(<Media>[])).catchError((_) => <Media>[]).then((l) => finished(() => _loaded = l)));
    unawaited((app.seerr.loggedIn ? app.seerr.search(q) : Future.value(<Media>[])).catchError((_) => <Media>[]).then((l) => finished(() => _missing = l)));
  }

  void _use(String q) {
    _c.text = q;
    _search();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final f = Palette.of(context), ids = {for (final m in _loaded) if (m.tmdb != null) '${m.type}${m.tmdb}'};
          final all = [..._loaded, ..._missing.where((m) => !ids.contains('${m.type}${m.tmdb}'))];
          final hits = all.where((m) => _kind == 0 || (_kind == 1) == m.inLibrary).toList();
          return ScrollPage(bottomBar: false, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 16, 14),
              child: Row(spacing: 10, children: [
                RoundButton('back', 'Zurück', ic: 20, onTap: () => Navigator.of(context).pop()),
                Expanded(child: InputField(
                  controller: _c, hint: 'Filme, Serien, Personen', h: 48, auto: widget.q.isEmpty, action: TextInputAction.search, onChanged: (_) => _onTyping(), onDone: (_) => app.searched(_q),
                  lead: Padding(padding: const EdgeInsets.only(left: 16), child: Ic('search', size: 19, color: f.ink)),
                  trail: _q.isEmpty ? null : Pressable(label: 'Löschen', onTap: () {
                    _c.clear();
                    _onTyping();
                  }, child: Padding(padding: const EdgeInsets.all(10), child: Container(width: 28, height: 28, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: f.a(.16)), child: Ic('close', size: 13, color: f.ink)))),
                )),
              ]),
            ),
            if (_q.isEmpty) ...[
              if (app.searches.isNotEmpty) RowBox([for (final s in app.searches) ListRow(s, icon: 'clock', onTap: () => _use(s))], title: 'Zuletzt gesucht'),
              if (_genres.isNotEmpty) ...[
                const TitleRow('Genres'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: GridView.extent(
                    maxCrossAxisExtent: 240, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 2.2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), padding: EdgeInsets.zero,
                    children: [for (final (i, g) in _genres.indexed) _Genre(g, i, () => _use(g))],
                  ),
                ),
              ],
            ] else ...[
              Chips(const ['Alle', 'Vorhanden', 'Anfragen'], _kind, (i) => setState(() => _kind = i)),
              if (hits.isEmpty) _loading ? const Padding(padding: EdgeInsets.only(top: 120), child: Center(child: Spinner())) : EmptyState('search', 'Nichts zu „$_q“ gefunden'),
              for (final (i, m) in hits.take(40).indexed)
                Padding(
                  key: ValueKey(m.id), padding: const EdgeInsets.fromLTRB(20, 0, 16, 4),
                  child: Entrance(i, child: ImageRow(
                    image: m.image, title: m.title, sub: [m.kind, if (!m.inLibrary) m.statusLabel ?? 'Nicht in der Mediathek'].join(' · '),
                    onTap: () {
                      app.searched(_q);
                      openDetail(m);
                    },
                    right: m.inLibrary
                        ? RoundButton('play', 'Abspielen', size: 40, onTap: () => startPlayback(m))
                        : m.statusLabel != null ? SizedBox.square(dimension: Sizes.tapArea, child: Center(child: Ic(m.seerr == 5 ? 'check' : 'clock', size: 18, color: m.seerr == 5 ? f.okText : f.warm))) : RoundButton('plus', 'Anfragen', size: 40, onTap: () => showRequestSheet(context, m, onDone: () => setState(() {}))),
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
  Widget build(BuildContext context) => Pressable(
        onTap: onTap, label: name,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(fit: StackFit.expand, children: [
            Image.asset('assets/bilder/${_b[i % _b.length]}.jpg', fit: BoxFit.cover),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x4006080E), Color(0xB806080E)]))),
            Positioned(left: 14, right: 14, bottom: 10, child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: disp(16, line: 20, color: Palette.white))),
          ]),
        ),
      );
}
