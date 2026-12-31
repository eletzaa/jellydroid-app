import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app.dart';
import '../core/cast.dart';
import '../core/downloads.dart';
import '../core/models.dart';
import '../core/seerr.dart';
import '../core/tv.dart';
import '../ui/components.dart';
import '../ui/tiles.dart';
import 'discover.dart';
import 'requests.dart';
import 'routes.dart';
import 'shell.dart';
import 'start_playback.dart';

class DetailPage extends StatefulWidget {
  const DetailPage(this.m, {super.key});
  final Media m;
  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  late Media m = widget.m;

  /// Episode to continue with.
  Media? _episode;
  Media? _series;
  Source? _source;
  List<Media> _episodes = [], _similar = [];
  int? _season;
  bool _info = false;

  /// What is still loading keeps its place with a placeholder.
  bool _textReady = false, _episodesReady = false, _sourceReady = false;

  /// Recently opened titles, so they are complete right away next time.
  static final _remembered = <String, ({Media? full, List<Media> episodes, Source? source, List<Media> similar})>{};
  Media? _full;
  final _scroll = ScrollController();

  bool get _isSeriesLike => m.type == 'Series' || m.type == 'Episode';
  bool get _missing => m.isSeerr && !m.inLibrary;

  @override
  void initState() {
    super.initState();
    if (m.isEpisode) _episode = m;
    if (_remembered.remove(m.id) case final g?) {
      _remembered[m.id] = g;
      _full = g.full;
      _episodes = g.episodes;
      _source = g.source;
      _similar = g.similar;
      _textReady = _episodesReady = _sourceReady = true;
      if (m.isEpisode) _season = m.season;
    }
    _load();
  }

  @override
  void dispose() {
    if (!m.isSeerr && _textReady && _episodesReady && _sourceReady) {
      _remembered[widget.m.id] = (full: _series ?? _full ?? m, episodes: _episodes, source: _source, similar: _similar);
      if (_remembered.length > 30) _remembered.remove(_remembered.keys.first);
    }
    _scroll.dispose();
    super.dispose();
  }

  /// Done as soon as the page has slid in completely. Data inserted earlier makes the transition stutter.
  Future<void> _loaded() async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final a = ModalRoute.of(context)?.animation;
    if (a == null || a.isCompleted) return;
    final c = Completer<void>();
    void finished(AnimationStatus s) {
      if (!s.isAnimating && !c.isCompleted) c.complete();
    }

