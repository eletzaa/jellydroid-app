import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/app.dart';
import '../core/jellyfin.dart';
import '../core/net.dart';
import '../core/tv.dart';
import '../ui/components.dart';
import 'now_playing.dart';
import 'routes.dart';
import 'settings.dart';
import 'shell.dart';

/// Opens only the step "Fernseher", e.g. from the settings.
void openTvPairing() => outerNavigator.currentState!.push(FullScreenRoute('setup', const SetupPage(tvOnly: true)));

/// Pairing via a link opened by the phone's camera.
Future<void> pairWith(PairLink l) async {
  if (!app.ready) {
    if (_SetupPageState.current != null) return _SetupPageState.current!._takeOver(l);
    return;
  }
  try {
    await pair(l);
    goToTab(3);
    Notice.show('Fernseher verbunden');
  } catch (e) {
    Notice.show(pairingError(e));
  }
}

Future<void> pair(PairLink l) async {
  final p = Pairing(l.host, l.port);
  try {
    await p.start(qr: true);
    await p.prove(l.secret);
  } finally {
    p.close();
  }
}

String pairingError(Object e) => switch (e) {
      TvError(code: 'wrong_code', :final left) => left == null || left == 0 ? 'Der Code ist abgelaufen' : left == 1 ? 'Falscher Code, noch 1 Versuch' : 'Falscher Code, noch $left Versuche',
      _ => 'Der Fernseher ist nicht erreichbar',
    };

