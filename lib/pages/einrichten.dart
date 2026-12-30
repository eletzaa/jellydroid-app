import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/app.dart';
import '../core/jellyfin.dart';
import '../core/net.dart';
import '../core/tv.dart';
import '../ui/bausteine.dart';
import 'einstellungen.dart';
import 'laeuft.dart';
import 'shell.dart';
import 'wege.dart';

/// Öffnet nur den Schritt "Fernseher", z. B. aus den Einstellungen.
void fernseherKoppeln() => aussen.currentState!.push(Vollbild('einrichten', const EinrichtenSeite(nurTv: true)));

/// Koppeln über einen Link, den die Kamera des Handys geöffnet hat.
Future<void> koppelnMit(PairLink l) async {
  if (!app.ready) {
    if (_EinrichtenSeiteState.offen != null) return _EinrichtenSeiteState.offen!._uebernehmen(l);
    return;
  }
  try {
    await koppeln(l);
    zuReiter(3);
    Meldung.zeige('Fernseher verbunden');
  } catch (e) {
    Meldung.zeige(koppelFehler(e));
  }
}

Future<void> koppeln(PairLink l) async {
  final p = Pairing(l.host, l.port);
  try {
    await p.start(qr: true);
    await p.prove(l.secret);
  } finally {
    p.close();
  }
}

String koppelFehler(Object e) => switch (e) {
      TvError(code: 'wrong_code', :final left) => left == null || left == 0 ? 'Der Code ist abgelaufen' : left == 1 ? 'Falscher Code, noch 1 Versuch' : 'Falscher Code, noch $left Versuche',
      _ => 'Der Fernseher ist nicht erreichbar',
    };

