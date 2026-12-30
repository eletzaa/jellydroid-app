import 'dart:async';
import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/app.dart';
import '../core/tv.dart';
import '../ui/bausteine.dart';
import 'einrichten.dart';
import 'shell.dart';
import 'wege.dart';

class TvApp {
  TvApp(this.pkg, this.label, this.fav);
  final String pkg, label;
  final bool fav;
  Uint8List? png;
  bool banner = false;
}

final tvApps = TvApps();

/// Apps am Fernseher mit ihren Bildern, einmal je Verbindung geladen.
class TvApps extends ChangeNotifier {
  TvApps() {
    tv.addListener(() {
      if (tv.connected && !_da) {
        _da = true;
        laden();
      } else if (!tv.connected) {
        _da = false;
      }
    });
  }
  bool _da = false;
  List<TvApp> list = [];
  List<TvApp> get favs => list.any((a) => a.fav) ? list.where((a) => a.fav).toList() : list.take(6).toList();

  Future<void> laden() async {
    try {
      final alt = {for (final a in list) a.pkg: a};
      list = [for (final a in (await tv.call('apps'))['apps'] as List) TvApp(a['pkg'], a['label'], a['fav'] == true)
          ..png = alt[a['pkg']]?.png
          ..banner = alt[a['pkg']]?.banner ?? false];
      notifyListeners();
      for (final a in list.where((a) => a.png == null)) {
        if (!tv.connected) return;
        try {
          final r = await tv.call('appimage', {'pkg': a.pkg});
          a.png = base64Decode(r['png']);
          a.banner = r['banner'] == true;
          notifyListeners();
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('Apps: $e');
    }
  }
}

class AppKachel extends StatelessWidget {
  const AppKachel(this.a, {super.key, this.w = 112, this.onTap});
  final TvApp a;
  final double? w;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: w,
        child: Druck(
          label: a.label,
          onTap: () {
            onTap?.call();
            sende(tv.call('launch', {'pkg': a.pkg}).then((_) => Meldung.zeige('${a.label} startet am Fernseher')));
          },
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: a.png != null && a.banner
                  ? Image.memory(a.png!, fit: BoxFit.cover, gaplessPlayback: true)
                  : ColoredBox(
                      color: namensfarbe(a.label),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 3, children: [
                          if (a.png != null) Flexible(child: ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(a.png!, height: 26))),
                          Text(a.label, maxLines: a.png == null ? 2 : 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: disp(a.png == null ? 14 : 11, line: a.png == null ? 17 : 13, color: Farben.weiss)),
                        ]),
                      ),
                    ),
            ),
          ),
        ),
      );
}

class AppReihe extends StatelessWidget {
  const AppReihe({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: tvApps,
        builder: (context, _) => tvApps.favs.isEmpty ? const SizedBox() : Reihe('Apps am Fernseher', h: 63, onTap: () => _alleApps(context), children: [for (final a in tvApps.favs) AppKachel(a)]),
      );
}

Future<void> _alleApps(BuildContext context) => zeigeBlatt(context, 'Apps am Fernseher', (c) => ListenableBuilder(
      listenable: tvApps,
      builder: (_, _) => GridView.count(
        crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 16 / 9, shrinkWrap: true, padding: EdgeInsets.zero, physics: const NeverScrollableScrollPhysics(),
        children: [for (final a in tvApps.list) AppKachel(a, w: null, onTap: () => Navigator.of(c).pop())],
      ),
    ));

class FernseherSeite extends StatefulWidget {
  const FernseherSeite({super.key});
  @override
  State<FernseherSeite> createState() => _FernseherSeiteState();
}

class _FernseherSeiteState extends State<FernseherSeite> {
  double? _vol;
  DateTime _laut = DateTime(0);

