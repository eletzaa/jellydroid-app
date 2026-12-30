import 'dart:io';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';

import 'app.dart';
import 'downloads.dart';
import 'models.dart';
import 'store.dart';

const _aufgabe = 'de.jellydroid.app.neues';

/// Läuft im Hintergrund, ohne Oberfläche.
@pragma('vm:entry-point')
void hintergrund() {
  Workmanager().executeTask((_, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    try {
      await Store.init();
      await Notify.setup();
      await Notify.check();
    } catch (e) {
      debugPrint('Hintergrund: $e');
    }
    return true;
  });
}

/// Mitteilungen ohne eigenen Server: Die App schaut im Hintergrund nach, was es Neues gibt.
/// Wie oft das passiert, bestimmt das Betriebssystem.
class Notify {
  static final _p = FlutterLocalNotificationsPlugin();
  static bool get _da => Platform.isAndroid || Platform.isIOS;

  /// Titel aus einer angetippten Mitteilung öffnen.
  static void Function(String payload)? onOpen;

  static Future<void> setup() async {
    if (!_da) return;
    await _p.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_mitteilung'),
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.payload != null) onOpen?.call(r.payload!);
      },
    );
  }

  static Future<void> init() async {
    if (!_da) return;
    await setup();
    await Workmanager().initialize(hintergrund);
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
    if (!_da) return;
    if (app.wahl.b('pReq') || app.wahl.b('pEp')) {
      await Workmanager().registerPeriodicTask(_aufgabe, _aufgabe, frequency: const Duration(hours: 1), initialDelay: const Duration(minutes: 15), constraints: Constraints(networkType: NetworkType.connected), existingWorkPolicy: ExistingPeriodicWorkPolicy.keep);
    } else {
      await Workmanager().cancelByUniqueName(_aufgabe);
    }
  }

  static Future<void> show(int id, String title, String body, String payload) async {
    if (!_da) return;
    await _p.show(
      id: id & 0x7FFFFFFF, title: title, body: body, payload: payload,
      notificationDetails: const NotificationDetails(android: AndroidNotificationDetails('neues', 'Neues', importance: Importance.defaultImportance), iOS: DarwinNotificationDetails()),
    );
  }

  /// Vergleicht mit dem letzten Stand. Beim ersten Mal wird nur gemerkt, nicht gemeldet.
  static Future<void> check() async {
    if (app.wahl.b('pReq') && app.seerr.loggedIn) {
      try {
        final now = {for (final m in await app.seerr.myRequests(limit: 40)) m.id: m};
        final old = Store.json('stand.anfragen') as Map?;
        if (old != null) {
          for (final m in now.values.where((m) => m.seerr! >= 4 && old[m.id] != null && old[m.id] < m.seerr)) {
            await show(m.id.hashCode, '„${m.name}“ ist verfügbar', 'Deine Anfrage', m.jellyfinId == null ? m.id : 'jf:${m.jellyfinId}');
          }
        }
        await Store.setJson('stand.anfragen', {for (final m in now.values) m.id: m.seerr});
      } catch (e) {
        debugPrint('Anfragen: $e');
      }
    }
    if (app.wahl.b('pEp') && app.jf.loggedIn) {
      try {
        // Nur Serien, die gerade geschaut werden
        final mine = {for (final m in [...await app.jf.continueWatching(), ...await app.jf.nextUp()]) ?m.seriesId};
        final eps = await app.jf.latestEpisodes(), old = (Store.json('stand.folgen') as List?)?.toSet();
        if (old != null) {
          final neu = <String, Media>{for (final e in eps.where((e) => !old.contains(e.id) && mine.contains(e.seriesId) && !e.played)) e.seriesId!: e};
          for (final e in neu.values.take(4)) {
            await show(e.id.hashCode, 'Neue Folge von „${e.title}“', e.subtitle, 'jf:${e.seriesId}');
          }
        }
        await Store.setJson('stand.folgen', [for (final e in eps) e.id]);
      } catch (e) {
        debugPrint('Folgen: $e');
      }
    }
  }
}