Future<void> _bisVerbunden() async {
  for (var i = 0; i < 80 && !tv.connected; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  if (!tv.connected) throw TvError('closed');
}

/// Übernimmt die Konten des gekoppelten Fernsehers. Der Fernseher bestätigt dafür einen Quick-Connect-Code.
Future<void> kontenVomFernseher() async {
  await _bisVerbunden();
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

/// Passwort der letzten Anmeldung, nur im Arbeitsspeicher, damit Seerr nicht noch einmal danach fragt.
String? _passwort;

/// Meldet bei Seerr an: zuerst ohne Passwort über Jellyfin, sonst mit dem eben getippten.
Future<void> seerrAnmelden() async {
  try {
    await app.seerr.loginWith(app.jf);
  } catch (_) {
    if (_passwort != null) {
      await app.seerr.login(app.jf.userName, _passwort!);
    } else {
      final ok = await zeigeBlatt<bool>(aussen.currentContext!, 'Bei Seerr anmelden', (c) => _SeerrPasswort(onDone: () => Navigator.of(c).pop(true)));
      if (ok != true) throw StateError('Nicht bei Seerr angemeldet');
    }
  }
}

class _SeerrPasswort extends StatefulWidget {
  const _SeerrPasswort({required this.onDone});
  final VoidCallback onDone;
  @override
  State<_SeerrPasswort> createState() => _SeerrPasswortState();
}

class _SeerrPasswortState extends State<_SeerrPasswort> {
  final _u = TextEditingController(text: app.jf.userName), _p = TextEditingController();
  bool _busy = false;
  Future<void> _los() async {
    setState(() => _busy = true);
    try {
      await app.seerr.login(_u.text.trim(), _p.text);
      widget.onDone();
    } catch (e) {
      Meldung.zeige(App.fehler(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        Feld(label: 'Benutzer', controller: _u, action: TextInputAction.next),
        Feld(label: 'Passwort', controller: _p, passwort: true, action: TextInputAction.go, onDone: (_) => _los()),
        Knopf('Anmelden', icon: 'check', primary: true, wide: true, busy: _busy, onTap: _los),
      ]);
}

class EinrichtenSeite extends StatefulWidget {
  const EinrichtenSeite({super.key, this.nurTv = false});
  final bool nurTv;
  @override
  State<EinrichtenSeite> createState() => _EinrichtenSeiteState();
}

class _EinrichtenSeiteState extends State<EinrichtenSeite> {
  static _EinrichtenSeiteState? offen;
  static const _namen = ['', 'Jellyfin', 'Anmelden', 'Seerr', 'Fernseher', 'Mitteilungen'];

  /// 0 Willkommen, 1 bis 5 die Schritte, 6 vom Fernseher übernommen.
  late int _k = widget.nurTv ? 4 : 0;
  final _jf = TextEditingController(text: app.jf.url), _sr = TextEditingController(text: app.seerr.url), _u = TextEditingController(), _p = TextEditingController();
  List<(String, String)> _server = [];
  bool _busy = false, _mitJf = true, _ueber = false;
  String? _fehler;

  @override
  void initState() {
    super.initState();
    if (!widget.nurTv) offen = this;
    if (_k == 4) tv.finder.start();
  }

  @override
  void dispose() {
    if (offen == this) offen = null;
    super.dispose();
  }

  void _zu(int k) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _k = k;
      _fehler = null;
      _busy = false;
    });
    if (k == 1) Jellyfin.discover().then((l) => mounted ? setState(() => _server = l) : null);
    if (k == 4) tv.finder.start();
  }

  Future<void> _mit(Future<void> Function() f, String Function(Object) text) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _fehler = null;
    });
    try {
      await f();
    } catch (e) {
      debugPrint('Einrichten: $e');
      if (mounted) setState(() => _fehler = text(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  /// Eine alte Meldung passt nicht mehr, sobald etwas geändert ist.
  void _getippt(String _) => setState(() => _fehler = null);

  void _weiter() {
    switch (_k) {
      case 1:
        _mit(() async {
          await app.jf.probe(_jf.text);
          _jf.text = app.jf.url;
          _zu(app.jf.loggedIn ? 3 : 2);
        }, (_) => 'Unter der Adresse antwortet kein Jellyfin');
      case 3:
        _mit(() async {
          try {
            await app.seerr.probe(_sr.text);
          } catch (_) {
            throw StateError('Unter der Adresse antwortet kein Seerr');
          }
          _sr.text = app.seerr.url;
          _mitJf ? await seerrAnmelden() : await app.seerr.login(_u.text.trim(), _p.text);
          _zu(tv.paired ? 5 : 4);
        }, App.fehler);
      case 5:
        _fertig();
    }
  }

  Future<void> _fertig() async {
    _passwort = null;
    await app.finish();
    app.refresh(force: true);
  }

  Future<void> _scanne({required bool ueber}) async {
    final r = await aussen.currentState!.push<Object>(Vollbild('scan', const ScanSeite()));
    _ueber = ueber;
    if (r is PairLink) {
      ueber ? _uebernehmen(r) : _mit(() async {
        await koppeln(r);
        _verbunden();
      }, koppelFehler);
    } else if (r == 'code') {
      _zu(4);
    }
  }

  Future<void> _uebernehmen(PairLink l) => _mit(() async {
        await koppeln(l);
        await kontenVomFernseher();
        _zu(6);
      }, (e) => e is TvError ? koppelFehler(e) : App.fehler(e));

  void _verbunden() {
    HapticFeedback.mediumImpact();
    if (widget.nurTv) {
      Navigator.of(context).pop();
      zuReiter(3);
      Meldung.zeige('Fernseher verbunden');
    } else if (_ueber) {
      _ueber = false;
      _busy = false;
      _mit(() async {
        await kontenVomFernseher();
        _zu(6);
      }, App.fehler);
    } else {
      _zu(5);
    }
  }

  void _zurueck() {
    if (widget.nurTv) {
      Navigator.of(context).pop();
    } else if (_ueber && _k == 4) {
      _ueber = false;
      _zu(0);
    } else {
      _zu(_k == 6 ? 0 : _k == 3 && app.jf.loggedIn ? 1 : _k - 1);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: widget.nurTv || _k == 0,
        onPopInvokedWithResult: (did, _) => did ? null : _zurueck(),
        child: _k == 0
            ? _willkommen(context)
            : Grund(
                child: SafeArea(
                  child: Schmal(child: Padding(
                    // „Weiter“ bleibt über der Tastatur
                    padding: EdgeInsets.fromLTRB(24, 0, 24, 12 + MediaQuery.viewInsetsOf(context).bottom),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SizedBox(
                        height: 60,
                        child: Stack(alignment: Alignment.center, children: [
                          Align(alignment: Alignment.centerLeft, child: Transform.translate(offset: const Offset(-10, 0), child: Rund('back', 'Zurück', ic: 20, onTap: _zurueck))),
                          if (!widget.nurTv && _k < 6) _Schritte(_k),
                        ]),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          child: AnimatedSwitcher(
                            duration: Zeit.von(context, Zeit.kurz), reverseDuration: Zeit.raus, switchInCurve: Zeit.weich,
                            layoutBuilder: (c, p) => Stack(alignment: Alignment.topCenter, children: [...p, ?c]),
                            child: Column(key: ValueKey(_k), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              const SizedBox(height: 14),
                              Semantics(header: true, child: Text(_k == 6 ? 'Vom Fernseher übernommen' : _namen[_k], style: disp(34, w: FontWeight.w700, line: 40, spacing: -.03, color: Farben.of(context).ink))),
                              const SizedBox(height: 24),
                              ..._inhalt(context),
                              if (_fehler != null) Padding(padding: const EdgeInsets.only(top: 14), child: Semantics(liveRegion: true, child: Text(_fehler!, style: txt(15, line: 20, color: Farben.of(context).erText)))),
                            ]),
                          ),
                        ),
                      ),
                      ..._unten(),
                    ]),
                  )),
                ),
              ),
      );

  Widget _willkommen(BuildContext context) => Nacht(
        child: ColoredBox(
          color: Farben.nacht.bg,
          child: Stack(children: [
            const Positioned(left: -60, right: -60, top: -30, child: _Mosaik()),
            Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, .2, .52, .72], colors: [Farben.nacht.bg.withValues(alpha: 0), Farben.nacht.bg.withValues(alpha: 0), Farben.nacht.bg.withValues(alpha: .75), Farben.nacht.bg])))),
            SafeArea(
              child: Schmal(child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Jellydroid', textAlign: TextAlign.center, style: disp(50, w: FontWeight.w700, line: 56, spacing: -.035, color: Farben.weiss)),
                  const SizedBox(height: 22),
                  if (_fehler != null) Padding(padding: const EdgeInsets.only(bottom: 14), child: Text(_fehler!, textAlign: TextAlign.center, style: txt(15, line: 20, color: Farben.nacht.erText))),
                  Knopf('Einrichten', icon: 'chevR', primary: true, wide: true, h: 54, onTap: _busy ? null : () => _zu(1)),
                  const SizedBox(height: 10),
                  Knopf('Vom Fernseher übernehmen', icon: 'scan', wide: true, h: 54, busy: _busy, onTap: () => _scanne(ueber: true)),
                ]),
              )),
            ),
          ]),
        ),
      );

  List<Widget> _inhalt(BuildContext context) {
    final f = Farben.of(context);
    Widget ueber(String s) => Padding(padding: const EdgeInsets.only(top: 20, bottom: 10), child: Text(s, style: disp(16, line: 20, color: f.ink)));
    return switch (_k) {
      1 => [
          Feld(label: 'Adresse', controller: _jf, hint: 'https://', adresse: true, action: TextInputAction.go, onChanged: _getippt, onDone: (_) => _weiter()),
          if (_server.isNotEmpty) ueber('Im Heimnetz gefunden'),
          for (final (n, a) in _server) _Fund(n, Uri.tryParse(a)?.host ?? a, 'play', () {
            _jf.text = a;
            _weiter();
          }),
        ],
      2 => [AnmeldeForm(onDone: () => _zu(3))],
      3 => [
          Feld(label: 'Adresse', controller: _sr, hint: 'https://', adresse: true, action: TextInputAction.go, onChanged: _getippt, onDone: (_) => _weiter()),
          const SizedBox(height: 14),
          Kasten([Schalter('Mit dem Jellyfin-Konto anmelden', _mitJf, (v) => setState(() => _mitJf = v))], pad: EdgeInsets.zero),
          Aufklapp(
            open: !_mitJf,
            child: Padding(padding: const EdgeInsets.only(top: 14), child: Column(spacing: 14, children: [
              Feld(label: 'E-Mail oder Benutzer', controller: _u, action: TextInputAction.next, onChanged: _getippt),
              Feld(label: 'Passwort', controller: _p, passwort: true, action: TextInputAction.go, onChanged: _getippt, onDone: (_) => _weiter()),
            ])),
          ),
        ],
      4 => [_TvWahl(onDone: _verbunden)],
      5 => const [MitteilungenListe(alle: false)],
      _ => [
          for (final (i, (n, ic)) in [if (app.jf.loggedIn) ('Jellyfin', 'play'), if (app.seerr.loggedIn) ('Seerr', 'plus'), ('Fernseher ${tv.name}', 'tv')].indexed)
            Auftritt(i, child: Container(
              constraints: const BoxConstraints(minHeight: 68), margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.fromLTRB(12, 0, 20, 0), decoration: BoxDecoration(color: f.a(.08), borderRadius: BorderRadius.circular(34)),
              child: Row(spacing: 14, children: [
                Container(width: 44, height: 44, alignment: Alignment.center, decoration: const BoxDecoration(shape: BoxShape.circle, color: Farben.ok), child: const Ic('check', size: 20, color: Farben.okInk)),
                Expanded(child: Text(n, style: disp(17, line: 22, color: f.ink))),
                Ic(ic, size: 20, color: f.dim),
              ]),
            )),
        ],
    };
  }

  List<Widget> _unten() {
    final leer = _k == 1 ? _jf.text.trim().isEmpty : _k == 3 && (_sr.text.trim().isEmpty || (!_mitJf && _u.text.trim().isEmpty));
    return [
      const SizedBox(height: 12),
      if (_k == 1 || _k == 3) Knopf('Weiter', icon: 'chevR', primary: true, wide: true, h: 54, busy: _busy, onTap: leer ? null : _weiter),
      if (_k == 5) Knopf('Fertig', icon: 'check', primary: true, wide: true, h: 54, onTap: _weiter),
      if (_k == 6) Knopf('Weiter', icon: 'chevR', primary: true, wide: true, h: 54, onTap: () => _zu(app.jf.loggedIn ? 5 : 1)),
      if (_k == 4) Knopf('QR-Code scannen', icon: 'scan', primary: true, wide: true, h: 54, busy: _busy, onTap: () => _scanne(ueber: _ueber)),
      if ((_k == 3 || _k == 4) && !widget.nurTv && !_ueber) Padding(padding: const EdgeInsets.only(top: 10), child: Knopf('Überspringen', wide: true, h: 54, onTap: () => _zu(_k == 3 && tv.paired ? 5 : _k + 1))),
    ];
  }
}