  static const _keyb = 'keys_blocked';
  void _taste(String k, {bool lang = false}) {
    HapticFeedback.selectionClick();
    tv.call('key', {'k': k, if (lang) 'long': true}).catchError((Object e) {
      if (e is TvError && e.code == _keyb && DateTime.now().difference(_gemeldet) < const Duration(seconds: 6)) return null;
      _gemeldet = DateTime.now();
      Meldung.zeige(App.fehler(e));
      return null;
    });
  }

  DateTime _gemeldet = DateTime(0);

  void _setze(double v, {bool ende = false}) {
    setState(() => _vol = ende ? null : v);
    if (!ende && DateTime.now().difference(_laut) < const Duration(milliseconds: 120)) return;
    _laut = DateTime.now();
    sende(tv.call('vol', {'set': (v * 100).round()}));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([tv, app]),
        builder: (context, _) {
          final f = Farben.of(context);
          if (!tv.paired) return Seite(children: [const Kopf('Fernseher'), Leer('tv', 'Kein Fernseher verbunden', children: [Knopf('Fernseher verbinden', icon: 'plus', primary: true, onTap: fernseherKoppeln)])]);
          if (tv.link == TvLink.unknown) return Seite(children: [Kopf(tv.name), Leer('tv', 'Der Fernseher kennt dieses Handy nicht mehr', children: [Knopf('Neu verbinden', icon: 'plus', primary: true, onTap: fernseherKoppeln)])]);
          if (!tv.connected) {
            final sucht = tv.link == TvLink.searching;
            return Seite(children: [
              Kopf(tv.name, actions: [Rund('gear', 'Fernseher einstellen', onTap: () => seite(const TvEinstellungen()))]),
              Leer('tv', sucht ? 'Verbindung wird aufgebaut' : app.wifi ? 'Der Fernseher ist nicht erreichbar' : 'Nur im Heimnetz erreichbar', children: [if (sucht) const Dreher() else Knopf('Erneut verbinden', icon: 'reset', primary: true, onTap: tv.networkChanged)]),
            ]);
          }
          final kopf = Kopf(tv.name, actions: [
            Rund('gear', 'Fernseher einstellen', onTap: () => seite(const TvEinstellungen())),
            Rund('power', tv.on ? 'Ausschalten' : 'Einschalten', on: !tv.on, onTap: () => sende(tv.call('power', {'on': !tv.on}))),
          ]);
          if (!tv.on) return Seite(children: [kopf, Leer('power', 'Der Fernseher ist aus', children: [Knopf('Einschalten', icon: 'power', primary: true, onTap: () => sende(tv.call('power', {'on': true})))])]);
          final pad = app.wahl.i('pad'), v = _vol ?? (tv.muted ? 0.0 : (tv.volume ?? 0) / 100);
          return Seite(children: [
            kopf,
            Schmal(child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
                Umschalter(const ['Wischfeld', 'Tasten'], pad, (i) => app.wahl.set('pad', i)),
                AnimatedSwitcher(duration: Zeit.von(context, Zeit.kurz), child: pad == 0 ? Wischfeld(_taste, key: const ValueKey(0)) : Tastenkreuz(_taste, key: const ValueKey(1))),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Rund('ret', 'Zurück', size: 52, onTap: () => _taste('back')),
                    Rund('house', 'Startseite', size: 52, onTap: () => _taste('home')),
                    Rund('sidebar', 'Sidebar', size: 52, onTap: () => _taste('menu')),
                    Rund('keyb', 'Tastatur', size: 52, onTap: () => zeigeBlatt(context, 'Am Fernseher schreiben', (_) => const _Tastatur())),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(spacing: 12, children: [
                    _Laut('minus', 'Leiser', -1),
                    Expanded(child: tv.volume == null ? const SizedBox() : Schieber(v, dick: true, label: 'Lautstärke', onChange: _setze, onEnd: (x) => _setze(x, ende: true))),
                    _Laut('plus', 'Lauter', 1),
                    Rund(tv.muted ? 'mute' : 'speaker', 'Stumm', size: 52, on: tv.muted, onTap: () => sende(tv.call('mute'))),
                  ]),
                ),
              ]),
            )),
            const SizedBox(height: 14),
            ListenableBuilder(
              listenable: tvApps,
              builder: (_, _) => Reihe('', h: 63, unten: 0, children: [
                Druck(
                  label: 'Quelle', onTap: () => zeigeBlatt(context, 'Quelle', (c) => const _Quellen()),
                  child: Griff(
                    r: 16, flach: BoxDecoration(color: f.a(.10), borderRadius: BorderRadius.circular(16), border: Border.all(color: f.a(.16))),
                    child: SizedBox(width: 112, height: 63, child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 8, children: [Ic('source', size: 20, color: f.ink), Text('Quelle', style: disp(14, line: 17, color: f.ink))])),
                  ),
                ),
                for (final a in tvApps.favs) AppKachel(a),
              ]),
            ),
          ]);
        },
      );
}

