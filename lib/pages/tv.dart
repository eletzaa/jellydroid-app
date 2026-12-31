import 'dart:async';
import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/app.dart';
import '../core/tv.dart';
import '../core/update.dart';
import '../ui/components.dart';
import 'routes.dart';
import 'setup.dart';
import 'shell.dart';
import 'update.dart';

class TvApp {
  TvApp(this.pkg, this.label, this.fav);
  final String pkg, label;
  final bool fav;
  Uint8List? png;
  bool banner = false;
}

final tvApps = TvApps();

/// Apps on the TV with their pictures, loaded once per connection.
class TvApps extends ChangeNotifier {
  TvApps() {
    tv.addListener(() {
      if (tv.connected && !_loaded) {
        _loaded = true;
        downloadQualities();
      } else if (!tv.connected) {
        _loaded = false;
      }
    });
  }
  bool _loaded = false;
  List<TvApp> list = [];
  List<TvApp> get favs => list.any((a) => a.fav) ? list.where((a) => a.fav).toList() : list.take(6).toList();

  Future<void> downloadQualities() async {
    try {
      final old = {for (final a in list) a.pkg: a};
      list = [for (final a in (await tv.call('apps'))['apps'] as List) TvApp(a['pkg'], a['label'], a['fav'] == true)
          ..png = old[a['pkg']]?.png
          ..banner = old[a['pkg']]?.banner ?? false];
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

class AppTile extends StatelessWidget {
  const AppTile(this.a, {super.key, this.w = 112, this.onTap});
  final TvApp a;
  final double? w;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: w,
        child: Pressable(
          label: a.label,
          onTap: () {
            onTap?.call();
            runRemote(tv.call('launch', {'pkg': a.pkg}).then((_) => Notice.show('${a.label} startet am Fernseher')));
          },
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: a.png != null && a.banner
                  ? Image.memory(a.png!, fit: BoxFit.cover, gaplessPlayback: true)
                  : ColoredBox(
                      color: nameColor(a.label),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 3, children: [
                          if (a.png != null) Flexible(child: ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(a.png!, height: 26))),
                          Text(a.label, maxLines: a.png == null ? 2 : 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: disp(a.png == null ? 14 : 11, line: a.png == null ? 17 : 13, color: Palette.white)),
                        ]),
                      ),
                    ),
            ),
          ),
        ),
      );
}

class AppRow extends StatelessWidget {
  const AppRow({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: tvApps,
        builder: (context, _) => tvApps.favs.isEmpty ? const SizedBox() : MediaRow('Apps am Fernseher', h: 63, onTap: () => _showAllApps(context), children: [for (final a in tvApps.favs) AppTile(a)]),
      );
}

Future<void> _showAllApps(BuildContext context) => showSheet(context, 'Apps am Fernseher', (c) => ListenableBuilder(
      listenable: tvApps,
      builder: (_, _) => GridView.count(
        crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 16 / 9, shrinkWrap: true, padding: EdgeInsets.zero, physics: const NeverScrollableScrollPhysics(),
        children: [for (final a in tvApps.list) AppTile(a, w: null, onTap: () => Navigator.of(c).pop())],
      ),
    ));

class TvPage extends StatefulWidget {
  const TvPage({super.key});
  @override
  State<TvPage> createState() => _TvPageState();
}

class _TvPageState extends State<TvPage> {
  double? _vol;
  DateTime _lastVolume = DateTime(0);

  static const _keyb = 'keys_blocked';
  void _pressKey(String k, {bool lang = false}) {
    HapticFeedback.selectionClick();
    tv.call('key', {'k': k, if (lang) 'long': true}).catchError((Object e) {
      if (e is TvError && e.code == _keyb && DateTime.now().difference(_reportedAt) < const Duration(seconds: 6)) return null;
      _reportedAt = DateTime.now();
      Notice.show(App.errorText(e));
      return null;
    });
  }

  DateTime _reportedAt = DateTime(0);