Future<void> _waitForConnection() async {
  for (var i = 0; i < 80 && !tv.connected; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  if (!tv.connected) throw TvError('closed');
}

/// Takes over the accounts of the paired TV. The TV approves a Quick Connect code for that.
Future<void> accountsFromTv() async {
  await _waitForConnection();
  final a = await tv.call('accounts'), j = a['jellyfin'], s = a['seerr'];
  if (j != null) {
    await app.jf.probe(j['url']);
    final (code, secret) = await app.jf.quickStart();
    await tv.call('approve', {'code': code});
    var ok = false;
    for (var i = 0; i < 10 && !(ok = await app.jf.quickCheck(secret)); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    if (!ok) throw TimeoutException('Quick Connect');
    await app.jf.quickFinish(secret);
  }
  if (s != null) await app.seerr.adopt(s['url'], s['cookie'], (s['userId'] as num).toInt());
}

/// Password of the last sign-in, only in memory, so Seerr does not ask for it again.
String? _password;

/// Signs in to Seerr: first without a password via Jellyfin, otherwise with the one just typed.
Future<void> signInToSeerr() async {
  try {
    await app.seerr.loginWith(app.jf);
  } catch (_) {
    if (_password != null) {
      await app.seerr.login(app.jf.userName, _password!);
    } else {
      final ok = await showSheet<bool>(outerNavigator.currentContext!, 'Bei Seerr anmelden', (c) => _SeerrPassword(onDone: () => Navigator.of(c).pop(true)));
      if (ok != true) throw StateError('Nicht bei Seerr angemeldet');
    }
  }
}

class _SeerrPassword extends StatefulWidget {
  const _SeerrPassword({required this.onDone});
  final VoidCallback onDone;
  @override
  State<_SeerrPassword> createState() => _SeerrPasswordState();
}

class _SeerrPasswordState extends State<_SeerrPassword> {
  final _u = TextEditingController(text: app.jf.userName), _p = TextEditingController();
  bool _busy = false;
  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      await app.seerr.login(_u.text.trim(), _p.text);
      widget.onDone();
    } catch (e) {
      Notice.show(App.errorText(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        InputField(label: 'Benutzer', controller: _u, action: TextInputAction.next),
        InputField(label: 'Passwort', controller: _p, password: true, action: TextInputAction.go, onDone: (_) => _submit()),
        PillButton('Anmelden', icon: 'check', primary: true, wide: true, busy: _busy, onTap: _submit),
      ]);
}

class SetupPage extends StatefulWidget {
  const SetupPage({super.key, this.tvOnly = false});
  final bool tvOnly;
  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  static _SetupPageState? current;
  static const _stepNames = ['', 'Jellyfin', 'Anmelden', 'Seerr', 'Fernseher', 'Mitteilungen'];

  /// 0 welcome, 1 to 5 the steps, 6 taken over from the TV.
  late int _k = widget.tvOnly ? 4 : 0;
  final _jf = TextEditingController(text: app.jf.url), _sr = TextEditingController(text: app.seerr.url), _u = TextEditingController(), _p = TextEditingController();
  List<(String, String)> _server = [];
  bool _busy = false, _withJellyfin = true, _takingOver = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (!widget.tvOnly) current = this;
    if (_k == 4) tv.finder.start();
  }

  @override
  void dispose() {
    if (current == this) current = null;
    super.dispose();
  }

  void _goTo(int k) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _k = k;
      _error = null;
      _busy = false;
    });
    if (k == 1) Jellyfin.discover().then((l) => mounted ? setState(() => _server = l) : null);
    if (k == 4) tv.finder.start();
  }

  Future<void> _guarded(Future<void> Function() f, String Function(Object) text) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await f();
    } catch (e) {
      debugPrint('Setup: $e');
      if (mounted) setState(() => _error = text(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  /// An old message no longer fits as soon as something has changed.
  void _onTyped(String _) => setState(() => _error = null);

  void _next() {
    switch (_k) {
      case 1:
        _guarded(() async {
          await app.jf.probe(_jf.text);
          _jf.text = app.jf.url;
          _goTo(app.jf.loggedIn ? 3 : 2);
        }, (_) => 'Unter der Adresse antwortet kein Jellyfin');
      case 3:
        _guarded(() async {
          try {
            await app.seerr.probe(_sr.text);
          } catch (_) {
            throw StateError('Unter der Adresse antwortet kein Seerr');
          }
          _sr.text = app.seerr.url;
          _withJellyfin ? await signInToSeerr() : await app.seerr.login(_u.text.trim(), _p.text);
          _goTo(tv.paired ? 5 : 4);
        }, App.errorText);
      case 5:
        _finishSetup();
    }
  }

  Future<void> _finishSetup() async {
    _password = null;
    await app.finish();
    app.refresh(force: true);
  }

  Future<void> _scan({required bool takeOver}) async {
    final r = await outerNavigator.currentState!.push<Object>(FullScreenRoute('scan', const ScanPage()));
    _takingOver = takeOver;
    if (r is PairLink) {
      takeOver ? _takeOver(r) : _guarded(() async {
        await pair(r);
        _onConnected();
      }, pairingError);
    } else if (r == 'code') {
      _goTo(4);
    }
  }

  Future<void> _takeOver(PairLink l) => _guarded(() async {
        await pair(l);
        await accountsFromTv();
        _goTo(6);
      }, (e) => e is TvError ? pairingError(e) : App.errorText(e));

  void _onConnected() {
    HapticFeedback.mediumImpact();
    if (widget.tvOnly) {
      Navigator.of(context).pop();
      goToTab(3);
      Notice.show('Fernseher verbunden');
    } else if (_takingOver) {
      _takingOver = false;
      _busy = false;
      _guarded(() async {
        await accountsFromTv();
        _goTo(6);
      }, App.errorText);
    } else {
      _goTo(5);
    }
  }

  void _back() {
    if (widget.tvOnly) {
      Navigator.of(context).pop();
    } else if (_takingOver && _k == 4) {
      _takingOver = false;
      _goTo(0);
    } else {
      _goTo(_k == 6 ? 0 : _k == 3 && app.jf.loggedIn ? 1 : _k - 1);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: widget.tvOnly || _k == 0,
        onPopInvokedWithResult: (did, _) => did ? null : _back(),
        child: _k == 0
            ? _welcome(context)
            : PageBackground(
                child: SafeArea(
                  child: FormWidth(child: Padding(
                    // „Weiter“ stays above the keyboard
                    padding: EdgeInsets.fromLTRB(24, 0, 24, 12 + MediaQuery.viewInsetsOf(context).bottom),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SizedBox(
                        height: 60,
                        child: Stack(alignment: Alignment.center, children: [
                          Align(alignment: Alignment.centerLeft, child: Transform.translate(offset: const Offset(-10, 0), child: RoundButton('back', 'Zurück', ic: 20, onTap: _back))),
                          if (!widget.tvOnly && _k < 6) _StepDots(_k),
                        ]),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          child: AnimatedSwitcher(
                            duration: Motion.of(context, Motion.short), reverseDuration: Motion.exit, switchInCurve: Motion.ease,
                            layoutBuilder: (c, p) => Stack(alignment: Alignment.topCenter, children: [...p, ?c]),
                            child: Column(key: ValueKey(_k), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              const SizedBox(height: 14),
                              Semantics(header: true, child: Text(_k == 6 ? 'Vom Fernseher übernommen' : _stepNames[_k], style: disp(34, w: FontWeight.w700, line: 40, spacing: -.03, color: Palette.of(context).ink))),
                              const SizedBox(height: 24),
                              ..._body(context),
                              if (_error != null) Padding(padding: const EdgeInsets.only(top: 14), child: Semantics(liveRegion: true, child: Text(_error!, style: txt(15, line: 20, color: Palette.of(context).errText)))),
                            ]),
                          ),
                        ),
                      ),
                      ..._below(),
                    ]),
                  )),
                ),
              ),
      );

  Widget _welcome(BuildContext context) => DarkPage(
        child: ColoredBox(
          color: Palette.night.bg,
          child: Stack(children: [
            const Positioned(left: -60, right: -60, top: -30, child: _PosterWall()),
            Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, .2, .52, .72], colors: [Palette.night.bg.withValues(alpha: 0), Palette.night.bg.withValues(alpha: 0), Palette.night.bg.withValues(alpha: .75), Palette.night.bg])))),
            SafeArea(
              child: FormWidth(child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Jellydroid', textAlign: TextAlign.center, style: disp(50, w: FontWeight.w700, line: 56, spacing: -.035, color: Palette.white)),
                  const SizedBox(height: 22),
                  if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 14), child: Text(_error!, textAlign: TextAlign.center, style: txt(15, line: 20, color: Palette.night.errText))),
                  PillButton('Einrichten', icon: 'chevR', primary: true, wide: true, h: 54, onTap: _busy ? null : () => _goTo(1)),
                  const SizedBox(height: 10),
                  PillButton('Vom Fernseher übernehmen', icon: 'scan', wide: true, h: 54, busy: _busy, onTap: () => _scan(takeOver: true)),
                ]),
              )),
            ),
          ]),
        ),
      );

  List<Widget> _body(BuildContext context) {
    final f = Palette.of(context);
    Widget heading(String s) => Padding(padding: const EdgeInsets.only(top: 20, bottom: 10), child: Text(s, style: disp(16, line: 20, color: f.ink)));
    return switch (_k) {
      1 => [
          InputField(label: 'Adresse', controller: _jf, hint: 'https://', address: true, action: TextInputAction.go, onChanged: _onTyped, onDone: (_) => _next()),
          if (_server.isNotEmpty) heading('Im Heimnetz gefunden'),
          for (final (n, a) in _server) _FoundTv(n, Uri.tryParse(a)?.host ?? a, 'play', () {
            _jf.text = a;
            _next();
          }),
        ],
      2 => [SignInForm(onDone: () => _goTo(3))],
      3 => [
          InputField(label: 'Adresse', controller: _sr, hint: 'https://', address: true, action: TextInputAction.go, onChanged: _onTyped, onDone: (_) => _next()),
          const SizedBox(height: 14),
          RowBox([ToggleRow('Mit dem Jellyfin-Konto anmelden', _withJellyfin, (v) => setState(() => _withJellyfin = v))], pad: EdgeInsets.zero),
          Expandable(
            open: !_withJellyfin,
            child: Padding(padding: const EdgeInsets.only(top: 14), child: Column(spacing: 14, children: [
              InputField(label: 'E-Mail oder Benutzer', controller: _u, action: TextInputAction.next, onChanged: _onTyped),
              InputField(label: 'Passwort', controller: _p, password: true, action: TextInputAction.go, onChanged: _onTyped, onDone: (_) => _next()),
            ])),
          ),
        ],
      4 => [_TvPicker(onDone: _onConnected)],
      5 => const [NotificationSettings(all: false)],
      _ => [
          for (final (i, (n, ic)) in [if (app.jf.loggedIn) ('Jellyfin', 'play'), if (app.seerr.loggedIn) ('Seerr', 'plus'), ('Fernseher ${tv.name}', 'tv')].indexed)
            Entrance(i, child: Container(
              constraints: const BoxConstraints(minHeight: 68), margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.fromLTRB(12, 0, 20, 0), decoration: BoxDecoration(color: f.a(.08), borderRadius: BorderRadius.circular(34)),
              child: Row(spacing: 14, children: [
                Container(width: 44, height: 44, alignment: Alignment.center, decoration: const BoxDecoration(shape: BoxShape.circle, color: Palette.ok), child: const Ic('check', size: 20, color: Palette.okInk)),
                Expanded(child: Text(n, style: disp(17, line: 22, color: f.ink))),
                Ic(ic, size: 20, color: f.dim),
              ]),
            )),
        ],
    };
  }

  List<Widget> _below() {
    final empty = _k == 1 ? _jf.text.trim().isEmpty : _k == 3 && (_sr.text.trim().isEmpty || (!_withJellyfin && _u.text.trim().isEmpty));
    return [
      const SizedBox(height: 12),
      if (_k == 1 || _k == 3) PillButton('Weiter', icon: 'chevR', primary: true, wide: true, h: 54, busy: _busy, onTap: empty ? null : _next),
      if (_k == 5) PillButton('Fertig', icon: 'check', primary: true, wide: true, h: 54, onTap: _next),
      if (_k == 6) PillButton('Weiter', icon: 'chevR', primary: true, wide: true, h: 54, onTap: () => _goTo(app.jf.loggedIn ? 5 : 1)),
      if (_k == 4) PillButton('QR-Code scannen', icon: 'scan', primary: true, wide: true, h: 54, busy: _busy, onTap: () => _scan(takeOver: _takingOver)),
      if ((_k == 3 || _k == 4) && !widget.tvOnly && !_takingOver) Padding(padding: const EdgeInsets.only(top: 10), child: PillButton('Überspringen', wide: true, h: 54, onTap: () => _goTo(_k == 3 && tv.paired ? 5 : _k + 1))),
    ];
  }
}

