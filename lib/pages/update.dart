import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app.dart';
import '../core/tv.dart';
import '../core/update.dart';
import '../ui/components.dart';
import 'routes.dart';
import 'shell.dart';

/// Notice about a new version or features to set up after the update.
class UpdateNotice extends StatelessWidget {
  const UpdateNotice({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: update,
        builder: (context, _) {
          final v = update.version;
          if (v == null && update.targetVersion == null) return const SizedBox();
          return FormWidth(child: Padding(
            padding: const EdgeInsets.fromLTRB(Sizes.margin, 0, Sizes.margin, 22),
            child: PillButton(update.targetVersion != null ? 'V${update.targetVersion} wird installiert' : 'V$v für ${tv.name} ist da', icon: 'install', wide: true, onTap: () => openPage(const UpdatePage())),
          ));
        },
      );
}

class UpdatePage extends StatefulWidget {
  const UpdatePage({super.key});
  @override
  State<UpdatePage> createState() => _UpdatePageState();
}

class _UpdatePageState extends State<UpdatePage> {
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    update.check();
  }

  Future<void> _checkNow() async {
    setState(() => _checking = true);
    final ok = await update.check(force: true);
    if (mounted) setState(() => _checking = false);
    if (!ok) {
      Notice.show('GitHub ist nicht erreichbar');
    } else if (update.version == null) {
      Notice.show('${tv.name} ist aktuell');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([update, tv]),
        builder: (context, _) {
          final f = Palette.of(context), v = update.version, running = update.targetVersion != null, revision = update.newFeatures;
          Widget text(String t) => Padding(padding: const EdgeInsets.fromLTRB(28, 0, 28, 18), child: Text(t, textAlign: TextAlign.center, style: txt(15, line: 21, color: f.dim)));
          return ScrollPage(narrow: true, children: [
            const SubpageHeader('Updates'),
            RowBox([
              ListRow('Installiert', value: update.installed == null ? 'Unbekannt' : 'V${update.installed}'),
              if (v != null) ListRow('Verfügbar', value: 'V$v'),
            ], title: tv.name),
            if (revision.isNotEmpty) RowBox([for (final n in revision) ListRow(n)], title: 'Neu in V$v'),
            if (running) ...[
              if (update.phase == 'loading') Padding(padding: const EdgeInsets.fromLTRB(40, 0, 40, 14), child: ProgressLine(update.percent / 100)),
              text(switch (update.phase) {
                'loading' => 'Wird geladen · ${update.percent} %',
                'confirm' => 'Bestätige die Installation am Fernseher',
                'checking' => 'Wird vorbereitet',
                _ => 'Wird installiert',
              }),
              if (update.phase != 'loading' && update.phase != 'confirm') const Center(child: Spinner()),
            ] else ...[
              if (update.error != null) text(update.error!),
              if (v == null)
                Center(child: PillButton('Nach Updates suchen', icon: 'reset', busy: _checking, onTap: _checkNow))
              else if (!update.supported)
                text('Installiere V$v einmal über den Installer am PC. Weitere Updates startest du dann hier.')
              else if (!tv.connected)
                text('Der Fernseher ist nicht erreichbar')
              else
                Center(child: PillButton('Jetzt aktualisieren', icon: 'install', primary: true, onTap: () => runRemote(update.install()))),
            ],
            if (!running && update.pending > 0) ...[
              const SizedBox(height: 26),
              RowBox([ListRow('Noch nicht eingerichtet', value: update.pending == 1 ? '1 Funktion' : '${update.pending} Funktionen', onTap: () => openPage(const FeaturesPage()))], title: update.finished == null ? 'Einrichtung' : 'V${update.finished} ist installiert'),
            ],
          ]);
        },
      );
}

/// Set up features of the TV. The TV decides which fields there are.
class FeaturesPage extends StatefulWidget {
  const FeaturesPage({super.key, this.caller});