  void _setValue(double v, {bool last = false}) {
    setState(() => _vol = last ? null : v);
    if (!last && DateTime.now().difference(_lastVolume) < const Duration(milliseconds: 120)) return;
    _lastVolume = DateTime.now();
    runRemote(tv.call('vol', {'set': (v * 100).round()}));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([tv, app]),
        builder: (context, _) {
          if (!tv.paired) return ScrollPage(children: [const PageHeader('Fernseher'), EmptyState('tv', 'Kein Fernseher verbunden', children: [PillButton('Fernseher verbinden', icon: 'plus', primary: true, onTap: openTvPairing)])]);
          if (tv.link == TvLink.unknown) return ScrollPage(children: [PageHeader(tv.name), EmptyState('tv', 'Der Fernseher kennt dieses Handy nicht mehr', children: [PillButton('Neu verbinden', icon: 'plus', primary: true, onTap: openTvPairing)])]);
          if (!tv.connected) {
            final searching = tv.link == TvLink.searching;
            return ScrollPage(children: [
              PageHeader(tv.name, actions: [RoundButton('gear', 'Fernseher einstellen', onTap: () => openPage(const TvSettings()))]),
              EmptyState('tv', searching ? 'Verbindung wird aufgebaut' : app.wifi ? 'Der Fernseher ist nicht erreichbar' : 'Nur im Heimnetz erreichbar', children: [if (searching) const Spinner() else PillButton('Erneut verbinden', icon: 'reset', primary: true, onTap: tv.networkChanged)]),
            ]);
          }
          final header = PageHeader(tv.name, actions: [
            RoundButton('gear', 'Fernseher einstellen', onTap: () => openPage(const TvSettings())),
            RoundButton('power', tv.on ? 'Ausschalten' : 'Einschalten', on: !tv.on, onTap: () => runRemote(tv.call('power', {'on': !tv.on}))),
          ]);
          if (!tv.on) return ScrollPage(children: [header, const UpdateNotice(), EmptyState('power', 'Der Fernseher ist aus', children: [PillButton('Einschalten', icon: 'power', primary: true, onTap: () => runRemote(tv.call('power', {'on': true})))])]);
          final pad = app.prefs.i('pad'), v = _vol ?? (tv.muted ? 0.0 : (tv.volume ?? 0) / 100);
          return ScrollPage(children: [
            header,
            const UpdateNotice(),
            FormWidth(child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
                SegmentSwitch(const ['Wischfeld', 'Tasten'], pad, (i) => app.prefs.set('pad', i)),
                AnimatedSwitcher(duration: Motion.of(context, Motion.short), child: pad == 0 ? SwipePad(_pressKey, key: const ValueKey(0)) : DirectionPad(_pressKey, key: const ValueKey(1))),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: GlassGroup(child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    RoundButton('ret', 'Zurück', size: 52, onTap: () => _pressKey('back')),
                    RoundButton('house', 'Startseite', size: 52, onTap: () => _pressKey('home')),
                    RoundButton('sidebar', 'Sidebar', size: 52, onTap: () => _pressKey('menu')),
                    RoundButton('keyb', 'Tastatur', size: 52, onTap: () => showSheet(context, 'Am Fernseher schreiben', (_) => const _Keyboard())),
                  ])),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: GlassGroup(child: Row(spacing: 12, children: [
                    _VolumeKey('minus', 'Leiser', -1),
                    Expanded(child: tv.volume == null ? const SizedBox() : TrackSlider(v, thick: true, label: 'Lautstärke', onChange: _setValue, onEnd: (x) => _setValue(x, last: true))),
                    _VolumeKey('plus', 'Lauter', 1),
                    RoundButton(tv.muted ? 'mute' : 'speaker', 'Stumm', size: 52, on: tv.muted, onTap: () => runRemote(tv.call('mute'))),
                  ])),
                ),
              ]),
            )),
            const SizedBox(height: 14),
            ListenableBuilder(
              listenable: tvApps,
              builder: (_, _) => MediaRow('', h: 63, below: 0, children: [
                TileKey('Quelle', icon: 'source', size: const Size(112, 63), onTap: () => showSheet(context, 'Quelle', (c) => const _Sources())),
                for (final a in tvApps.favs) AppTile(a),
              ]),
            ),
          ]);
        },
      );
}

/// Volume key, holding it continues.
class _VolumeKey extends StatefulWidget {
  const _VolumeKey(this.icon, this.label, this.d);
  final String icon, label;
  final int d;
  @override
  State<_VolumeKey> createState() => _VolumeKeyState();
}

class _VolumeKeyState extends State<_VolumeKey> {
  Timer? _t;
  void _repeat() {
    HapticFeedback.selectionClick();
    runRemote(tv.call('vol', {'d': widget.d}));
  }

  void _release() => _t?.cancel();
  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerUp: (_) => _release(), onPointerCancel: (_) => _release(),
        child: RoundButton(widget.icon, widget.label, size: 52, ic: 22, onTap: _repeat, onLong: () => _t = Timer.periodic(const Duration(milliseconds: 180), (_) => _repeat())),
      );
}

typedef KeyHandler = void Function(String key, {bool lang});

/// Swiping moves, tapping is OK, holding is a long OK.
class SwipePad extends StatefulWidget {
  const SwipePad(this.pressKey, {super.key});
  final KeyHandler pressKey;
  @override
  State<SwipePad> createState() => _SwipePadState();
}