/// Dots with a line in between, finished ones are green.
class _StepDots extends StatelessWidget {
  const _StepDots(this.k);
  final int k;
  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    return Semantics(
      label: 'Schritt $k von 5',
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++) ...[
          if (i > 1) Container(width: 20, height: 2, color: i <= k ? Palette.ok : f.a(.22)),
          Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: i < k ? Palette.ok : i == k ? f.ink : f.a(.22), boxShadow: [if (i == k) BoxShadow(color: f.a(.18), spreadRadius: 4)])),
        ],
      ]),
    );
  }
}

class _FoundTv extends StatelessWidget {
  const _FoundTv(this.title, this.sub, this.icon, this.onTap);
  final String title, sub, icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    return Pressable(
      onTap: onTap, scale: .985,
      child: Padding(padding: const EdgeInsets.only(bottom: 10), child: ControlSurface(
        r: 26, flat: BoxDecoration(color: f.a(.08), borderRadius: BorderRadius.circular(26)),
        child: Container(constraints: const BoxConstraints(minHeight: 72), padding: const EdgeInsets.symmetric(horizontal: 18), child: Row(spacing: 14, children: [
          Ic(icon, size: 22, color: f.ink),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: disp(16, line: 21, color: f.ink)), Text(sub, style: txt(13, line: 18, color: f.dim))])),
          Ic('chevR', size: 14, color: f.a(.5)),
        ])),
      )),
    );
  }
}

