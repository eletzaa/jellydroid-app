import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/app.dart';
import '../core/cast.dart';
import '../core/discovery.dart';
import '../core/downloads.dart';
import '../core/models.dart';
import '../core/tv.dart';
import '../player/native.dart';
import '../player/play.dart';
import '../ui/components.dart';
import '../ui/tiles.dart';
import 'now_playing.dart';
import 'player.dart';
import 'routes.dart';
import 'setup.dart';

/// Where playback would start right now: phone, tv or a Chromecast in reach.
String get activeTarget {
  final t = app.target;
  if (t == 'tv') return tv.connected ? 'tv' : 'phone';
  if (t == 'phone') return t;
  return chromecast(t) != null ? t : 'phone';
}

Found? chromecast(String name) => play.chromecast?.name == name ? play.chromecast : cast.devices.where((f) => f.name == name).firstOrNull;
String get thisDevice => isIos ? 'Dieses iPhone' : 'Dieses Telefon';
String targetName(String z) => z == 'phone' ? thisDevice : z == 'tv' ? tv.name : Cast.nameOf(chromecast(z)!);

void openPlayer() {
  if (fullScreen == 'player') return;
  outerNavigator.currentState!.push(FullScreenRoute('player', const PlayerPage()));
}

void openNowPlaying() {
  if (fullScreen == 'nowPlaying') return;
  outerNavigator.currentState!.push(FullScreenRoute('nowPlaying', const NowPlayingPage()));
}

/// Starts a title on the chosen device.
Future<void> startPlayback(Media m, {Duration? from, String? on}) async {
  final z = on ?? activeTarget;
  HapticFeedback.lightImpact();
  try {
    if (z == 'tv') {
      if (play.active) await play.stop();
      await tv.play(m.isSeerr ? m.jellyfinId! : m.id, pos: from);
      openNowPlaying();
    } else if (z != 'phone') {
      final f = play.start(m, from: from, on: chromecast(z));
      openNowPlaying();
      await f;
    } else {
      final f = play.start(m, from: from);
      play.airplay ? openNowPlaying() : openPlayer();
      await f;
    }
  } catch (e) {
    Notice.show(App.errorText(e));
    if (fullScreen == 'nowPlaying' && !play.active && tv.player == null) outerNavigator.currentState!.pop();
  }
}

/// Switches the device. If something is playing it continues there at the same position.
Future<void> switchDevice(String z) async {
  final source = tv.player != null && !play.active ? 'tv' : play.chromecast?.name ?? 'phone', wasPlaying = play.active || (source == 'tv' && app.target == 'tv');
  app.target = z;
  app.changed();
  if (!wasPlaying || z == source) return;
  try {
    if (source == 'tv') {
      final (id, pos, _, _) = await tv.take();
      await startPlayback(await app.jf.item(id), from: pos, on: z);
    } else {
      final old = await play.stop();
      if (old == null) return;
      final (m, pos, a, s) = old;
      if (z == 'tv') {
        await tv.play(m.id, pos: pos, audio: a < 0 ? null : a, sub: s);
        _replace(FullScreenRoute('nowPlaying', const NowPlayingPage()));
      } else {
        final f = play.start(m, from: pos, on: z == 'phone' ? null : chromecast(z), audioIndex: a, subIndex: s);
        _replace(z == 'phone' ? FullScreenRoute('player', const PlayerPage()) : FullScreenRoute('nowPlaying', const NowPlayingPage()));
        await f;
      }
    }
  } catch (e) {
    Notice.show(App.errorText(e));
  }
}

/// AirPlay appends a number to equal names on the network: "Wohnzimmer (2)".
bool sameTv(String a, String b) {
  String n(String s) => s.replaceFirst(RegExp(r'\s*\(\d+\)\s*$'), '').trim().toLowerCase();
  return n(a).isNotEmpty && n(a) == n(b);
}

bool _handingOver = false;

