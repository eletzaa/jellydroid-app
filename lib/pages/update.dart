import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app.dart';
import '../core/tv.dart';
import '../core/update.dart';
import '../ui/bausteine.dart';
import 'shell.dart';
import 'wege.dart';

/// Hinweis auf eine neue Version oder auf Funktionen, die nach dem Update einzurichten sind.
class UpdateHinweis extends StatelessWidget {
  const UpdateHinweis({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: update,
        builder: (context, _) {
          final v = update.version;
          if (v == null && update.ziel == null) return const SizedBox();
          return Schmal(child: Padding(
            padding: const EdgeInsets.fromLTRB(Mass.rand, 0, Mass.rand, 22),
            child: Knopf(update.ziel != null ? 'V${update.ziel} wird installiert' : 'V$v für ${tv.name} ist da', icon: 'install', wide: true, onTap: () => seite(const UpdateSeite())),
          ));
        },
      );
}

class UpdateSeite extends StatefulWidget {
  const UpdateSeite({super.key});
  @override
  State<UpdateSeite> createState() => _UpdateSeiteState();
}

class _UpdateSeiteState extends State<UpdateSeite> {
  bool _sucht = false;

  @override
  void initState() {
    super.initState();
    update.suche();
  }

  Future<void> _suchen() async {
    setState(() => _sucht = true);
    final ok = await update.suche(sofort: true);
    if (mounted) setState(() => _sucht = false);
    if (!ok) {
      Meldung.zeige('GitHub ist nicht erreichbar');
    } else if (update.version == null) {
      Meldung.zeige('${tv.name} ist aktuell');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([update, tv]),
        builder: (context, _) {
          final f = Farben.of(context), v = update.version, laeuft = update.ziel != null, neu = update.neu;
          Widget text(String t) => Padding(padding: const EdgeInsets.fromLTRB(28, 0, 28, 18), child: Text(t, textAlign: TextAlign.center, style: txt(15, line: 21, color: f.dim)));
          return Seite(schmal: true, children: [
            const Unterkopf('Updates'),
            Kasten([
              Zeile('Installiert', value: update.installed == null ? 'Unbekannt' : 'V${update.installed}'),
              if (v != null) Zeile('Verfügbar', value: 'V$v'),
            ], title: tv.name),
            if (neu.isNotEmpty) Kasten([for (final n in neu) Zeile(n)], title: 'Neu in V$v'),
            if (laeuft) ...[
              if (update.phase == 'loading') Padding(padding: const EdgeInsets.fromLTRB(40, 0, 40, 14), child: Balken(update.prozent / 100)),
              text(switch (update.phase) {
                'loading' => 'Wird geladen · ${update.prozent} %',
                'confirm' => 'Bestätige die Installation am Fernseher',
                'checking' => 'Wird vorbereitet',
                _ => 'Wird installiert',
              }),
              if (update.phase != 'loading' && update.phase != 'confirm') const Center(child: Dreher()),
            ] else ...[
              if (update.fehler != null) text(update.fehler!),
              if (v == null)
                Center(child: Knopf('Nach Updates suchen', icon: 'reset', busy: _sucht, onTap: _suchen))
              else if (!update.kann)
                text('Installiere V$v einmal über den Installer am PC. Weitere Updates startest du dann hier.')
              else if (!tv.connected)
                text('Der Fernseher ist nicht erreichbar')
              else
                Center(child: Knopf('Jetzt aktualisieren', icon: 'install', primary: true, onTap: () => sende(update.starte()))),
            ],
            if (!laeuft && update.offen > 0) ...[
              const SizedBox(height: 26),
              Kasten([Zeile('Noch nicht eingerichtet', value: update.offen == 1 ? '1 Funktion' : '${update.offen} Funktionen', onTap: () => seite(const FunktionenSeite()))], title: update.fertig == null ? 'Einrichtung' : 'V${update.fertig} ist installiert'),
            ],
          ]);
        },
      );
}

/// Funktionen des Fernsehers einrichten. Welche Felder es gibt, bestimmt der Fernseher.
class FunktionenSeite extends StatefulWidget {
  const FunktionenSeite({super.key, this.ruf});