/// Punkte mit Linie dazwischen, erledigte sind grün.
class _Schritte extends StatelessWidget {
  const _Schritte(this.k);
  final int k;
  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    return Semantics(
      label: 'Schritt $k von 5',
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++) ...[
          if (i > 1) Container(width: 20, height: 2, color: i <= k ? Farben.ok : f.a(.22)),
          Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: i < k ? Farben.ok : i == k ? f.ink : f.a(.22), boxShadow: [if (i == k) BoxShadow(color: f.a(.18), spreadRadius: 4)])),
        ],
      ]),
    );
  }
}

class _Fund extends StatelessWidget {
  const _Fund(this.title, this.sub, this.icon, this.onTap);
  final String title, sub, icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    return Druck(
      onTap: onTap, scale: .985,
      child: Padding(padding: const EdgeInsets.only(bottom: 10), child: Griff(
        r: 26, flach: BoxDecoration(color: f.a(.08), borderRadius: BorderRadius.circular(26)),
        child: Container(constraints: const BoxConstraints(minHeight: 72), padding: const EdgeInsets.symmetric(horizontal: 18), child: Row(spacing: 14, children: [
          Ic(icon, size: 22, color: f.ink),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: disp(16, line: 21, color: f.ink)), Text(sub, style: txt(13, line: 18, color: f.dim))])),
          Ic('chevR', size: 14, color: f.a(.5)),
        ])),
      )),
    );
  }
}