  /// Stand-in for the TV in tests.
  final Future<dynamic> Function(String, [Map<String, dynamic>?])? caller;
  @override
  State<FeaturesPage> createState() => _FeaturesPageState();
}

class _FeaturesPageState extends State<FeaturesPage> {
  List<Map> _all = [];

  /// Stays fixed while the page is open: what has been set up does not vanish under the finger.
  Set<String>? _shownKeys;
  String? _error;
  final _text = <String, TextEditingController>{};
  bool _loaded = false;
  Object? _pending;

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

  bool get _connected => widget.caller != null || tv.connected;

  /// Reload after connecting and when something was set up on the TV.
  void _tv() {
    final o = tv.state?['todo'];
    if (_connected && (!_loaded || o != _pending)) _load();
    _loaded = _connected;
    _pending = o;
  }

  Future<void> _load([Map<String, dynamic>? p]) async {
    try {
      final r = [for (final x in (await (widget.caller ?? tv.call)('setup', p))['features'] as List) x as Map];
      if (!mounted) return;
      setState(() {
        _all = r;
        _error = null;
        _shownKeys ??= {for (final x in r) if (x['done'] != true) x['key'] as String};
      });
    } catch (e) {
      if (!mounted) return;
      if (_shownKeys == null) {
        setState(() => _error = App.errorText(e));
      } else {
        Notice.show(App.errorText(e));
        if (p != null) unawaited(_load());
      }
    }
  }

  void _setValue(Map fn, Map field, Object value) {
    setState(() => field['value'] = value);
    _load({'key': fn['key'], 'field': field['id'], 'value': value});
  }

  Future<void> _register() async {
    final u = (await tv.call('setup', {'open': 'homeassistant'}))['url'];
    if (u is String) {
      await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
    } else {
      await _load();
    }
  }

  Widget _fieldRow(Map fn, Map x) {
    final id = '${fn['key']}.${x['id']}', label = x['label'] as String;
    switch (x['type']) {
      case 'toggle':
        return ToggleRow(label, x['value'] == true, (v) => _setValue(fn, x, v));
      case 'choice':
        final o = [for (final y in x['options'] as List) y as Map];
        return Dropdown(label, [for (final y in o) y['label'] as String], o.indexWhere((y) => y['id'] == x['value']), (i) => _setValue(fn, x, o[i]['id']));
      case 'text':
        final c = _text[id] ??= TextEditingController(text: x['value']);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(spacing: 12, children: [
            InputField(label: label, controller: c, action: TextInputAction.done, onChanged: (_) => setState(() {}), onDone: (s) => _setValue(fn, x, s.trim())),
            if (c.text.trim() != x['value'] && c.text.trim().isNotEmpty) PillButton('Übernehmen', icon: 'check', primary: true, onTap: () => _setValue(fn, x, c.text.trim())),
          ]),
        );
      case 'login':
        return ListRow(label, onTap: () => runRemote(_register()));
      case 'tv':
        return ListRow(label, value: 'Am Fernseher öffnen', onTap: () => runRemote(tv.call('setup', {'open': 'tv'})));
      default: // newer TVs may know more
        return const SizedBox();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: tv,
        builder: (context, _) {
          final l = _all.where((x) => _shownKeys?.contains(x['key']) ?? false).toList();
          return ScrollPage(narrow: true, children: [
            const SubpageHeader('Funktionen einrichten'),
            if (!_connected)
              const EmptyState('tv', 'Der Fernseher ist nicht erreichbar')
            else if (_error != null)
              EmptyState('tv', _error!, children: [PillButton('Erneut versuchen', icon: 'reset', primary: true, onTap: _load)])
            else if (_shownKeys == null)
              const Padding(padding: EdgeInsets.only(top: 120), child: Center(child: Spinner()))
            else if (l.isEmpty)
              const EmptyState('check', 'Alles ist eingerichtet')
            else
              for (final fn in l) RowBox([for (final x in fn['fields'] as List) _fieldRow(fn, x as Map)], title: fn['name']),
          ]);
        },
      );
}