class _SwipePadState extends State<SwipePad> {
  Offset _p = Offset.zero, _buttonById = Offset.zero;
  bool _pressed = false, _moved = false, _long = false;
  Timer? _t;
  static const _stepSize = 36.0;

  void _finish(bool ok) {
    _t?.cancel();
    if (ok && !_moved && !_long) widget.pressKey('ok');
    setState(() => _pressed = _long = false);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    return Semantics(
      label: 'Wischfeld: wischen bewegt, tippen ist OK, halten ist OK lang', onTap: () => widget.pressKey('ok'), onScrollLeft: () => widget.pressKey('left'), onScrollRight: () => widget.pressKey('right'), onScrollUp: () => widget.pressKey('up'), onScrollDown: () => widget.pressKey('down'),
      // Catches the drag so the page does not scroll along
      child: GestureDetector(
        onVerticalDragUpdate: (_) {}, onHorizontalDragUpdate: (_) {},
        child: Listener(
          onPointerDown: (e) {
            setState(() {
              _p = _buttonById = e.localPosition;
              _pressed = true;
              _moved = _long = false;
            });
            _t = Timer(const Duration(milliseconds: 500), () {
              if (_moved) return;
              setState(() => _long = true);
              HapticFeedback.mediumImpact();
              widget.pressKey('ok', lang: true);
            });
          },
          onPointerMove: (e) {
            setState(() => _p = e.localPosition);
            final d = _p - _buttonById;
            if (d.dx.abs() < _stepSize && d.dy.abs() < _stepSize || _long) return;
            _moved = true;
            _t?.cancel();
            _buttonById = _p;
            widget.pressKey(d.dx.abs() > d.dy.abs() ? (d.dx > 0 ? 'right' : 'left') : (d.dy > 0 ? 'down' : 'up'));
          },
          onPointerUp: (_) => _finish(true),
          onPointerCancel: (_) => _finish(false),
          child: ControlSurface(
            r: 40, clip: Clip.antiAlias, flat: BoxDecoration(color: f.a(.07), borderRadius: BorderRadius.circular(40), border: Border.all(color: f.a(.10))),
            child: SizedBox(height: 250, child: CustomPaint(
              painter: _Dots(f.a(.2)),
              child: Stack(children: [
                Positioned(
                  left: _p.dx - 32, top: _p.dy - 32,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: _pressed ? 1 : 0, duration: Motion.press,
                      child: AnimatedScale(scale: !_pressed ? .6 : _long ? 1.25 : 1, duration: Motion.short, curve: Motion.ease, child: Container(width: 64, height: 64, decoration: BoxDecoration(shape: BoxShape.circle, color: Palette.swipe.withValues(alpha: _long ? .6 : .35)))),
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

class _Dots extends CustomPainter {
  _Dots(this.c);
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
  bool shouldRepaint(_Dots o) => o.c != c;
}

class DirectionPad extends StatelessWidget {
  const DirectionPad(this.pressKey, {super.key});
  final KeyHandler pressKey;
  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    Widget k(Alignment a, String key, String label, int turns) => Align(
          alignment: a,
          child: SizedBox(
            width: a.x == 0 ? 110 : 74, height: a.y == 0 ? 110 : 74,
            child: _KeyRepeat(() => pressKey(key), child: Pressable(onTap: () => pressKey(key), label: label, glow: true, child: Center(child: RotatedBox(quarterTurns: turns, child: Ic('chevD', size: 24, color: f.ink))))),
          ),
        );
    return Center(
      child: ControlSurface(
        r: 125, flat: BoxDecoration(shape: BoxShape.circle, color: f.a(.08), border: Border.all(color: f.a(.12))),
        child: SizedBox.square(dimension: 250, child: Stack(children: [
          k(Alignment.topCenter, 'up', 'Hoch', 2), k(Alignment.bottomCenter, 'down', 'Runter', 0), k(Alignment.centerLeft, 'left', 'Links', 1), k(Alignment.centerRight, 'right', 'Rechts', 3),
          Center(child: OkButton(onTap: () => pressKey('ok'), onLong: () => pressKey('ok', lang: true))),
        ])),
      ),
    );
  }
}

/// Repeats a key as long as it is held.
class _KeyRepeat extends StatefulWidget {
  const _KeyRepeat(this.action, {required this.child});
  final VoidCallback action;
  final Widget child;
  @override
  State<_KeyRepeat> createState() => _KeyRepeatState();
}

class _KeyRepeatState extends State<_KeyRepeat> {
  Timer? _t;
  void _release() => _t?.cancel();
  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _t = Timer(const Duration(milliseconds: 420), () {
          widget.action();
          _t = Timer.periodic(const Duration(milliseconds: 130), (_) => widget.action());
        }),
        onPointerUp: (_) => _release(), onPointerCancel: (_) => _release(), child: widget.child,
      );
}

class _Keyboard extends StatefulWidget {
  const _Keyboard();
  @override
  State<_Keyboard> createState() => _KeyboardState();
}

class _KeyboardState extends State<_Keyboard> {
  final _c = TextEditingController();
  Timer? _t;
  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InputField(
        controller: _c, hint: 'Suchen', auto: true, action: TextInputAction.done,
        onChanged: (s) {
          _t?.cancel();
          _t = Timer(const Duration(milliseconds: 150), () => runRemote(tv.call('text', {'t': s})));
        },
        onDone: (s) {
          _t?.cancel();
          runRemote(tv.call('text', {'t': s, 'done': true}));
          Navigator.of(context).pop();
        },
      );
}

class _Sources extends StatefulWidget {
  const _Sources();
  @override
  State<_Sources> createState() => _SourcesState();
}

class _SourcesState extends State<_Sources> {
  final _f = tv.call('sources');
  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _f,
        builder: (context, s) {
          if (s.hasError) return Text(App.errorText(s.error!), textAlign: TextAlign.center, style: txt(15, line: 20, color: Palette.of(context).dim));
          if (!s.hasData) return const Padding(padding: EdgeInsets.all(30), child: Center(child: Spinner()));
          void w(String id) {
            Navigator.of(context).pop();
            runRemote(tv.call('source', {'id': id}));
          }

          return OptionBox([for (final q in s.data['sources'] as List) OptionRow(q['label'], sel: false, onTap: () => w(q['id'])), OptionRow('Quellen-Menü am Fernseher', sel: false, onTap: () => w('menu'))], below: 0);
        },
      );
}

class TvSettings extends StatefulWidget {
  const TvSettings({super.key});
  @override
  State<TvSettings> createState() => _TvSettingsState();
}

class _TvSettingsState extends State<TvSettings> {
  Map? _c;
  @override
  void initState() {
    super.initState();
    _repeat();
  }

  Future<void> _repeat([Map<String, dynamic>? p]) async {
    if (!tv.connected) return;
    if (p != null && _c != null) setState(() => _c = {..._c!, ...p});
    try {
      final r = await tv.call('config', p);
      if (mounted) setState(() => _c = r);
    } catch (e) {
      Notice.show(App.errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([tv, update]),
        builder: (context, _) {
          final c = _c, players = [for (final p in c?['players'] as List? ?? []) (p['id'] as String, p['label'] as String)];
          return ScrollPage(narrow: true, children: [
            SubpageHeader(tv.name),
            if (tv.connected && c != null) ...[
              RowBox([ChipBox(const ['Dynamisch', 'Dunkel', 'Hell'], const ['AUTO', 'DARK', 'LIGHT'].indexOf(c['theme'] ?? 'AUTO'), (i) => _repeat({'theme': const ['AUTO', 'DARK', 'LIGHT'][i]}))], title: 'Design am Fernseher'),
              RowBox([
                if (players.isNotEmpty) Dropdown('Abspielen mit', [for (final p in players) p.$2], players.indexWhere((p) => p.$1 == c['player']), (i) => _repeat({'player': players[i].$1})),
                if (c['airplay'] != null) ToggleRow('AirPlay-Empfang', c['airplay'] == true, (v) => _repeat({'airplay': v})),
              ], title: 'Wiedergabe'),
            ] else
              RowBox([ListRow('Verbindung', right: ConnectionStatus(tv.connected))]),
            RowBox([
              ListRow('Updates', icon: 'install', value: update.version != null ? 'V${update.version} verfügbar' : update.installed == null ? null : 'V${update.installed}', onTap: () => openPage(const UpdatePage())),
              if (update.pending > 0) ListRow('Noch nicht eingerichtet', icon: 'sliders', value: '${update.pending}', onTap: () => openPage(const FeaturesPage())),
            ], title: 'Jellydroid am Fernseher'),
            Center(child: PillButton('Fernseher entfernen', icon: 'trash', onTap: () => showSheet(context, '${tv.name} entfernen', (b) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
                  PillButton('Entfernen', icon: 'trash', primary: true, wide: true, onTap: () {
                    Navigator.of(b).pop();
                    if (app.target == 'tv') app.target = 'phone';
                    tv.forget();
                    goToTab(3);
                  }),
                  PillButton('Abbrechen', wide: true, onTap: () => Navigator.of(b).pop()),
                ])))),
          ]);
        },
      );
}

class ChipBox extends StatelessWidget {
  const ChipBox(this.names, this.cur, this.onPick, {super.key});
  final List<String> names;
  final int cur;
  final ValueChanged<int> onPick;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), child: Row(spacing: 8, children: [for (final (i, n) in names.indexed) Chip(n, sel: i == cur, onTap: () => onPick(i))]));
}