class _PosterWall extends StatelessWidget {
  const _PosterWall();
  static const _b = ['polarlicht', 'neon', 'meer', 'weltall', 'herbst', 'berge', 'canyon', 'wald', 'stadt', 'see', 'schnee', 'wueste'];
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Transform.rotate(
          angle: -7 * 3.14159 / 180,
          child: Row(spacing: 12, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var s = 0; s < 3; s++)
              Expanded(child: Padding(
                padding: EdgeInsets.only(top: s == 1 ? 34 : 0),
                child: Column(spacing: 12, children: [
                  for (var i = s; i < 12; i += 3) AspectRatio(aspectRatio: 16 / 11, child: ClipRRect(borderRadius: BorderRadius.circular(18), child: Image.asset('assets/bilder/${_b[i]}.jpg', fit: BoxFit.cover))),
                ]),
              )),
          ]),
        ),
      );
}

/// Sign-in to Jellyfin with Quick Connect or password.
class SignInForm extends StatefulWidget {
  const SignInForm({super.key, required this.onDone, this.user = ''});
  final VoidCallback onDone;
  final String user;
  @override
  State<SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<SignInForm> {
  int _kind = 0;
  String? _code, _error;
  String _secret = '';
  Timer? _t;
  bool _busy = false, _asking = false;
  late final _u = TextEditingController(text: widget.user);
  final _p = TextEditingController();

  @override
  void initState() {
    super.initState();
    _quick();
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _quick() async {
    _t?.cancel();
    try {
      final (c, s) = await app.jf.quickStart();
      if (!mounted) return;
      setState(() {
        _code = c;
        _secret = s;
      });
      _t = Timer.periodic(const Duration(seconds: 2), (_) => _check());
    } catch (e) {
      debugPrint('Quick Connect: $e');
      // Turned off on the server
      if (mounted) setState(() => _kind = 1);
    }
  }

  Future<void> _check() async {
    if (_asking) return;
    _asking = true;
    try {
      if (await app.jf.quickCheck(_secret)) {
        _t?.cancel();
        await app.jf.quickFinish(_secret);
        HapticFeedback.mediumImpact();
        if (mounted) widget.onDone();
      }
    } on HttpError {
      // Code expired, get a new one
      await _quick();
    } catch (_) {
    } finally {
      _asking = false;
    }
  }

  void _onTyped(String _) => setState(() => _error = null);

  Future<void> _submit() async {
    if (_busy || _u.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await app.jf.login(_u.text.trim(), _p.text);
      _password = _p.text;
      _t?.cancel();
      if (mounted) widget.onDone();
    } catch (e) {
      if (mounted) setState(() => _error = App.errorText(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SegmentSwitch(const ['Quick Connect', 'Passwort'], _kind, (i) => setState(() => _kind = i)),
      if (_kind == 0) ...[
        const SizedBox(height: 34),
        if (_code == null) const SizedBox(height: 62, child: Center(child: Spinner())) else CodeField(_code!),
        const SizedBox(height: 18),
        Text('Jellyfin öffnen › Profil › Quick Connect', textAlign: TextAlign.center, style: txt(15, line: 20, color: f.dim)),
        const SizedBox(height: 18),
        Center(child: PillButton('Code kopieren', onTap: _code == null ? null : () {
          Clipboard.setData(ClipboardData(text: _code!));
          Notice.show('Code kopiert');
        })),
      ] else ...[
        const SizedBox(height: 20),
        AutofillGroup(child: Column(spacing: 14, children: [
          InputField(label: 'Benutzer', controller: _u, action: TextInputAction.next, onChanged: _onTyped),
          InputField(label: 'Passwort', controller: _p, password: true, action: TextInputAction.go, below: 100, onChanged: _onTyped, onDone: (_) => _submit()),
        ])),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(_error!, style: txt(15, line: 20, color: f.errText))),
        const SizedBox(height: 20),
        PillButton('Anmelden', icon: 'chevR', primary: true, wide: true, h: 54, busy: _busy, onTap: _u.text.trim().isEmpty ? null : _submit),
      ],
    ]);
  }
}

class SignInPage extends StatelessWidget {
  const SignInPage({super.key, this.user = ''});
  final String user;
  @override
  Widget build(BuildContext context) => ScrollPage(narrow: true, children: [
        const SubpageHeader('Anmelden'),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: SignInForm(user: user, onDone: () {
          app.refresh(force: true);
          Navigator.of(context).pop();
          Notice.show('Angemeldet als ${app.jf.userName}');
        })),
      ]);
}

/// Six characters in boxes, with a frame around the next one while typing.
class CodeField extends StatelessWidget {
  const CodeField(this.code, {super.key, this.editing = false});
  final String code;
  final bool editing;
  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    return Semantics(
      label: code.split('').join(' '), excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
          for (var i = 0; i < 6; i++)
            Container(
              width: 48, height: 62, alignment: Alignment.center, margin: EdgeInsets.only(left: i == 3 ? 10 : 0),
              decoration: BoxDecoration(color: f.a(.10), borderRadius: BorderRadius.circular(18), border: editing && i == code.length ? Border.all(width: 2, color: f.ink) : Border.all(color: f.a(.14))),
              child: Text(i < code.length ? code[i] : '', textScaler: TextScaler.noScaling, style: disp(28, w: FontWeight.w700, line: 34, color: f.ink)),
            ),
        ]),
      ),
    );
  }
}

