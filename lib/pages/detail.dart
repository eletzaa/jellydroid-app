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
import '../ui/bausteine.dart';
import '../ui/kacheln.dart';
import 'abspielen.dart';
import 'anfragen.dart';
import 'entdecken.dart';
import 'shell.dart';
import 'wege.dart';

class DetailSeite extends StatefulWidget {
  const DetailSeite(this.m, {super.key});
  final Media m;
  @override
  State<DetailSeite> createState() => _DetailSeiteState();
}

class _DetailSeiteState extends State<DetailSeite> {
  late Media m = widget.m;

  /// Folge, mit der es weitergeht.
  Media? _folge;
  Media? _serie;
  Source? _datei;
  List<Media> _folgen = [], _aehnlich = [];
  int? _staffel;
  bool _info = false;

  /// Was noch lädt, hält seinen Platz mit einem Platzhalter frei.
  bool _textDa = false, _folgenDa = false, _dateiDa = false;

  /// Zuletzt geöffnete Titel, damit sie beim nächsten Mal sofort vollständig sind.
  static final _gemerkt = <String, ({Media? voll, List<Media> folgen, Source? datei, List<Media> aehnlich})>{};
  Media? _voll;
  final _rolle = ScrollController();

  bool get _serieArt => m.type == 'Series' || m.type == 'Episode';
  bool get _fehlt => m.isSeerr && !m.inLibrary;

  @override
  void initState() {
    super.initState();
    if (m.isEpisode) _folge = m;
    if (_gemerkt.remove(m.id) case final g?) {
      _gemerkt[m.id] = g;
      _voll = g.voll;
      _folgen = g.folgen;
      _datei = g.datei;
      _aehnlich = g.aehnlich;
      _textDa = _folgenDa = _dateiDa = true;
      if (m.isEpisode) _staffel = m.season;
    }
    _lade();
  }

  @override
  void dispose() {
    if (!m.isSeerr && _textDa && _folgenDa && _dateiDa) {
      _gemerkt[widget.m.id] = (voll: _serie ?? _voll ?? m, folgen: _folgen, datei: _datei, aehnlich: _aehnlich);
      if (_gemerkt.length > 30) _gemerkt.remove(_gemerkt.keys.first);
    }
    _rolle.dispose();
    super.dispose();
  }

  /// Fertig, sobald die Seite ganz hereingefahren ist. Vorher eingesetzte Daten lassen den Wechsel ruckeln.
  Future<void> _da() async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final a = ModalRoute.of(context)?.animation;
    if (a == null || a.isCompleted) return;
    final c = Completer<void>();
    void fertig(AnimationStatus s) {
      if (!s.isAnimating && !c.isCompleted) c.complete();
    }