  /// Ersatz für den Fernseher im Test.
  final Future<dynamic> Function(String, [Map<String, dynamic>?])? ruf;
  @override
  State<FunktionenSeite> createState() => _FunktionenSeiteState();
}

class _FunktionenSeiteState extends State<FunktionenSeite> {
  List<Map> _alle = [];

  /// Bleibt fest, solange die Seite offen ist: fertig Eingerichtetes verschwindet nicht unter dem Finger.
  Set<String>? _zeigen;
  String? _fehler;
  final _text = <String, TextEditingController>{};
  bool _da = false;
  Object? _offen;

  @override
  void initState() {
    super.initState();
    tv.addListener(_tv);
    _tv();
  }

  @override
  void dispose() {
    tv.removeListener(_tv);
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _verbunden => widget.ruf != null || tv.connected;

  /// Neu laden nach dem Verbinden und wenn am Fernseher etwas eingerichtet wurde.
  void _tv() {
    final o = tv.state?['todo'];
    if (_verbunden && (!_da || o != _offen)) _lade();
    _da = _verbunden;
    _offen = o;
  }

  Future<void> _lade([Map<String, dynamic>? p]) async {
    try {
      final r = [for (final x in (await (widget.ruf ?? tv.call)('setup', p))['features'] as List) x as Map];
      if (!mounted) return;
      setState(() {
        _alle = r;
        _fehler = null;
        _zeigen ??= {for (final x in r) if (x['done'] != true) x['key'] as String};
      });
    } catch (e) {
      if (!mounted) return;
      if (_zeigen == null) {
        setState(() => _fehler = App.fehler(e));
      } else {
        Meldung.zeige(App.fehler(e));
        if (p != null) unawaited(_lade());
      }
    }
  }

  void _setze(Map fn, Map feld, Object wert) {
    setState(() => feld['value'] = wert);
    _lade({'key': fn['key'], 'field': feld['id'], 'value': wert});
  }

  Future<void> _anmelden() async {
    final u = (await tv.call('setup', {'open': 'homeassistant'}))['url'];
    if (u is String) {
      await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
    } else {
      await _lade();
    }
  }

  Widget _feld(Map fn, Map x) {
    final id = '${fn['key']}.${x['id']}', label = x['label'] as String;
    switch (x['type']) {
      case 'toggle':
        return Schalter(label, x['value'] == true, (v) => _setze(fn, x, v));
      case 'choice':
        final o = [for (final y in x['options'] as List) y as Map];
        return Auswahl(label, [for (final y in o) y['label'] as String], o.indexWhere((y) => y['id'] == x['value']), (i) => _setze(fn, x, o[i]['id']));
      case 'text':
        final c = _text[id] ??= TextEditingController(text: x['value']);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(spacing: 12, children: [
            Feld(label: label, controller: c, action: TextInputAction.done, onChanged: (_) => setState(() {}), onDone: (s) => _setze(fn, x, s.trim())),
            if (c.text.trim() != x['value'] && c.text.trim().isNotEmpty) Knopf('Übernehmen', icon: 'check', primary: true, onTap: () => _setze(fn, x, c.text.trim())),
          ]),
        );
      case 'login':
        return Zeile(label, onTap: () => sende(_anmelden()));
      case 'tv':
        return Zeile(label, value: 'Am Fernseher öffnen', onTap: () => sende(tv.call('setup', {'open': 'tv'})));
      default: // neuere Fernseher kennen vielleicht mehr
        return const SizedBox();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: tv,
        builder: (context, _) {
          final l = _alle.where((x) => _zeigen?.contains(x['key']) ?? false).toList();
          return Seite(schmal: true, children: [
            const Unterkopf('Funktionen einrichten'),
            if (!_verbunden)
              const Leer('tv', 'Der Fernseher ist nicht erreichbar')
            else if (_fehler != null)
              Leer('tv', _fehler!, children: [Knopf('Erneut versuchen', icon: 'reset', primary: true, onTap: _lade)])
            else if (_zeigen == null)
              const Padding(padding: EdgeInsets.only(top: 120), child: Center(child: Dreher()))
            else if (l.isEmpty)
              const Leer('check', 'Alles ist eingerichtet')
            else
              for (final fn in l) Kasten([for (final x in fn['fields'] as List) _feld(fn, x as Map)], title: fn['name']),
          ]);
        },
      );
}