/// The AirPlay picker of iOS also lists the Jellydroid TV. Depending on its version it accepts
/// only screen mirroring there, so it plays the title by itself.
Future<void> airplaySelected(String name) async {
  if (_handingOver || play.chromecast != null) return;
  _handingOver = true;
  try {
    if (!tv.paired) {
      await tv.finder.start();
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!tv.paired && !play.airplay && tv.finder.found.any((f) => sameTv(f.name, name))) Notice.show('$name zuerst unter „Fernseher“ verbinden');
      return;
    }
    if (!sameTv(tv.name, name)) return;
    for (var i = 0; i < 20 && tv.link == TvLink.searching; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    if (!tv.connected) {
      if (!play.airplay) Notice.show('${tv.name} ist gerade nicht erreichbar');
      return;
    }
    await Native.stayHere();
    await switchDevice('tv');
  } finally {
    _handingOver = false;
  }
}

void _replace(FullScreenRoute r) {
  if (fullScreen == r.name) return;
  fullScreen == null ? outerNavigator.currentState!.push(r) : outerNavigator.currentState!.pushReplacement(r);
}

/// Brings playback from the TV or Chromecast to this device.
Future<void> continueHere() async {
  if (play.airplay) return Native.airplay();
  if (play.active) return switchDevice('phone');
  app.target = 'tv';
  await switchDevice('phone');
}

/// Button "Abspielen auf" in the headers, green for another device.
class DeviceButton extends StatelessWidget {
  const DeviceButton({super.key, this.glass = false});
  final bool glass;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, tv, cast]),
        builder: (context, _) {
          if (app.offline) return const SizedBox();
          final z = activeTarget;
          return RoundButton(z == 'tv' ? 'tv' : 'cast', 'Abspielen auf', on: z != 'phone', glass: glass, onTap: () => showDeviceSheet(context));
        },
      );
}

Future<void> showDeviceSheet(BuildContext context) => showSheet(context, 'Abspielen auf', (c) => DeviceList(onPick: (z) {
      Navigator.of(c).pop();
      switchDevice(z);
    }));

/// Device list, the same in the sheet and in the player. AirPlay opens the picker of iOS.
class DeviceList extends StatefulWidget {
  const DeviceList({super.key, required this.onPick});
  final ValueChanged<String> onPick;
  @override
  State<DeviceList> createState() => _DeviceListState();
}

class _DeviceListState extends State<DeviceList> {
  @override
  void initState() {
    super.initState();
    cast.finder.start();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([tv, cast, cast.finder, app, play]),
        builder: (context, _) {
          final z = play.chromecast?.name ?? (tv.player != null && !play.active ? 'tv' : activeTarget);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OptionBox([
              OptionRow(thisDevice, icon: 'phone', sel: z == 'phone' && !play.airplay, onTap: () => widget.onPick('phone')),
              if (tv.paired) OptionRow(tv.name, icon: 'tv', value: tv.connected ? (tv.on ? 'Jellydroid' : 'Schaltet ein') : tv.link == TvLink.searching ? 'Sucht' : 'Nur im Heimnetz', sel: z == 'tv', onTap: tv.connected ? () => widget.onPick('tv') : null),
            ]),
            if (cast.devices.isNotEmpty) OptionBox([for (final f in cast.devices) OptionRow(Cast.nameOf(f), icon: 'cast', value: 'Chromecast', sel: z == f.name, onTap: () => widget.onPick(f.name))]),
            if (isIos)
              play.airplay
                  ? OptionBox([OptionRow(play.airplayName, icon: 'airplay', value: 'AirPlay', sel: true, onTap: Native.airplay)], below: 0)
                  : RowBox([ListRow('AirPlay', icon: 'airplay', onTap: Native.airplay)], pad: EdgeInsets.zero),
            if (!tv.paired)
              Padding(padding: const EdgeInsets.only(top: 18), child: Center(child: PillButton('Fernseher verbinden', icon: 'plus', onTap: () {
                Navigator.of(context).pop();
                openTvPairing();
              }))),
          ]);
        },
      );
}

