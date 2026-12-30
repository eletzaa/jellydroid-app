import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Einstellungen in den Preferences, Anmeldungen und Schlüssel im Schlüsselbund.
class Store {
  static late SharedPreferences prefs;
  static final Map<String, String> _secret = {};
  static const _vault = FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );
  static bool get _mobile => Platform.isIOS || Platform.isAndroid;

  static Future<void> init() async {
    prefs = await SharedPreferences.getInstance();
    if (_mobile) {
      // Der Schlüsselbund des iPhones überlebt das Löschen der App, die Preferences nicht.
      if (!prefs.containsKey('device_id')) await _vault.deleteAll();
      try {
        _secret.addAll(await _vault.readAll());
      } catch (_) {
        // Android: Schlüssel nach einer Wiederherstellung nicht mehr lesbar, dann neu anmelden.
        await _vault.deleteAll();
      }
    } else {
      for (final k in prefs.getKeys().where((k) => k.startsWith('geheim.'))) {
        _secret[k.substring(7)] = prefs.getString(k)!;
      }
    }
    if (!prefs.containsKey('device_id')) await prefs.setString('device_id', 'jellydroid-handy-${randomId(12)}');
  }

  static String get deviceId => prefs.getString('device_id')!;

  static String? secret(String k) => _secret[k];

  static Future<void> setSecret(String k, String? v) async {
    if (v == null) {
      _secret.remove(k);
      _mobile ? await _vault.delete(key: k) : await prefs.remove('geheim.$k');
    } else {
      _secret[k] = v;
      _mobile ? await _vault.write(key: k, value: v) : await prefs.setString('geheim.$k', v);
    }
  }

  static dynamic json(String k) {
    final s = prefs.getString(k);
    if (s == null) return null;
    try {
      return jsonDecode(s);
    } catch (_) {
      return null;
    }
  }

  static Future<void> setJson(String k, Object? v) => v == null ? prefs.remove(k) : prefs.setString(k, jsonEncode(v));

  static final _rnd = Random.secure();
  static List<int> randomBytes(int n) => List.generate(n, (_) => _rnd.nextInt(256));
  static String randomId(int n) => randomBytes(n).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}
