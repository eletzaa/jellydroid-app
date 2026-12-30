import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

/// Kanal zum Player des Systems: AVPlayer auf dem iPhone, ExoPlayer auf Android.
class Native {
  static const _m = MethodChannel('jellydroid/player'), _e = EventChannel('jellydroid/player/events');
  static bool get da => Platform.isIOS || Platform.isAndroid;

  static final Stream<Map> events = da ? _e.receiveBroadcastStream().map((e) => e as Map).asBroadcastStream() : const Stream.empty();

  static Future<T?> _call<T>(String m, [Map<String, Object?>? a]) async {
    if (!da) return null;
    return _m.invokeMethod<T>(m, a);
  }

  static Map? _caps;
  static Future<Map> caps() async => _caps ??= await _call<Map>('caps') ?? {};

  /// Liquid Glass des Systems, ab iOS 26. Wird vor dem ersten Bild geladen.
  static bool glas = false;
  static Future<void> ladeGlas() async => glas = Platform.isIOS && (await _call<bool>('glas') ?? false);

  static Future<void> open({required String url, required Duration start, required bool playing, String title = '', String line = '', String? image, bool hls = false, int audio = -1, bool subs = false}) =>
      _call('open', {'url': url, 'start': start.inMilliseconds, 'playing': playing, 'title': title, 'line': line, 'image': image, 'hls': hls, 'audio': audio, 'subs': subs});
  static Future<void> play() => _call('play');
  static Future<void> pause() => _call('pause');
  static Future<void> seek(Duration p) => _call('seek', {'ms': p.inMilliseconds});
  static Future<void> speed(double v) => _call('speed', {'v': v});
  static Future<void> delay(int ms) => _call('delay', {'ms': ms});
  static Future<void> audio(int n) => _call('audio', {'n': n});
  static Future<double> volume() async => await _call<double>('volume') ?? .5;
  static Future<double> brightness() async => await _call<double>('brightness') ?? .5;
  static Future<void> setVolume(double v) => _call('setVolume', {'v': v});
  static Future<void> setBrightness(double v) => _call('setBrightness', {'v': v});
  static Future<void> autoPip(bool on) => _call('autoPip', {'on': on});
  static Future<bool> pip() async => await _call<bool>('pip') ?? false;
  static Future<void> endPip() async => Platform.isIOS ? _call('endPip') : null;
  static Future<void> close() => _call('close');

  /// Öffnet die AirPlay-Auswahl von iOS.
  static Future<void> airplay() async => Platform.isIOS ? _call('airplay') : null;

  /// Speicher des Geräts: gesamt und frei in Byte.
  static Future<(int, int)> space() async {
    final m = await _call<Map>('space');
    return m == null ? (64000000000, 30700000000) : ((m['total'] as num).toInt(), (m['free'] as num).toInt());
  }

  static Future<void> noBackup(String path) async => Platform.isIOS ? _call('noBackup', {'path': path}) : null;
  static Future<bool> remux(String from, String to) async => Platform.isIOS ? await _call<bool>('remux', {'from': from, 'to': to}) ?? false : false;
}

/// Bildfläche des Systems.
class Videobild extends StatelessWidget {
  const Videobild({super.key});

  @override
  Widget build(BuildContext context) {
    const typ = 'jellydroid/video';
    if (Platform.isIOS) return const UiKitView(viewType: typ, hitTestBehavior: PlatformViewHitTestBehavior.transparent);
    if (!Platform.isAndroid) return const ColoredBox(color: Color(0xFF05070C));
    return PlatformViewLink(
      viewType: typ,
      surfaceFactory: (_, c) => AndroidViewSurface(controller: c as AndroidViewController, gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{}, hitTestBehavior: PlatformViewHitTestBehavior.transparent),
      onCreatePlatformView: (p) => PlatformViewsService.initExpensiveAndroidView(id: p.id, viewType: typ, layoutDirection: TextDirection.ltr)
        ..addOnPlatformViewCreatedListener(p.onPlatformViewCreated)
        ..create(),
    );
  }
}

/// Liquid Glass als Fläche. Berührungen gehen an Flutter.
class Glasbild extends StatelessWidget {
  const Glasbild({super.key, required this.r, required this.dunkel});
  final double r;
  final bool dunkel;

  @override
  Widget build(BuildContext context) => UiKitView(
        key: ValueKey(dunkel), viewType: 'jellydroid/glas', hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        creationParams: {'r': r, 'dunkel': dunkel}, creationParamsCodec: const StandardMessageCodec(),
      );
}
