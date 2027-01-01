import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

/// Channel to the system's player: AVPlayer on the iPhone, ExoPlayer on Android.
class Native {
  static const _m = MethodChannel('jellydroid/player'), _e = EventChannel('jellydroid/player/events');
  static bool get available => Platform.isIOS || Platform.isAndroid;

  static final Stream<Map> events = available ? _e.receiveBroadcastStream().map((e) => e as Map).asBroadcastStream() : const Stream.empty();

  static Future<T?> _call<T>(String m, [Map<String, Object?>? a]) async {
    if (!available) return null;
    return _m.invokeMethod<T>(m, a);
  }

  static Map? _caps;
  static Future<Map> caps() async => _caps ??= await _call<Map>('caps') ?? {};

  /// Liquid Glass of the system, from iOS 26. Loaded before the first frame.
  static bool glass = false;
  static Future<void> loadGlass() async => glass = Platform.isIOS && (await _call<bool>('glass') ?? false);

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

  /// Opens the AirPlay picker of iOS.
  static Future<void> airplay() async => Platform.isIOS ? _call('airplay') : null;

  /// Keep playing here even if iOS still remembers an AirPlay device. Valid until the next choice.
  static Future<void> stayHere() async => Platform.isIOS ? _call('stayHere') : null;

  /// Storage of the device: total and free in bytes.
  static Future<(int, int)> space() async {
    final m = await _call<Map>('space');
    return m == null ? (64000000000, 30700000000) : ((m['total'] as num).toInt(), (m['free'] as num).toInt());
  }

  static Future<void> noBackup(String path) async => Platform.isIOS ? _call('noBackup', {'path': path}) : null;
  static Future<bool> remux(String from, String to) async => Platform.isIOS ? await _call<bool>('remux', {'from': from, 'to': to}) ?? false : false;
}

/// Video surface of the system.
class VideoSurface extends StatelessWidget {
  const VideoSurface({super.key});

  @override
  Widget build(BuildContext context) {
    const viewType = 'jellydroid/video';
    if (Platform.isIOS) return const UiKitView(viewType: viewType, hitTestBehavior: PlatformViewHitTestBehavior.transparent);
    if (!Platform.isAndroid) return const ColoredBox(color: Color(0xFF05070C));
    return PlatformViewLink(
      viewType: viewType,
      surfaceFactory: (_, c) => AndroidViewSurface(controller: c as AndroidViewController, gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{}, hitTestBehavior: PlatformViewHitTestBehavior.transparent),
      onCreatePlatformView: (p) => PlatformViewsService.initExpensiveAndroidView(id: p.id, viewType: viewType, layoutDirection: TextDirection.ltr)
        ..addOnPlatformViewCreatedListener(p.onPlatformViewCreated)
        ..create(),
    );
  }
}
