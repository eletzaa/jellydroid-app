import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/app.dart';
import '../core/models.dart';
import '../ui/components.dart';
import '../ui/tiles.dart';
import 'discover.dart';
import 'downloads.dart';
import 'home.dart';
import 'routes.dart';
import 'shell.dart';
import 'start_playback.dart';

const _sections = ['Filme', 'Serien', 'Sammlungen', 'Merkliste', 'Downloads'];
const _types = ['Movie', 'Series', 'BoxSet', 'Movie,Series'];

String _subtitle(Media m) => [if (m.year != null) '${m.year}', if (m.type == 'Movie' && m.runtime.inMinutes > 0) '${m.runtime.inMinutes} Min', if (m.type == 'Series' && (m.childCount ?? 0) > 0) m.childCount == 1 ? '1 Staffel' : '${m.childCount} Staffeln'].join(' · ');

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  List<Media>? _l;
  int _total = 0, _run = 0;
  bool _loadingMore = false;
  String? _error;
  late String _loadedFor = '';

  String get _wanted => '${librarySection.value} ${app.prefs.i('sort')} ${app.prefs.b('unseen')} ${app.jf.userId} ${app.offline}';

  @override
  void initState() {
    super.initState();
    librarySection.addListener(_check);
    app.addListener(_check);
    _check();
  }

  @override
  void dispose() {
    librarySection.removeListener(_check);
    app.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (_loadedFor == _wanted) return;
    _loadedFor = _wanted;
    _l = null;
    if (mounted && context.findRenderObject() != null) setState(() {});
    _load();
  }

  Future<void> _load({bool more = false}) async {
    final t = librarySection.value;
    if (t == 4 || app.offline || !app.jf.loggedIn) return;
    if (more && (_loadingMore || _l == null || _l!.length >= _total)) return;
    final run = more ? _run : ++_run;
    _loadingMore = true;
    try {
      final (l, n) = await app.jf.library(_types[t], sort: t == 2 ? 0 : app.prefs.i('sort'), unseen: t < 2 && app.prefs.b('unseen'), favorites: t == 3, start: more ? _l!.length : 0);
      if (!mounted || run != _run) return;
      setState(() {
        _l = more ? [..._l!, ...l] : l;
        _total = n;
        _error = null;
      });
    } catch (e) {
      if (mounted && run == _run) setState(() => _error = App.errorText(e));
    } finally {
      if (run == _run) _loadingMore = false;
    }
  }

  void _showSorting() => showSheet(context, 'Sortieren', (c) => ListenableBuilder(
        listenable: app,
        builder: (_, _) => Column(children: [
          OptionBox([
            for (final (i, s) in Preferences.sortings.indexed)
              OptionRow(s, sel: app.prefs.i('sort') == i, onTap: () {
                app.prefs.set('sort', i);
                Navigator.of(c).pop();
              }),
          ]),
          if (librarySection.value < 2) RowBox([ToggleRow('Nur Ungesehenes', app.prefs.b('unseen'), (v) => app.prefs.set('unseen', v))], pad: EdgeInsets.zero),
        ]),
      ));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, librarySection]),
        builder: (context, _) {
          final f = Palette.of(context), t = librarySection.value, extra = t == 3 ? app.markedMissing : const <Media>[], l = [...extra, ...?_l];
          return NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 900) _load(more: true);
              return false;
            },
            child: ScrollPage(onRefresh: _load, children: [
              PageHeader('Mediathek', actions: [RoundButton('search', 'Suchen', onTap: () => openPage(const SearchPage())), const DeviceButton(), const ProfileButton()]),
              Chips(_sections, t, (i) => librarySection.value = i),
              if (t == 4)
                const DownloadList()
              else if (app.offline)
                EmptyState('plug', 'Keine Verbindung', children: [PillButton('Zu den Downloads', icon: 'install', primary: true, onTap: () => librarySection.value = 4)])
              else if (_error != null && l.isEmpty)
                EmptyState('plug', _error!, children: [PillButton('Erneut versuchen', icon: 'reset', primary: true, onTap: _load)])
              else if (_l == null)
                const Padding(padding: EdgeInsets.only(top: 140), child: Center(child: Spinner()))
              else ...[
                if (t != 2)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Pressable(onTap: _showSorting, label: 'Sortieren', child: SizedBox(height: Sizes.tapArea, child: Row(spacing: 8, children: [Text(Preferences.sortings[app.prefs.i('sort')], style: disp(15, w: FontWeight.w500, line: 20, color: f.ink)), const ChevronCircle(false, size: 24)]))),
                      Text('${_total + extra.length} Titel${t < 2 && app.prefs.b('unseen') ? ' ungesehen' : ''}', style: txt(13, line: 18, color: f.dim, tabular: true)),
                    ]),
                  ),
                if (l.isEmpty)
                  t == 3 ? EmptyState('mark', 'Die Merkliste ist leer', children: [PillButton('Entdecken', icon: 'compass', primary: true, onTap: () => goToTab(1))]) : EmptyState(t == 2 ? 'lib' : 'check', t == 2 ? 'Keine Sammlungen' : app.prefs.b('unseen') ? 'Alles gesehen' : 'Nichts gefunden')
                else
                  TileGrid([for (final m in l) t == 2 ? MediaTile(m, sub: (m.childCount ?? 0) > 0 ? '${m.childCount} Titel' : ' ', onTap: () => openPage(CollectionPage(m))) : MediaTile(m, sub: m.isSeerr ? null : _subtitle(m))]),
              ],
            ]),
          );
        },
      );
}

/// Two columns, more on wide devices.
class TileGrid extends StatelessWidget {
  const TileGrid(this.children, {super.key});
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

class CollectionPage extends StatefulWidget {
  const CollectionPage(this.m, {super.key});
  final Media m;
  @override
  State<CollectionPage> createState() => _CollectionPageState();
}

class _CollectionPageState extends State<CollectionPage> {
  late final _f = app.jf.boxItems(widget.m.id);
  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _f,
        builder: (context, s) => ScrollPage(children: [
          SubpageHeader(widget.m.name, right: const DeviceButton()),
          if (s.hasError) EmptyState('plug', App.errorText(s.error!)) else if (!s.hasData) const Padding(padding: EdgeInsets.only(top: 140), child: Center(child: Spinner())) else TileGrid([for (final m in s.data!) MediaTile(m, sub: _subtitle(m))]),
        ]),
      );
}