/// Sheet "Laden" with quality and size.
Future<void> showDownloadSheet(BuildContext context, Media m) {
  final f = () async {
    final x = await app.jf.playable(m);
    return (x, await downloads.info(x));
  }();
  var q = app.prefs.i('dlq');
  final revision = ValueNotifier(0);
  return showSheet(
    context, 'Laden',
    (c) => FutureBuilder(
      future: f,
      builder: (c, s) => ListenableBuilder(
        listenable: revision,
        builder: (_, _) => OptionBox([
          for (final (i, l) in Preferences.downloadQualities.indexed)
            OptionRow(l, sel: q == i, value: s.hasData ? gigabytes(Downloads.estimate(s.data!.$2, s.data!.$1.runtime, i)) : s.hasError ? null : '…', onTap: () {
              q = i;
              revision.value++;
            }),
        ], below: 0),
      ),
    ),
    footer: (c) => FutureBuilder(
      future: f,
      builder: (c, s) => PillButton(
        s.hasError ? App.errorText(s.error!) : s.hasData && s.data!.$1.isEpisode ? '${s.data!.$1.label} laden' : m.isSeries ? 'Folge laden' : 'Film laden',
        icon: 'install', primary: true, wide: true,
        onTap: !s.hasData ? null : () async {
          Navigator.of(c).pop();
          Notice.show(app.prefs.b('dlw') && !app.wifi ? 'Lädt, sobald WLAN da ist' : 'Wird geladen');
          try {
            await downloads.add(s.data!.$1, q);
          } catch (e) {
            Notice.show(App.errorText(e));
          }
        },
      ),
    ),
  );
}

String seasonName(int n) => n == 0 ? 'Extras' : 'Staffel $n';

/// Seasons in order, extras at the end.
List<int> seasonsOf(List<Media> l) => l.map((e) => e.season ?? 0).toSet().toList()..sort((a, b) => (a == 0 ? 999 : a) - (b == 0 ? 999 : b));

/// The next three episodes from [from], without extras, downloaded and watched ones.
List<Media> nextEpisodes(List<Media> l, Media? from, bool Function(Media) downloaded) {
  final i = from == null ? -1 : l.indexWhere((e) => e.id == from.id);
  return l.skip(i < 0 ? 0 : i).where((e) => (e.season ?? 0) > 0 && !downloaded(e) && (!e.played || e.id == from?.id)).take(3).toList();
}