class _Mosaik extends StatelessWidget {
  const _Mosaik();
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

/// Anmeldung bei Jellyfin mit Quick Connect oder Passwort.
class AnmeldeForm extends StatefulWidget {
  const AnmeldeForm({super.key, required this.onDone, this.benutzer = ''});
  final VoidCallback onDone;
  final String benutzer;
  @override
  State<AnmeldeForm> createState() => _AnmeldeFormState();
}

class _AnmeldeFormState extends State<AnmeldeForm> {
  int _art = 0;
  String? _code, _fehler;
  String _secret = '';
  Timer? _t;
  bool _busy = false, _fragt = false;
  late final _u = TextEditingController(text: widget.benutzer);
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
      _t = Timer.periodic(const Duration(seconds: 2), (_) => _pruefe());
    } catch (e) {
      debugPrint('Quick Connect: $e');
      // Auf dem Server abgeschaltet
      if (mounted) setState(() => _art = 1);
    }
  }

  Future<void> _pruefe() async {
    if (_fragt) return;
    _fragt = true;
    try {
      if (await app.jf.quickCheck(_secret)) {
        _t?.cancel();
        await app.jf.quickFinish(_secret);
        HapticFeedback.mediumImpact();
        if (mounted) widget.onDone();
      }
    } on HttpError {
      // Code abgelaufen, neuen holen
      await _quick();
    } catch (_) {
    } finally {
      _fragt = false;
    }
  }

  void _getippt(String _) => setState(() => _fehler = null);

  Future<void> _los() async {
    if (_busy || _u.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _fehler = null;
    });
    try {
      await app.jf.login(_u.text.trim(), _p.text);
      _passwort = _p.text;
      _t?.cancel();
      if (mounted) widget.onDone();
    } catch (e) {
      if (mounted) setState(() => _fehler = App.fehler(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Umschalter(const ['Quick Connect', 'Passwort'], _art, (i) => setState(() => _art = i)),
      if (_art == 0) ...[
        const SizedBox(height: 34),
        if (_code == null) const SizedBox(height: 62, child: Center(child: Dreher())) else Codefeld(_code!),
        const SizedBox(height: 18),
        Text('Jellyfin öffnen › Profil › Quick Connect', textAlign: TextAlign.center, style: txt(15, line: 20, color: f.dim)),
        const SizedBox(height: 18),
        Center(child: Knopf('Code kopieren', onTap: _code == null ? null : () {
          Clipboard.setData(ClipboardData(text: _code!));
          Meldung.zeige('Code kopiert');
        })),
      ] else ...[
        const SizedBox(height: 20),
        AutofillGroup(child: Column(spacing: 14, children: [
          Feld(label: 'Benutzer', controller: _u, action: TextInputAction.next, onChanged: _getippt),
          Feld(label: 'Passwort', controller: _p, passwort: true, action: TextInputAction.go, unten: 100, onChanged: _getippt, onDone: (_) => _los()),
        ])),
        if (_fehler != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(_fehler!, style: txt(15, line: 20, color: f.erText))),
        const SizedBox(height: 20),
        Knopf('Anmelden', icon: 'chevR', primary: true, wide: true, h: 54, busy: _busy, onTap: _u.text.trim().isEmpty ? null : _los),
      ],
    ]);
  }
}