/// Lautstärke-Taste, beim Halten geht es weiter.
class _Laut extends StatefulWidget {
  const _Laut(this.icon, this.label, this.d);
  final String icon, label;
  final int d;
  @override
  State<_Laut> createState() => _LautState();
}

class _LautState extends State<_Laut> {
  Timer? _t;
  void _tu() {
    HapticFeedback.selectionClick();
    sende(tv.call('vol', {'d': widget.d}));
  }

  void _halt() => _t?.cancel();
  @override
  void dispose() {
    _halt();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerUp: (_) => _halt(), onPointerCancel: (_) => _halt(),
        child: Rund(widget.icon, widget.label, size: 52, ic: 22, onTap: _tu, onLong: () => _t = Timer.periodic(const Duration(milliseconds: 180), (_) => _tu())),
      );
}

typedef Tastendruck = void Function(String key, {bool lang});

/// Wischen bewegt, tippen ist OK, halten ist OK lang.
class Wischfeld extends StatefulWidget {
  const Wischfeld(this.taste, {super.key});
  final Tastendruck taste;
  @override
  State<Wischfeld> createState() => _WischfeldState();
}

class _WischfeldState extends State<Wischfeld> {
  Offset _p = Offset.zero, _von = Offset.zero;
  bool _an = false, _bewegt = false, _lang = false;
  Timer? _t;
  static const _schritt = 36.0;

  void _ende(bool ok) {
    _t?.cancel();
    if (ok && !_bewegt && !_lang) widget.taste('ok');
    setState(() => _an = _lang = false);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    return Semantics(
      label: 'Wischfeld: wischen bewegt, tippen ist OK, halten ist OK lang', onTap: () => widget.taste('ok'), onScrollLeft: () => widget.taste('left'), onScrollRight: () => widget.taste('right'), onScrollUp: () => widget.taste('up'), onScrollDown: () => widget.taste('down'),
      // Fängt das Ziehen ab, damit die Seite nicht mitrollt
      child: GestureDetector(
        onVerticalDragUpdate: (_) {}, onHorizontalDragUpdate: (_) {},
        child: Listener(
          onPointerDown: (e) {
            setState(() {
              _p = _von = e.localPosition;
              _an = true;
              _bewegt = _lang = false;
            });
            _t = Timer(const Duration(milliseconds: 500), () {
              if (_bewegt) return;
              setState(() => _lang = true);
              HapticFeedback.mediumImpact();
              widget.taste('ok', lang: true);
            });
          },
          onPointerMove: (e) {
            setState(() => _p = e.localPosition);
            final d = _p - _von;
            if (d.dx.abs() < _schritt && d.dy.abs() < _schritt || _lang) return;
            _bewegt = true;
            _t?.cancel();
            _von = _p;
            widget.taste(d.dx.abs() > d.dy.abs() ? (d.dx > 0 ? 'right' : 'left') : (d.dy > 0 ? 'down' : 'up'));
          },
          onPointerUp: (_) => _ende(true),
          onPointerCancel: (_) => _ende(false),
          child: Griff(
            r: 40, clip: Clip.antiAlias, flach: BoxDecoration(color: f.a(.07), borderRadius: BorderRadius.circular(40), border: Border.all(color: f.a(.10))),
            child: SizedBox(height: 250, child: CustomPaint(
              painter: _Punkte(f.a(.2)),
              child: Stack(children: [
                Positioned(
                  left: _p.dx - 32, top: _p.dy - 32,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: _an ? 1 : 0, duration: Zeit.druck,
                      child: AnimatedScale(scale: !_an ? .6 : _lang ? 1.25 : 1, duration: Zeit.kurz, curve: Zeit.weich, child: Container(width: 64, height: 64, decoration: BoxDecoration(shape: BoxShape.circle, color: Farben.wisch.withValues(alpha: _lang ? .6 : .35)))),
                    ),
                  ),
                ),
              ]),
            )),
          ),
        ),
      ),
    );
  }
}