/// Sheet "Laden" of a series: whole series, next three episodes or an own selection across all seasons.
Future<void> showSeriesDownloadSheet(BuildContext context, Media series, List<Media> known, Media? nextEpisode) async {
  const title = 'Laden';
  final revision = ValueNotifier(0), header = ValueNotifier(const SheetHeader(title)), sel = <String>{};
  var episodes = known, sources = <String, Source>{};
  var mode = 1, picking = false, q = app.prefs.i('dlq');
  String? error;
  int? season = nextEpisode?.season;
  var open = true;

  bool added(Media e) => downloads.of(e.id) != null;
  List<Media> wholeSeries() => episodes.where((e) => (e.season ?? 0) > 0 && !added(e)).toList();
  List<Media> nextThree() => nextEpisodes(episodes, nextEpisode, added);
  List<Media> chosen() => episodes.where((e) => sel.contains(e.id) && !added(e)).toList();
  List<Media> selection() => picking || mode == 2 ? chosen() : mode == 0 ? wholeSeries() : nextThree();
  String countText(int n) => n == 1 ? '1 Folge' : '$n Folgen';
  int bytes(List<Media> l, int q) => l.fold(0, (s, e) => s + (sources[e.id] == null ? 0 : Downloads.estimate(sources[e.id]!, e.runtime, q)));
  String sizeText(List<Media> l, int q) => sources.isEmpty ? (error == null ? '…' : '') : gigabytes(bytes(l, q));
  List<Media> inSeason() => episodes.where((e) => (e.season ?? 0) == season).toList();

  late final VoidCallback redraw;
  void showPicker(bool on) {
    picking = on;
    if (!on) mode = sel.isNotEmpty ? 2 : mode == 2 ? 1 : mode;
    redraw();
  }

  redraw = () {
    if (!open) return;
    final seasons = seasonsOf(episodes);
    if (!seasons.contains(season)) season = seasons.firstOrNull;
    header.value = !picking
        ? const SheetHeader(title)
        : SheetHeader('Folgen auswählen', jumpKey: season, onBack: () => showPicker(false), pinned: (_) => Chips(
              [for (final n in seasons) [seasonName(n), if (chosen().where((e) => (e.season ?? 0) == n).length case final k when k > 0) '$k'].join(' · ')],
              seasons.indexOf(season ?? 0), (i) {
                season = seasons[i];
                redraw();
              }, pad: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            ));
    revision.value++;
  };

  Future<void> load() async {
    try {
      if (episodes.isEmpty) episodes = await app.jf.episodes(series.id);
      nextEpisode ??= episodes.where((e) => (e.season ?? 0) > 0 && !e.played).firstOrNull;
      season ??= nextEpisode?.season;
      if (nextThree().isEmpty && mode == 1) mode = 0;
      redraw();
      sources = await app.jf.sources(series.id);
    } catch (e) {
      error = App.errorText(e);
    }
    redraw();
  }

  Widget picker(BuildContext c) {
    final l = inSeason(), selectable = l.where((e) => !added(e)).toList(), allSelected = selectable.isNotEmpty && selectable.every((e) => sel.contains(e.id));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Pressable(
        scale: .985, selected: allSelected,
        onTap: selectable.isEmpty ? null : () {
          for (final e in selectable) {
            allSelected ? sel.remove(e.id) : sel.add(e.id);
          }
          redraw();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(children: [Expanded(child: Text('Ganze Staffel', style: txt(16, line: 21, color: Palette.of(c).a(selectable.isEmpty ? .45 : 1)))), CheckMark(allSelected || selectable.isEmpty)]),
        ),
      ),
      for (final (i, e) in l.indexed)
        Opacity(
          key: ValueKey(e.id), opacity: added(e) ? .45 : 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: ImageRow(
              image: e.image, fallback: series.image, title: '${e.episode ?? i + 1}. ${e.name}', checked: added(e) ? null : sel.contains(e.id),
              sub: added(e) ? (downloads.has(e.id) ? 'Geladen' : 'Wird geladen') : [if (e.runtime.inMinutes > 0) '${e.runtime.inMinutes} Min', if (sources[e.id] != null) sizeText([e], q), if (e.played) 'Gesehen'].join(' · '),
              onTap: added(e) ? null : () {
                sel.contains(e.id) ? sel.remove(e.id) : sel.add(e.id);
                redraw();
              },
            ),
          ),
        ),
    ]);
  }

  load();
  await showSheet(
    context, title, header: header,
    (c) => ListenableBuilder(
      listenable: revision,
      builder: (c, _) {
        if (episodes.isEmpty) return error == null ? const Padding(padding: EdgeInsets.all(30), child: Center(child: Spinner())) : Text(error!, textAlign: TextAlign.center, style: txt(15, line: 20, color: Palette.of(c).dim));
        if (picking) return picker(c);
        final all = wholeSeries(), n3 = nextThree(), l = selection();
        void choose(int i) {
          mode = i;
          redraw();
        }

        return Column(children: [
          OptionBox([
            OptionRow('Ganze Serie', sel: mode == 0, value: all.isEmpty ? 'Geladen' : countText(all.length), onTap: all.isEmpty ? null : () => choose(0)),
            OptionRow(n3.length == 1 ? 'Nächste Folge' : 'Nächste ${n3.isEmpty ? 3 : n3.length} Folgen', sel: mode == 1, value: n3.isEmpty ? null : n3.length == 1 ? n3.first.label : 'ab ${n3.first.label}', onTap: n3.isEmpty ? null : () => choose(1)),
            OptionRow('Folgen auswählen', sel: mode == 2, value: sel.isEmpty ? null : '${chosen().length} gewählt', more: true, onTap: () => showPicker(true)),
          ]),
          OptionBox([
            for (final (i, t) in Preferences.downloadQualities.indexed)
              OptionRow(t, sel: q == i, value: sizeText(l, i), onTap: () {
                q = i;
                redraw();
              }),
          ], below: 0),
        ]);
      },
    ),
    footer: (c) => ListenableBuilder(
      listenable: revision,
      builder: (c, _) {
        final l = selection();
        return PillButton(
          l.isEmpty ? (picking ? 'Folgen auswählen' : 'Laden') : ['${countText(l.length)} laden', if (picking && sources.isNotEmpty) sizeText(l, q)].join(' · '),
          icon: 'install', primary: true, wide: true,
          onTap: l.isEmpty ? null : () {
            if (!downloads.fits(bytes(l, q))) return Notice.show('Zu wenig Speicher auf dem Gerät');
            Navigator.of(c).pop();
            Notice.show(app.prefs.b('dlw') && !app.wifi ? 'Lädt, sobald WLAN da ist' : l.length == 1 ? '1 Folge wird geladen' : '${l.length} Folgen werden geladen');
            downloads.addAll(l, q, sources);
          },
        );
      },
    ),
  );
  open = false;
}