    a.addStatusListener(fertig);
    await c.future.timeout(const Duration(seconds: 1), onTimeout: () {});
    a.removeStatusListener(fertig);
  }

  Future<void> _lade() async {
    final da = _da();
    Future<void> set(void Function() f) async {
      await da;
      if (mounted) setState(f);
    }

    try {
      if (m.isSeerr) {
        app.seerr.similar(m).then((l) => set(() => _aehnlich = app.visible(l))).ignore();
        final d = await app.seerr.detail(m);
        if (d != null) {
          d.requestStatus ??= m.requestStatus;
          await set(() => m = d);
        }
        await set(() => _textDa = true);
        if (_fehlt) return;
        final jf = await app.jf.item(m.jellyfinId!);
        await set(() => m = jf);
      } else if (!m.isEpisode) {
        app.jf.similar(m.id).then((l) => set(() => _aehnlich = l)).ignore();
        app.jf.item(m.id).then((x) => set(() => m = x)).whenComplete(() => set(() => _textDa = true)).ignore();
      }
      if (_serieArt) {
        final sid = m.isEpisode ? m.seriesId! : m.id;
        if (m.isEpisode) {
          app.jf.similar(sid).then((l) => set(() => _aehnlich = l)).ignore();
          app.jf.item(sid).then((x) => set(() => _serie = x)).whenComplete(() => set(() => _textDa = true)).ignore();
        }
        final next = m.isEpisode ? Future.value(m) : app.jf.playable(m), all = await app.jf.episodes(sid);
        await set(() {
          _folgen = all;
          _folgenDa = true;
          if (m.isEpisode) _staffel ??= m.season;
        });
        final n = await next;
        await set(() {
          _folge = all.where((e) => e.id == n.id).firstOrNull ?? n;
          _staffel ??= _folge!.season;
        });
      }
      final x = _serieArt ? _folge : m;
      if (x != null) {
        final s = await downloads.info(x);
        await set(() => _datei = s);
      }
    } catch (e) {
      debugPrint('Detail: $e');
    } finally {
      await set(() => _folgenDa = _dateiDa = true);
    }
  }

  Future<void> _tu(Future<void> Function() f) async {
    HapticFeedback.selectionClick();
    try {
      final r = f();
      setState(() {});
      await r;
    } catch (e) {
      Meldung.zeige(App.fehler(e));
    }
    if (mounted) setState(() {});
  }

  void _trailer(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).then((ok) => ok ? null : Meldung.zeige('Der Trailer lässt sich nicht öffnen')).catchError((_) => null);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, downloads, tv, cast]),
        builder: (context, _) {
          final f = Farben.of(context), x = _serieArt ? _folge ?? m : m, seen = _serieArt ? (_serie ?? m).played : m.played, wl = app.isMarked(_serie ?? m), dl = downloads.of(x.id), z = ziel;
          final voll = _serie ?? _voll, ueber = m.overview ?? voll?.overview, leute = m.people.isNotEmpty ? m.people : voll?.people ?? const <Person>[], trailer = m.trailer ?? voll?.trailer;
          final bild = MediaQuery.sizeOf(context).width >= 700 ? 440.0 : 330.0;
          final alle = _folgen.isNotEmpty && _folgen.every((e) => (e.season ?? 0) == 0 || downloads.of(e.id) != null);
          final dienst = services.where((s) => s.key == m.service).firstOrNull;
          return Seite(oben: false, controller: _rolle, children: [
            // Der Text darunter liegt 54 über dem Bild
            SizedBox(
              height: bild - 54,
              child: OverflowBox(maxHeight: bild, minHeight: bild, alignment: Alignment.topCenter, child: Stack(children: [
                Positioned.fill(child: Titelbild(m.backdrop, ersatz: m.image)),
                Positioned(
                  left: 14, right: 14, top: MediaQuery.viewPaddingOf(context).top + 4,
                  child: GlasGruppe(child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Rund('back', 'Zurück', glas: true, ic: 20, onTap: () => Navigator.of(context).pop()), if (!_fehlt) const GeraeteKnopf(glas: true)])),
                ),
              ])),
            ),
            Schmal(links: true, child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 26),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Semantics(header: true, child: Text(m.title, style: disp(34, w: FontWeight.w700, line: 38, spacing: -.03, color: f.ink))),
                  if (m.isEpisode) Padding(padding: const EdgeInsets.only(top: 2), child: Text(m.subtitle, style: txt(15, line: 20, color: f.dim))),
                  AnimatedSize(
                    duration: Zeit.von(context, Zeit.kurz), curve: Zeit.weich, alignment: Alignment.topLeft,
                    child: _marken().isEmpty && (_dateiDa || _fehlt)
                        ? const SizedBox(width: double.infinity)
                        : Padding(padding: const EdgeInsets.only(top: 10), child: Wrap(spacing: 6, runSpacing: 6, children: [
                            ..._marken(),
                            if (!_dateiDa && !_fehlt) const Schimmer(child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [Block(w: 54, h: 24, r: 12), Block(w: 58, h: 24, r: 12)])),
                          ])),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text([_serieArt ? 'Serie' : 'Film', if (m.year != null) '${m.year}', if (x.runtime.inMinutes > 0) '${x.runtime.inMinutes} Min', ?(m.genres.firstOrNull ?? voll?.genres.firstOrNull)].join(' · '), style: txt(14, line: 19, color: f.dim, ziffern: true)),
                  ),
                  if (!_fehlt && x.progress > 0) Padding(padding: const EdgeInsets.only(top: 14), child: Restzeit(x)),
                  const SizedBox(height: 18),
                  GlasGruppe(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (_fehlt) ...[
                      m.statusLabel != null && m.seerr != 4 && m.requestStatus != 3
                          ? Knopf(m.statusLabel!, icon: 'clock', wide: true, onTap: () => seite(const AnfragenSeite()))
                          : Knopf('Anfragen', icon: 'plus', primary: true, wide: true, onTap: () => anfrageBlatt(context, m, onDone: () => setState(() {}))),
                      if (dienst != null) Padding(padding: const EdgeInsets.only(top: 10), child: Knopf('Bei ${dienst.name} suchen', icon: 'search', wide: true, onTap: () => _dienst(dienst))),
                    ] else
                      Knopf(
                        [x.progress > 0 ? 'Weiterschauen' : 'Abspielen', if (z != 'phone') zielName(z) else if (_serieArt && x.label != null && !m.isEpisode) x.label!].join(' · '),
                        icon: 'play', primary: true, wide: true, onTap: _serieArt && _folge == null ? null : () => abspielen(x),
                      ),
                    const SizedBox(height: 18),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                      if (!_fehlt)
                        m.type == 'Series'
                            ? _Tat('install', alle ? 'Geladen' : 'Laden', alle, () => alle ? zuDownloads() : serienLadeBlatt(context, m, _folgen, _folge))
                            : _Tat('install', dl == null ? 'Laden' : dl.done ? 'Geladen' : dl.state == 'fehler' ? 'Fehler' : '${(dl.progress * 100).round()} %', dl != null, () => dl == null ? ladeBlatt(context, x) : zuDownloads()),
                      _Tat(wl ? 'markon' : 'mark', 'Merken', wl, () => _tu(() => app.mark(_serie ?? m, !wl))),
                      if (!_fehlt)
                        _Tat('check', 'Gesehen', seen, () => _tu(() async {
                              final t = _serie ?? m;
                              t.played = !seen;
                              try {
                                await app.jf.setPlayed(t.id, !seen);
                                for (final e in _folgen) {
                                  e.played = !seen;
                                }
                                app.watched();
                              } catch (_) {
                                t.played = seen;
                                rethrow;
                              }
                            })),
                      if (trailer != null)
                        _Tat('youtube', 'Trailer', false, () => _trailer(trailer))
                      else if (!_textDa && !_fehlt)
                        const Schimmer(child: SizedBox(width: 66, child: Column(children: [Block(w: 48, h: 48, r: 24), SizedBox(height: 9), Block(w: 40, h: 10, r: 5), SizedBox(height: 2)]))),
                      if (m.isEpisode && m.seriesId != null) _Tat('tv', 'Serie', false, () => zeigeDetail(_serie ?? Media(id: m.seriesId!, type: 'Series', name: m.title, image: m.image, backdrop: m.backdrop))),
                    ]),
                  ])),
                  const SizedBox(height: 20),
                  AnimatedSize(
                    duration: Zeit.von(context, Zeit.kurz), curve: Zeit.weich, alignment: Alignment.topCenter,
                    child: ueber != null
                        ? Text(ueber, style: txt(16, line: 24, color: f.a(.88)))
                        : _textDa
                            ? const SizedBox(width: double.infinity)
                            : Schimmer(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                for (final b in const [1.0, .94, .7]) Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: FractionallySizedBox(widthFactor: b, child: const Block(h: 14))),
                              ])),
                  ),
                ]),
            )),
            if (_serieArt && !_fehlt && _folgen.isNotEmpty) ..._staffeln(context) else if (_serieArt && !_fehlt && !_folgenDa) const _FolgenLaden(),
            if (_fehlt && m.seasons.isNotEmpty)
              Schmal(links: true, child: Kasten([for (final s in m.seasons) Zeile('Staffel ${s.number}', value: s.status >= 5 ? 'Vorhanden' : s.status >= 2 ? 'Angefragt' : '${s.episodes} Folgen')], title: 'Staffeln')),
            if (leute.isNotEmpty)
              Reihe('Besetzung', h: 112, children: [
                for (final p in leute)
                  SizedBox(
                    width: 84,
                    child: Druck(onTap: () => seite(SucheSeite(q: p.name)), label: p.name, child: Column(spacing: 8, children: [
                      Avatar(p.name, 64, image: p.image, zwei: true),
                      Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: txt(13, line: 17, color: f.dim)),
                    ])),
                  ),
              ]),
            if (_datei != null && m.type != 'Series') Schmal(links: true, child: _dateiinfo(_datei!, f)),
            if (_aehnlich.isNotEmpty) Reihe('Ähnliche Titel', h: Kachel.hoehe(200), children: [for (final a in _aehnlich) Kachel(a, w: 200)]),
          ]);
        },
      );

  void _dienst(StreamService s) {
    final q = Uri.encodeQueryComponent(m.name);
    launchUrl(Uri.parse(switch (s.key) { 'netflix' => 'https://www.netflix.com/search?q=$q', 'prime' => 'https://www.primevideo.com/search?phrase=$q', _ => 'https://www.disneyplus.com/de-de/browse/search?q=$q' }), mode: LaunchMode.externalApplication).ignore();
  }

  List<Widget> _marken() {
    final d = _datei, ton = d?.audio.where((a) => a.index == _ton(d)).firstOrNull ?? d?.audio.firstOrNull;
    return [
      if (m.rating != null && m.rating! > 0) Marke(m.rating!.toStringAsFixed(1).replaceAll('.', ','), stern: true),
      if (m.fsk != null) Marke(m.fsk!),
      if (d != null && d.resolution.isNotEmpty) Marke(d.resolution),
      if (d?.range != null) Marke(d!.range!),
      if (ton != null) ...[
        if (ton.label.contains('Atmos')) const Marke('Atmos') else if (ton.channels >= 8) const Marke('7.1') else if (ton.channels >= 6) const Marke('5.1') else if (ton.channels == 2) const Marke('Stereo'),
      ],
    ];
  }

  int _ton(Source? d) => d == null ? -1 : Downloads.prefAudio(d.audio, d.defaultAudio);

  /// Jede Folge ist ein eigenes Kind der Seite, so entstehen nur die sichtbaren.
  List<Widget> _staffeln(BuildContext context) {
    final nr = staffelnVon(_folgen);
    final s = nr.contains(_staffel) ? _staffel! : nr.first, l = _folgen.where((e) => (e.season ?? 0) == s).toList();
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 16, 10),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Liste(
            options: nr.map(staffelName).toList(), current: nr.indexOf(s), links: true, onPick: (i) => setState(() => _staffel = nr[i]),
            builder: (_, open, toggle) => Klappknopf(staffelName(s), open: open, pfeil: nr.length > 1, onTap: nr.length > 1 ? toggle : null),
          ),
        ),
      ),
      for (final (i, e) in l.indexed)
        Padding(
          key: ValueKey(e.id), padding: EdgeInsets.fromLTRB(20, 0, 16, i == l.length - 1 ? 26 : 0),
          child: Bildzeile(
            image: e.image, ersatz: m.image, title: '${e.episode ?? i + 1}. ${e.name}', jetzt: e.id == _folge?.id, onTap: () => abspielen(e),
            sub: [if (e.runtime.inMinutes > 0) '${e.runtime.inMinutes} Min', if (e.progress > 0) 'noch ${e.restMin} Min'].join(' · '),
            auf: [
              if (e.progress > 0) Positioned(left: 8, right: 8, bottom: 8, child: Balken(e.progress, color: Farben.weiss, back: Farben.weiss.withValues(alpha: .32))),
              if (e.played) const Positioned(right: 6, top: 6, child: Gesehen()),
            ],
            right: Rund(downloads.has(e.id) ? 'check' : 'install', downloads.of(e.id) == null ? 'Folge ${e.episode} laden' : 'Geladen', size: 40, on: downloads.of(e.id) != null, onTap: () => downloads.of(e.id) == null ? ladeBlatt(context, e) : zuDownloads()),
          ),
        ),
    ];
  }

  Widget _dateiinfo(Source s, Farben f) => Kasten([
        Zeile('Dateiinfo', onTap: () => setState(() => _info = !_info), right: AnimatedRotation(turns: _info ? .25 : 0, duration: Zeit.kurz, curve: Zeit.weich, child: Ic('chevR', size: 14, color: f.a(.5)))),
        Aufklapp(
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
                    Expanded(child: Text(b, textAlign: TextAlign.right, style: txt(14, w: FontWeight.w500, line: 19, color: f.ink, ziffern: true))),
                  ]),
                ),
            ]),
          ),
        ),
      ], linien: false);
}

/// Staffelknopf und drei Folgen, solange die Folgen laden.
class _FolgenLaden extends StatelessWidget {
  const _FolgenLaden();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 16, 26),
        child: Schimmer(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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

/// Runder Knopf mit Text darunter.
class _Tat extends StatelessWidget {
  const _Tat(this.icon, this.text, this.on, this.onTap);
  final String icon, text;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque, onTap: onTap, excludeFromSemantics: true,
        child: SizedBox(width: 66, child: Column(spacing: 6, children: [
          Rund(icon, text, size: 48, ic: 21, on: on, onTap: onTap),
          ExcludeSemantics(child: Text(text, maxLines: 1, overflow: TextOverflow.visible, softWrap: false, textAlign: TextAlign.center, style: txt(12, line: 15, color: Farben.of(context).dim, ziffern: true))),
        ])),
      );
}