class _Punkte extends CustomPainter {
  _Punkte(this.c);
  final Color c;
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()..color = c, nx = (s.width / 22).floor(), ny = (s.height / 22).floor(), x0 = (s.width - (nx - 1) * 22) / 2, y0 = (s.height - (ny - 1) * 22) / 2;
    for (var x = 0; x < nx; x++) {
      for (var y = 0; y < ny; y++) {
        canvas.drawCircle(Offset(x0 + x * 22, y0 + y * 22), 1.5, p);
      }
    }
  }

  @override
  bool shouldRepaint(_Punkte o) => o.c != c;
}

class Tastenkreuz extends StatelessWidget {
  const Tastenkreuz(this.taste, {super.key});
  final Tastendruck taste;
  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    Widget k(Alignment a, String key, String label, int turns) => Align(
          alignment: a,
          child: SizedBox(
            width: a.x == 0 ? 110 : 74, height: a.y == 0 ? 110 : 74,
            child: _Wiederhole(() => taste(key), child: Druck(onTap: () => taste(key), label: label, child: Center(child: RotatedBox(quarterTurns: turns, child: Ic('chevD', size: 24, color: f.ink))))),
          ),
        );
    return Center(
      child: Griff(
        r: 125, flach: BoxDecoration(shape: BoxShape.circle, color: f.a(.08), border: Border.all(color: f.a(.12))),
        child: SizedBox.square(dimension: 250, child: Stack(children: [
          k(Alignment.topCenter, 'up', 'Hoch', 2), k(Alignment.bottomCenter, 'down', 'Runter', 0), k(Alignment.centerLeft, 'left', 'Links', 1), k(Alignment.centerRight, 'right', 'Rechts', 3),
          Center(child: Druck(
            onTap: () => taste('ok'), onLong: () => taste('ok', lang: true), label: 'OK',
            child: Container(width: 100, height: 100, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: f.a(.16)), child: Text('OK', style: disp(20, line: 25, color: f.ink))),
          )),
        ])),
      ),
    );
  }
}

/// Wiederholt eine Taste, solange sie gehalten wird.
class _Wiederhole extends StatefulWidget {
  const _Wiederhole(this.tu, {required this.child});
  final VoidCallback tu;
  final Widget child;
  @override
  State<_Wiederhole> createState() => _WiederholeState();
}

class _WiederholeState extends State<_Wiederhole> {
  Timer? _t;
  void _halt() => _t?.cancel();
  @override
  void dispose() {
    _halt();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _t = Timer(const Duration(milliseconds: 420), () {
          widget.tu();
          _t = Timer.periodic(const Duration(milliseconds: 130), (_) => widget.tu());
        }),
        onPointerUp: (_) => _halt(), onPointerCancel: (_) => _halt(), child: widget.child,
      );
}

class _Tastatur extends StatefulWidget {
  const _Tastatur();
  @override
  State<_Tastatur> createState() => _TastaturState();
}