class AnmeldenSeite extends StatelessWidget {
  const AnmeldenSeite({super.key, this.benutzer = ''});
  final String benutzer;
  @override
  Widget build(BuildContext context) => Seite(schmal: true, children: [
        const Unterkopf('Anmelden'),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: AnmeldeForm(benutzer: benutzer, onDone: () {
          app.refresh(force: true);
          Navigator.of(context).pop();
          Meldung.zeige('Angemeldet als ${app.jf.userName}');
        })),
      ]);
}

/// Sechs Zeichen in Kästen, beim Tippen mit Rahmen um das nächste.
class Codefeld extends StatelessWidget {
  const Codefeld(this.code, {super.key, this.eingabe = false});
  final String code;
  final bool eingabe;
  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    return Semantics(
      label: code.split('').join(' '), excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
          for (var i = 0; i < 6; i++)
            Container(
              width: 48, height: 62, alignment: Alignment.center, margin: EdgeInsets.only(left: i == 3 ? 10 : 0),
              decoration: BoxDecoration(color: f.a(.10), borderRadius: BorderRadius.circular(18), border: eingabe && i == code.length ? Border.all(width: 2, color: f.ink) : Border.all(color: f.a(.14))),
              child: Text(i < code.length ? code[i] : '', textScaler: TextScaler.noScaling, style: disp(28, w: FontWeight.w700, line: 34, color: f.ink)),
            ),
        ]),
      ),
    );
  }
}

/// Fernseher im Heimnetz, danach das Tastenfeld für den Code.
class _TvWahl extends StatefulWidget {
  const _TvWahl({required this.onDone});
  final VoidCallback onDone;
  @override
  State<_TvWahl> createState() => _TvWahlState();
}