/// TVs on the home network, then the keypad for the code.
class _TvPicker extends StatefulWidget {
  const _TvPicker({required this.onDone});
  final VoidCallback onDone;
  @override
  State<_TvPicker> createState() => _TvPickerState();
}

class _TvPickerState extends State<_TvPicker> {
  Pairing? _p;
  String _code = '';
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _p?.close();
    super.dispose();
  }

  Future<void> _connect(String host, int port) async {
    if (_busy) return;
    final p = Pairing(host, port);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await p.start(qr: false);
      if (!mounted) return p.close();
      setState(() {
        _p = p;
        _code = '';
      });
    } catch (e) {
      p.close();
      if (mounted) setState(() => _error = pairingError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _typeKey(String c) async {
    if (_busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      _error = null;
      _code = c == '<' ? (_code.isEmpty ? '' : _code.substring(0, _code.length - 1)) : _code + c;
    });
    if (_code.length < 6) return;
    _busy = true;
    try {
      await _p!.prove(_code);
      _p = null;
      if (mounted) widget.onDone();
    } catch (e) {
      final rest = e is TvError && e.code == 'wrong_code' && (e.left ?? 0) > 0;
      if (mounted) {
        setState(() {
          _code = '';
          _error = pairingError(e);
          if (!rest) {
            _p?.close();
            _p = null;
          }
        });
      }
    }
    _busy = false;
  }

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    Widget heading(String s) => Padding(padding: const EdgeInsets.only(top: 6, bottom: 10), child: Text(s, style: disp(16, line: 20, color: f.ink)));
    final error = [if (_error != null) Padding(padding: const EdgeInsets.only(top: 16), child: Text(_error!, textAlign: TextAlign.center, style: txt(15, line: 20, color: f.errText)))];
    if (_p != null) {
      Widget key(String c, {double h = 58}) => CharacterKey(c == '<' ? null : c, label: c == '<' ? 'Löschen' : c, icon: 'back', h: h, onTap: () => _typeKey(c));
      const z = '123456789ABCDEF0';
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        heading('Code vom Fernseher'),
        const SizedBox(height: 24),
        CodeField(_code, editing: true),
        ...error,
        const SizedBox(height: 24),
        for (var r = 0; r < 4; r++) Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(spacing: 10, children: [for (var i = 0; i < 4; i++) Expanded(child: key(z[r * 4 + i]))])),
        key('<', h: 48),
      ]);
    }
    return ListenableBuilder(
      listenable: tv.finder,
      builder: (context, _) {
        final l = tv.finder.found;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          heading(l.isEmpty ? 'Sucht im Heimnetz' : 'Im Heimnetz gefunden'),
          if (l.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Center(child: Spinner())),
          for (final t in l) _FoundTv(t.name, 'Jellydroid${t.attrs['ver'] == null ? '' : ' V${t.attrs['ver']}'}', 'tv', () => _connect(t.host, t.port)),
          ...error,
        ]);
      },
    );
  }
}