class _TastaturState extends State<_Tastatur> {
  final _c = TextEditingController();
  Timer? _t;
  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Feld(
        controller: _c, hint: 'Suchen', auto: true, action: TextInputAction.done,
        onChanged: (s) {
          _t?.cancel();
          _t = Timer(const Duration(milliseconds: 150), () => sende(tv.call('text', {'t': s})));
        },
        onDone: (s) {
          _t?.cancel();
          sende(tv.call('text', {'t': s, 'done': true}));
          Navigator.of(context).pop();
        },
      );
}

class _Quellen extends StatefulWidget {
  const _Quellen();
  @override
  State<_Quellen> createState() => _QuellenState();
}

class _QuellenState extends State<_Quellen> {
  final _f = tv.call('sources');
  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _f,
        builder: (context, s) {
          if (s.hasError) return Text(App.fehler(s.error!), textAlign: TextAlign.center, style: txt(15, line: 20, color: Farben.of(context).dim));
          if (!s.hasData) return const Padding(padding: EdgeInsets.all(30), child: Center(child: Dreher()));
          void w(String id) {
            Navigator.of(context).pop();
            sende(tv.call('source', {'id': id}));
          }

          return WahlKasten([for (final q in s.data['sources'] as List) Wahl(q['label'], sel: false, onTap: () => w(q['id'])), Wahl('Quellen-Menü am Fernseher', sel: false, onTap: () => w('menu'))], unten: 0);
        },
      );
}

class TvEinstellungen extends StatefulWidget {
  const TvEinstellungen({super.key});
  @override
  State<TvEinstellungen> createState() => _TvEinstellungenState();
}

class _TvEinstellungenState extends State<TvEinstellungen> {
  Map? _c;
  @override
  void initState() {
    super.initState();
    _tu();
  }

  Future<void> _tu([Map<String, dynamic>? p]) async {
    if (!tv.connected) return;
    if (p != null && _c != null) setState(() => _c = {..._c!, ...p});
    try {
      final r = await tv.call('config', p);
      if (mounted) setState(() => _c = r);
    } catch (e) {
      Meldung.zeige(App.fehler(e));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: tv,
        builder: (context, _) {
          final c = _c, players = [for (final p in c?['players'] as List? ?? []) (p['id'] as String, p['label'] as String)];
          return Seite(schmal: true, children: [
            Unterkopf(tv.name),
            if (tv.connected && c != null) ...[
              Kasten([ChipKasten(const ['Dynamisch', 'Dunkel', 'Hell'], const ['AUTO', 'DARK', 'LIGHT'].indexOf(c['theme'] ?? 'AUTO'), (i) => _tu({'theme': const ['AUTO', 'DARK', 'LIGHT'][i]}))], title: 'Design am Fernseher'),
              Kasten([
                if (players.isNotEmpty) Auswahl('Abspielen mit', [for (final p in players) p.$2], players.indexWhere((p) => p.$1 == c['player']), (i) => _tu({'player': players[i].$1})),
                if (c['airplay'] != null) Schalter('AirPlay-Empfang', c['airplay'] == true, (v) => _tu({'airplay': v})),
              ], title: 'Wiedergabe'),
            ] else
              Kasten([Zeile('Verbindung', right: Verbunden(tv.connected))]),
            Center(child: Knopf('Fernseher entfernen', icon: 'trash', onTap: () => zeigeBlatt(context, '${tv.name} entfernen', (b) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
                  Knopf('Entfernen', icon: 'trash', primary: true, wide: true, onTap: () {
                    Navigator.of(b).pop();
                    if (app.target == 'tv') app.target = 'phone';
                    tv.forget();
                    zuReiter(3);
                  }),
                  Knopf('Abbrechen', wide: true, onTap: () => Navigator.of(b).pop()),
                ])))),
          ]);
        },
      );
}

class ChipKasten extends StatelessWidget {
  const ChipKasten(this.names, this.cur, this.onPick, {super.key});
  final List<String> names;
  final int cur;
  final ValueChanged<int> onPick;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), child: Row(spacing: 8, children: [for (final (i, n) in names.indexed) Chip2(n, sel: i == cur, onTap: () => onPick(i))]));
}