/// Sheet for requests: seasons for series, quality for films.
Future<void> showRequestSheet(BuildContext context, Media m, {VoidCallback? onDone}) async {
  if (!app.seerr.loggedIn) return Notice.show('Seerr ist nicht verbunden');
  final f = m.seasons.isEmpty && m.type == 'Series' ? app.seerr.detail(m) : Future.value(m);
  final sel = <int>{};
  var uhd = 0, first = true;
  final revision = ValueNotifier(0), sending = ValueNotifier(false);
  await showSheet(
    context, m.name,
    (c) => FutureBuilder(
      future: f,
      builder: (c, s) {
        if (m.type != 'Series') {
          return ListenableBuilder(listenable: revision, builder: (_, _) => RowBox([Dropdown('Qualität', const ['1080p', '4K'], uhd, (i) {
            uhd = i;
            revision.value++;
          })], pad: EdgeInsets.zero));
        }
        if (s.hasError) return Text(App.errorText(s.error!), textAlign: TextAlign.center, style: txt(15, line: 20, color: Palette.of(c).dim));
        if (!s.hasData) return const Padding(padding: EdgeInsets.all(30), child: Center(child: Spinner()));
        final st = s.data!.seasons;
        if (first) {
          first = false;
          final selectable = st.where((x) => x.status <= 1).firstOrNull;
          if (selectable != null) sel.add(selectable.number);
          WidgetsBinding.instance.addPostFrameCallback((_) => revision.value++);
        }
        return ListenableBuilder(
          listenable: revision,
          builder: (_, _) => OptionBox([
            for (final x in st)
              OptionRow('Staffel ${x.number}', value: x.status >= 5 ? 'Vorhanden' : x.status == 4 ? 'Teilweise' : x.status >= 2 ? 'Angefragt' : '${x.episodes} Folgen', sel: sel.contains(x.number), onTap: x.status > 1 ? null : () {
                sel.contains(x.number) ? sel.remove(x.number) : sel.add(x.number);
                revision.value++;
              }),
          ], below: 0),
        );
      },
    ),
    footer: (c) => ListenableBuilder(
      listenable: Listenable.merge([revision, sending]),
      builder: (_, _) => PillButton(
        m.type != 'Series' ? 'Anfragen' : sel.isEmpty ? 'Staffel wählen' : sel.length == 1 ? '1 Staffel anfragen' : '${sel.length} Staffeln anfragen', icon: 'plus', primary: true, wide: true, busy: sending.value,
        onTap: m.type == 'Series' && sel.isEmpty ? null : () async {
          sending.value = true;
          try {
            await app.seerr.request(m, seasons: m.type == 'Series' ? (sel.toList()..sort()) : null, uhd: uhd == 1);
            m.seerr = m.seerr == 4 ? 4 : 2;
            m.requestStatus = 1;
            app.changed();
            app.loadRequests();
            onDone?.call();
            if (c.mounted) Navigator.of(c).pop();
            Notice.show('„${m.name}“ angefragt');
          } catch (e) {
            sending.value = false;
            Notice.show(App.errorText(e));
          }
        },
      ),
    ),
  );
}