/// Camera for the QR code on the TV. Returns the link or "code" for typing it by hand.
class ScanPage extends StatefulWidget {
  const ScanPage({super.key});
  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  final _c = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _loaded = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture b) {
    if (_loaded) return;
    for (final x in b.barcodes) {
      final l = PairLink.parse(x.rawValue ?? '');
      if (l == null) continue;
      _loaded = true;
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop(l);
      return;
    }
  }

  @override
  Widget build(BuildContext context) => DarkPage(
        child: ColoredBox(
          color: Palette.black,
          child: Stack(children: [
            Positioned.fill(child: MobileScanner(controller: _c, onDetect: _onDetect, errorBuilder: (_, _) => Center(child: Text('Kein Zugriff auf die Kamera', style: disp(17, line: 22, color: Palette.white))))),
            const Center(child: SizedBox.square(dimension: 250, child: CustomPaint(painter: _Corners()))),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                child: Column(children: [
                  const FullScreenHeader('QR-Code scannen'),
                  const Spacer(),
                  Text('Am Fernseher: Launcher Konfiguration › Handy verbinden', textAlign: TextAlign.center, style: txt(15, line: 20, color: Palette.white.withValues(alpha: .85))),
                  const SizedBox(height: 14),
                  PillButton('Code eingeben', icon: 'keyb', glass: true, onTap: () => Navigator.of(context).pop('code')),
                ]),
              ),
            ),
          ]),
        ),
      );
}

class _Corners extends CustomPainter {
  const _Corners();
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = Palette.white;
    for (var i = 0; i < 4; i++) {
      canvas.save();
      canvas.translate(s.width / 2, s.height / 2);
      canvas.rotate(i * 1.5707963);
      canvas.translate(-s.width / 2, -s.height / 2);
      canvas.drawPath(Path()
        ..moveTo(2, 52)
        ..lineTo(2, 28)
        ..arcToPoint(const Offset(28, 2), radius: const Radius.circular(26))
        ..lineTo(52, 2), p);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Corners o) => false;
}