    a.addStatusListener(finished);
    await c.future.timeout(const Duration(seconds: 1), onTimeout: () {});
    a.removeStatusListener(finished);
  }

  Future<void> _load() async {
    final available = _loaded();
    Future<void> set(void Function() f) async {
      await available;
      if (mounted) setState(f);
    }

    try {
      if (m.isSeerr) {
        app.seerr.similar(m).then((l) => set(() => _similar = app.visible(l))).ignore();
        final d = await app.seerr.detail(m);
        if (d != null) {
          d.requestStatus ??= m.requestStatus;
          await set(() => m = d);
        }
        await set(() => _textReady = true);
        if (_missing) return;
        final jf = await app.jf.item(m.jellyfinId!);
        await set(() => m = jf);
      } else if (!m.isEpisode) {
        app.jf.similar(m.id).then((l) => set(() => _similar = l)).ignore();
        app.jf.item(m.id).then((x) => set(() => m = x)).whenComplete(() => set(() => _textReady = true)).ignore();
      }
      if (_isSeriesLike) {
        final sid = m.isEpisode ? m.seriesId! : m.id;
        if (m.isEpisode) {
          app.jf.similar(sid).then((l) => set(() => _similar = l)).ignore();
          app.jf.item(sid).then((x) => set(() => _series = x)).whenComplete(() => set(() => _textReady = true)).ignore();
        }
        final next = m.isEpisode ? Future.value(m) : app.jf.playable(m), all = await app.jf.episodes(sid);
        await set(() {
          _episodes = all;
          _episodesReady = true;
          if (m.isEpisode) _season ??= m.season;
        });
        final n = await next;
        await set(() {
          _episode = all.where((e) => e.id == n.id).firstOrNull ?? n;
          _season ??= _episode!.season;
        });
      }
      final x = _isSeriesLike ? _episode : m;
      if (x != null) {
        final s = await downloads.info(x);
        await set(() => _source = s);
      }
    } catch (e) {
      debugPrint('Detail: $e');
    } finally {
      await set(() => _episodesReady = _sourceReady = true);
    }
  }

  Future<void> _repeat(Future<void> Function() f) async {
    HapticFeedback.selectionClick();
    try {
      final r = f();
      setState(() {});
      await r;
    } catch (e) {
      Notice.show(App.errorText(e));
    }
    if (mounted) setState(() {});
  }

  void _trailer(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).then((ok) => ok ? null : Notice.show('Der Trailer lässt sich nicht öffnen')).catchError((_) => null);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, downloads, tv, cast]),
        builder: (context, _) {
          final f = Palette.of(context), x = _isSeriesLike ? _episode ?? m : m, seen = _isSeriesLike ? (_series ?? m).played : m.played, wl = app.isMarked(_series ?? m), dl = downloads.of(x.id), z = activeTarget;
          final full = _series ?? _full, overview = m.overview ?? full?.overview, people = m.people.isNotEmpty ? m.people : full?.people ?? const <Person>[], trailer = m.trailer ?? full?.trailer;
          final image = MediaQuery.sizeOf(context).width >= 700 ? 440.0 : 330.0;
          final all = _episodes.isNotEmpty && _episodes.every((e) => (e.season ?? 0) == 0 || downloads.of(e.id) != null);
          final service = services.where((s) => s.key == m.service).firstOrNull;
          return ScrollPage(topInset: false, controller: _scroll, children: [
            // The text below overlaps the picture by 54
            SizedBox(
              height: image - 54,
              child: OverflowBox(maxHeight: image, minHeight: image, alignment: Alignment.topCenter, child: Stack(children: [
                Positioned.fill(child: HeroImage(m.backdrop, fallback: m.image)),
                Positioned(
                  left: 14, right: 14, top: MediaQuery.viewPaddingOf(context).top + 4,
                  child: GlassGroup(child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [RoundButton('back', 'Zurück', glass: true, ic: 20, onTap: () => Navigator.of(context).pop()), if (!_missing) const DeviceButton(glass: true)])),
                ),
              ])),
            ),
            FormWidth(alignLeft: true, child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 26),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Semantics(header: true, child: Text(m.title, style: disp(34, w: FontWeight.w700, line: 38, spacing: -.03, color: f.ink))),
                  if (m.isEpisode) Padding(padding: const EdgeInsets.only(top: 2), child: Text(m.subtitle, style: txt(15, line: 20, color: f.dim))),
                  AnimatedSize(
                    duration: Motion.of(context, Motion.short), curve: Motion.ease, alignment: Alignment.topLeft,
                    child: _marks().isEmpty && (_sourceReady || _missing)
                        ? const SizedBox(width: double.infinity)
                        : Padding(padding: const EdgeInsets.only(top: 10), child: Wrap(spacing: 6, runSpacing: 6, children: [
                            ..._marks(),
                            if (!_sourceReady && !_missing) const Shimmer(child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [Block(w: 54, h: 24, r: 12), Block(w: 58, h: 24, r: 12)])),
                          ])),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text([_isSeriesLike ? 'Serie' : 'Film', if (m.year != null) '${m.year}', if (x.runtime.inMinutes > 0) '${x.runtime.inMinutes} Min', ?(m.genres.firstOrNull ?? full?.genres.firstOrNull)].join(' · '), style: txt(14, line: 19, color: f.dim, tabular: true)),
                  ),
                  if (!_missing && x.progress > 0) Padding(padding: const EdgeInsets.only(top: 14), child: RemainingTime(x)),
                  const SizedBox(height: 18),
                  GlassGroup(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (_missing) ...[
                      m.statusLabel != null && m.seerr != 4 && m.requestStatus != 3
                          ? PillButton(m.statusLabel!, icon: 'clock', wide: true, onTap: () => openPage(const RequestsPage()))
                          : PillButton('Anfragen', icon: 'plus', primary: true, wide: true, onTap: () => showRequestSheet(context, m, onDone: () => setState(() {}))),
                      if (service != null) Padding(padding: const EdgeInsets.only(top: 10), child: PillButton('Bei ${service.name} suchen', icon: 'search', wide: true, onTap: () => _openService(service))),
                    ] else
                      PillButton(
                        [x.progress > 0 ? 'Weiterschauen' : 'Abspielen', if (z != 'phone') targetName(z) else if (_isSeriesLike && x.label != null && !m.isEpisode) x.label!].join(' · '),
                        icon: 'play', primary: true, wide: true, onTap: _isSeriesLike && _episode == null ? null : () => startPlayback(x),
                      ),
                    const SizedBox(height: 18),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                      if (!_missing)
                        m.type == 'Series'
                            ? _Action('install', all ? 'Geladen' : 'Laden', all, () => all ? goToDownloads() : showSeriesDownloadSheet(context, m, _episodes, _episode))
                            : _Action('install', dl == null ? 'Laden' : dl.done ? 'Geladen' : dl.state == 'failed' ? 'Fehler' : '${(dl.progress * 100).round()} %', dl != null, () => dl == null ? showDownloadSheet(context, x) : goToDownloads()),
                      _Action(wl ? 'markon' : 'mark', 'Merken', wl, () => _repeat(() => app.mark(_series ?? m, !wl))),
                      if (!_missing)
                        _Action('check', 'Gesehen', seen, () => _repeat(() async {
                              final t = _series ?? m;
                              t.played = !seen;
                              try {
                                await app.jf.setPlayed(t.id, !seen);
                                for (final e in _episodes) {
                                  e.played = !seen;
                                }
                                app.watched();
                              } catch (_) {
                                t.played = seen;
                                rethrow;
                              }
                            })),
                      if (trailer != null)
                        _Action('youtube', 'Trailer', false, () => _trailer(trailer))
                      else if (!_textReady && !_missing)
                        const Shimmer(child: SizedBox(width: 66, child: Column(children: [Block(w: 48, h: 48, r: 24), SizedBox(height: 9), Block(w: 40, h: 10, r: 5), SizedBox(height: 2)]))),
                      if (m.isEpisode && m.seriesId != null) _Action('tv', 'Serie', false, () => openDetail(_series ?? Media(id: m.seriesId!, type: 'Series', name: m.title, image: m.image, backdrop: m.backdrop))),
                    ]),
                  ])),
                  const SizedBox(height: 20),
                  AnimatedSize(
                    duration: Motion.of(context, Motion.short), curve: Motion.ease, alignment: Alignment.topCenter,
                    child: overview != null
                        ? Text(overview, style: txt(16, line: 24, color: f.a(.88)))
                        : _textReady
                            ? const SizedBox(width: double.infinity)
                            : Shimmer(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                for (final b in const [1.0, .94, .7]) Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: FractionallySizedBox(widthFactor: b, child: const Block(h: 14))),
                              ])),
                  ),
                ]),
            )),
            if (_isSeriesLike && !_missing && _episodes.isNotEmpty) ..._seasons(context) else if (_isSeriesLike && !_missing && !_episodesReady) const _EpisodesLoading(),
            if (_missing && m.seasons.isNotEmpty)
              FormWidth(alignLeft: true, child: RowBox([for (final s in m.seasons) ListRow('Staffel ${s.number}', value: s.status >= 5 ? 'Vorhanden' : s.status >= 2 ? 'Angefragt' : '${s.episodes} Folgen')], title: 'Staffeln')),
            if (people.isNotEmpty)
              MediaRow('Besetzung', h: 112, children: [
                for (final p in people)
                  SizedBox(
                    width: 84,
                    child: Pressable(onTap: () => openPage(SearchPage(q: p.name)), label: p.name, child: Column(spacing: 8, children: [
                      Avatar(p.name, 64, image: p.image, twoLetters: true),
                      Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: txt(13, line: 17, color: f.dim)),
                    ])),
                  ),
              ]),
            if (_source != null && m.type != 'Series') FormWidth(alignLeft: true, child: _fileInfo(_source!, f)),
            if (_similar.isNotEmpty) MediaRow('Ähnliche Titel', h: MediaTile.heightOf(200), children: [for (final a in _similar) MediaTile(a, w: 200)]),
          ]);
        },
      );

  void _openService(StreamService s) {
    final q = Uri.encodeQueryComponent(m.name);
    launchUrl(Uri.parse(switch (s.key) { 'netflix' => 'https://www.netflix.com/search?q=$q', 'prime' => 'https://www.primevideo.com/search?phrase=$q', _ => 'https://www.disneyplus.com/de-de/browse/search?q=$q' }), mode: LaunchMode.externalApplication).ignore();
  }

  List<Widget> _marks() {
    final d = _source, track = d?.audio.where((a) => a.index == _audioIndex(d)).firstOrNull ?? d?.audio.firstOrNull;
    return [
      if (m.rating != null && m.rating! > 0) InfoBadge(m.rating!.toStringAsFixed(1).replaceAll('.', ','), star: true),
      if (m.fsk != null) InfoBadge(m.fsk!),
      if (d != null && d.resolution.isNotEmpty) InfoBadge(d.resolution),
      if (d?.range != null) InfoBadge(d!.range!),
      if (track != null) ...[
        if (track.label.contains('Atmos')) const InfoBadge('Atmos') else if (track.channels >= 8) const InfoBadge('7.1') else if (track.channels >= 6) const InfoBadge('5.1') else if (track.channels == 2) const InfoBadge('Stereo'),
      ],
    ];
  }

  int _audioIndex(Source? d) => d == null ? -1 : Downloads.prefAudio(d.audio, d.defaultAudio);

  /// Every episode is a child of the page of its own, so only the visible ones are built.
  List<Widget> _seasons(BuildContext context) {
    final seasons = seasonsOf(_episodes);
    final s = seasons.contains(_season) ? _season! : seasons.first, l = _episodes.where((e) => (e.season ?? 0) == s).toList();
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 16, 10),
        child: Align(
          alignment: Alignment.centerLeft,
          child: DropdownList(
            options: seasons.map(seasonName).toList(), current: seasons.indexOf(s), alignLeft: true, onPick: (i) => setState(() => _season = seasons[i]),
            builder: (_, open, toggle) => DropdownPill(seasonName(s), open: open, arrow: seasons.length > 1, onTap: seasons.length > 1 ? toggle : null),
          ),
        ),
      ),
      for (final (i, e) in l.indexed)
        Padding(
          key: ValueKey(e.id), padding: EdgeInsets.fromLTRB(20, 0, 16, i == l.length - 1 ? 26 : 0),
          child: ImageRow(
            image: e.image, fallback: m.image, title: '${e.episode ?? i + 1}. ${e.name}', current: e.id == _episode?.id, onTap: () => startPlayback(e),
            sub: [if (e.runtime.inMinutes > 0) '${e.runtime.inMinutes} Min', if (e.progress > 0) 'noch ${e.restMin} Min'].join(' · '),
            overlays: [
              if (e.progress > 0) Positioned(left: 8, right: 8, bottom: 8, child: ProgressLine(e.progress, color: Palette.white, back: Palette.white.withValues(alpha: .32))),
              if (e.played) const Positioned(right: 6, top: 6, child: WatchedMark()),
            ],
            right: RoundButton(downloads.has(e.id) ? 'check' : 'install', downloads.of(e.id) == null ? 'Folge ${e.episode} laden' : 'Geladen', size: 40, on: downloads.of(e.id) != null, onTap: () => downloads.of(e.id) == null ? showDownloadSheet(context, e) : goToDownloads()),
          ),
        ),
    ];
  }

  Widget _fileInfo(Source s, Palette f) => RowBox([
        ListRow('Dateiinfo', onTap: () => setState(() => _info = !_info), right: AnimatedRotation(turns: _info ? .25 : 0, duration: Motion.short, curve: Motion.ease, child: Ic('chevR', size: 14, color: f.a(.5)))),
        Expandable(
          open: _info,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(children: [
              for (final (a, b) in [
                ('Video', [s.video, if (s.width > 0) '${s.width} × ${s.height}', ?s.range].join(' · ')),
                for (final (i, t) in s.audio.indexed) (i == 0 ? 'Ton' : '', t.label),
                if (s.subs.isNotEmpty) ('Untertitel', s.subs.map((t) => t.label).toSet().join(', ')),
                if (s.size > 0) ('Größe', gigabytes(s.size)),
                if (s.bitrate > 0) ('Bitrate', '${(s.bitrate / 1e6).toStringAsFixed(s.bitrate < 1e7 ? 1 : 0).replaceAll('.', ',')} Mbit/s'),
                if (s.container.isNotEmpty) ('Container', s.container),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
                    Text(a, style: txt(14, line: 19, color: f.dim)),
                    Expanded(child: Text(b, textAlign: TextAlign.right, style: txt(14, w: FontWeight.w500, line: 19, color: f.ink, tabular: true))),
                  ]),
                ),
            ]),
          ),
        ),
      ], lines: false);
}