class _TvWahlState extends State<_TvWahl> {
  Pairing? _p;
  String _code = '';
  String? _fehler;
  bool _busy = false;

  @override
  void dispose() {
    _p?.close();
    super.dispose();
  }

  Future<void> _verbinde(String host, int port) async {
    if (_busy) return;
    final p = Pairing(host, port);
    setState(() {
      _busy = true;
      _fehler = null;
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
      if (mounted) setState(() => _fehler = koppelFehler(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _taste(String c) async {
    if (_busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      _fehler = null;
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
          _fehler = koppelFehler(e);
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
    final f = Farben.of(context);
    Widget ueber(String s) => Padding(padding: const EdgeInsets.only(top: 6, bottom: 10), child: Text(s, style: disp(16, line: 20, color: f.ink)));
    final fehler = [if (_fehler != null) Padding(padding: const EdgeInsets.only(top: 16), child: Text(_fehler!, textAlign: TextAlign.center, style: txt(15, line: 20, color: f.erText)))];
    if (_p != null) {
      Widget taste(String c, {double h = 58}) => Druck(
            onTap: () => _taste(c), label: c == '<' ? 'Löschen' : c,
            child: Griff(r: h / 2, flach: BoxDecoration(color: f.a(.09), borderRadius: BorderRadius.circular(29)), child: Container(height: h, alignment: Alignment.center, child: c == '<' ? Ic('back', size: 18, color: f.ink) : Text(c, style: disp(22, line: 28, color: f.ink)))),
          );
      const z = '123456789ABCDEF0';
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ueber('Code vom Fernseher'),
        const SizedBox(height: 24),
        Codefeld(_code, eingabe: true),
        ...fehler,
        const SizedBox(height: 24),
        for (var r = 0; r < 4; r++) Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(spacing: 10, children: [for (var i = 0; i < 4; i++) Expanded(child: taste(z[r * 4 + i]))])),
        taste('<', h: 48),
      ]);
    }
    return ListenableBuilder(
      listenable: tv.finder,
      builder: (context, _) {
        final l = tv.finder.found;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ueber(l.isEmpty ? 'Sucht im Heimnetz' : 'Im Heimnetz gefunden'),
          if (l.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Center(child: Dreher())),
          for (final t in l) _Fund(t.name, 'Jellydroid${t.attrs['ver'] == null ? '' : ' V${t.attrs['ver']}'}', 'tv', () => _verbinde(t.host, t.port)),
          ...fehler,
        ]);
      },
    );
  }
}

/// Kamera für den QR-Code am Fernseher. Gibt den Link zurück oder "code" für die Eingabe von Hand.
class ScanSeite extends StatefulWidget {
  const ScanSeite({super.key});
  @override
  State<ScanSeite> createState() => _ScanSeiteState();
}

class _ScanSeiteState extends State<ScanSeite> {
  final _c = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _da = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _gefunden(BarcodeCapture b) {
    if (_da) return;
    for (final x in b.barcodes) {
      final l = PairLink.parse(x.rawValue ?? '');
      if (l == null) continue;
      _da = true;
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop(l);
      return;
    }
  }

  @override
  Widget build(BuildContext context) => Nacht(
        child: ColoredBox(
          color: Farben.schwarz,
          child: Stack(children: [
            Positioned.fill(child: MobileScanner(controller: _c, onDetect: _gefunden, errorBuilder: (_, _) => Center(child: Text('Kein Zugriff auf die Kamera', style: disp(17, line: 22, color: Farben.weiss))))),
            const Center(child: SizedBox.square(dimension: 250, child: CustomPaint(painter: _Ecken()))),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                child: Column(children: [
                  const Fensterkopf('QR-Code scannen'),
                  const Spacer(),
                  Text('Am Fernseher: Launcher Konfiguration › Handy verbinden', textAlign: TextAlign.center, style: txt(15, line: 20, color: Farben.weiss.withValues(alpha: .85))),
                  const SizedBox(height: 14),
                  Knopf('Code eingeben', icon: 'keyb', glas: true, onTap: () => Navigator.of(context).pop('code')),
                ]),
              ),
            ),
          ]),
        ),
      );
}

class _Ecken extends CustomPainter {
  const _Ecken();
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = Farben.weiss;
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
  bool shouldRepaint(_Ecken o) => false;
}
