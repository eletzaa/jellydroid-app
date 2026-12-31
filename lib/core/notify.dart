import 'dart:io';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';

import 'app.dart';
import 'downloads.dart';
import 'models.dart';
import 'store.dart';

// Both ids are registered on phones, renaming them would leave the old task running and reset the user's channel settings
const _taskName = 'de.jellydroid.app.neues', _channelId = 'neues';

/// Runs in the background, without an interface.
@pragma('vm:entry-point')
void backgroundMain() {
  Workmanager().executeTask((_, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    try {
      await Store.init();
      await Notify.setup();
      await Notify.check();
    } catch (e) {
      debugPrint('Background: $e');
    }
    return true;
  });
}

/// Notifications without a server of our own: the app checks in the background what is new.
/// The operating system decides how often that happens.
class Notify {
  static final _p = FlutterLocalNotificationsPlugin();
  static bool get _supported => Platform.isAndroid || Platform.isIOS;

  /// Open the title of a tapped notification.
  static void Function(String payload)? onOpen;

  static Future<void> setup() async {
    if (!_supported) return;
    await _p.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.payload != null) onOpen?.call(r.payload!);
      },
    );
  }

  static Future<void> init() async {
    if (!_supported) return;
    await setup();
    await Workmanager().initialize(backgroundMain);
    downloads.onDone = (d) => show(d.id.hashCode, 'Download fertig', [d.media.title, d.media.label].whereType<String>().join(' · '), 'jf:${d.media.seriesId ?? d.id}');
    final l = await _p.getNotificationAppLaunchDetails(), pay = l?.notificationResponse?.payload;
    if (l?.didNotificationLaunchApp == true && pay != null) WidgetsBinding.instance.addPostFrameCallback((_) => onOpen?.call(pay));
    await plan();
  }

  static Future<bool> ask() async {
    if (Platform.isIOS) return await _p.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, sound: true, badge: false) ?? false;
    if (Platform.isAndroid) return await _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission() ?? false;
    return true;
  }

  static Future<void> plan() async {
    if (!_supported) return;
    if (app.prefs.b('pReq') || app.prefs.b('pEp')) {
      await Workmanager().registerPeriodicTask(_taskName, _taskName, frequency: const Duration(hours: 1), initialDelay: const Duration(minutes: 15), constraints: Constraints(networkType: NetworkType.connected), existingWorkPolicy: ExistingPeriodicWorkPolicy.keep);
    } else {
      await Workmanager().cancelByUniqueName(_taskName);
    }
  }

  static Future<void> show(int id, String title, String body, String payload) async {
    if (!_supported) return;
    await _p.show(
      id: id & 0x7FFFFFFF, title: title, body: body, payload: payload,
      notificationDetails: const NotificationDetails(android: AndroidNotificationDetails(_channelId, 'Neues', importance: Importance.defaultImportance), iOS: DarwinNotificationDetails()),
    );
  }

  /// Compares with the last state. The first time it only remembers and does not notify.
  static Future<void> check() async {
    if (app.prefs.b('pReq') && app.seerr.loggedIn) {
      try {
        final now = {for (final m in await app.seerr.myRequests(limit: 40)) m.id: m};
        final old = Store.json('seen.requests') as Map?;
        if (old != null) {
          for (final m in now.values.where((m) => m.seerr! >= 4 && old[m.id] != null && old[m.id] < m.seerr)) {
            await show(m.id.hashCode, '„${m.name}“ ist verfügbar', 'Deine Anfrage', m.jellyfinId == null ? m.id : 'jf:${m.jellyfinId}');
          }
        }
        await Store.setJson('seen.requests', {for (final m in now.values) m.id: m.seerr});
      } catch (e) {
        debugPrint('Requests: $e');
      }
    }
    if (app.prefs.b('pEp') && app.jf.loggedIn) {
      try {
        // Only series that are being watched
        final mine = {for (final m in [...await app.jf.continueWatching(), ...await app.jf.nextUp()]) ?m.seriesId};
        final eps = await app.jf.latestEpisodes(), old = (Store.json('seen.episodes') as List?)?.toSet();
        if (old != null) {
          final revision = <String, Media>{for (final e in eps.where((e) => !old.contains(e.id) && mine.contains(e.seriesId) && !e.played)) e.seriesId!: e};
          for (final e in revision.values.take(4)) {
            await show(e.id.hashCode, 'Neue Folge von „${e.title}“', e.subtitle, 'jf:${e.seriesId}');
          }
        }
        await Store.setJson('seen.episodes', [for (final e in eps) e.id]);
      } catch (e) {
        debugPrint('Episodes: $e');
      }
    }
  }
}