/// Season button and three episodes while the episodes load.
class _EpisodesLoading extends StatelessWidget {
  const _EpisodesLoading();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 16, 26),
        child: Shimmer(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Block(w: 128, h: 48, r: 24),
          const SizedBox(height: 10),
          for (final b in const [150.0, 120.0, 170.0])
            SizedBox(height: 76, child: Row(children: [
              const Block(w: 112, h: 63, r: 12),
              const SizedBox(width: 14),
              Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, spacing: 9, children: [Block(w: b, h: 14), const Block(w: 60, h: 11, r: 5)]),
              const Spacer(),
              const Padding(padding: EdgeInsets.only(right: 4), child: Block(w: 40, h: 40, r: 20)),
            ])),
        ])),
      );
}

/// Round button with text below.
class _Action extends StatelessWidget {
  const _Action(this.icon, this.text, this.on, this.onTap);
  final String icon, text;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque, onTap: onTap, excludeFromSemantics: true,
        child: SizedBox(width: 66, child: Column(spacing: 6, children: [
          RoundButton(icon, text, size: 48, ic: 21, on: on, onTap: onTap),
          ExcludeSemantics(child: Text(text, maxLines: 1, overflow: TextOverflow.visible, softWrap: false, textAlign: TextAlign.center, style: txt(12, line: 15, color: Palette.of(context).dim, tabular: true))),
        ])),
      );
}
