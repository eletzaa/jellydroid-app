import 'dart:async';

import 'package:bonsoir/bonsoir.dart';
import 'package:flutter/foundation.dart';

class Found {
  Found(this.name, this.host, this.port, this.attrs);
  final String name, host;
  final int port;
  final Map<String, String> attrs;
}

/// Looks for a service on the home network (Bonjour) as long as [start] runs.
class Finder extends ChangeNotifier {
  Finder(this.type);
  final String type;
  final Map<String, Found> _all = {};
  BonsoirDiscovery? _d;
  StreamSubscription? _sub;

  List<Found> get found => _all.values.toList()..sort((a, b) => a.name.compareTo(b.name));

  Future<void> start() async {
    if (_d != null) return;
    final d = _d = BonsoirDiscovery(type: type);
    try {
      await d.initialize();
      _sub = d.eventStream!.listen((e) {
        final s = e.service;
        if (s == null) return;
        if (e is BonsoirDiscoveryServiceFoundEvent) {
          s.resolve(d.serviceResolver);
        } else if (e is BonsoirDiscoveryServiceLostEvent) {
          if (_all.remove(s.name) != null) notifyListeners();
        } else if (e is BonsoirDiscoveryServiceResolvedEvent || e is BonsoirDiscoveryServiceUpdatedEvent) {
          final v4 = s.hostAddresses.where((a) => a.contains('.') && !a.contains(':')).firstOrNull;
          final host = v4 ?? s.hostAddresses.firstOrNull ?? s.hostname;
          if (host == null) return;
          _all[s.name] = Found(s.name, host, s.port, s.attributes);
          notifyListeners();
        }
      });
      await d.start();
    } catch (e) {
      debugPrint('Search $type: $e');
      _d = null;
    }
  }

  Future<void> stop() async {
    final d = _d;
    _d = null;
    await _sub?.cancel();
    try {
      await d?.stop();
    } catch (_) {}
  }

  /// Search again, e.g. after a network change.
  Future<void> restart() async {
    await stop();
    _all.clear();
    notifyListeners();
    await start();
  }
}
