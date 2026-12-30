import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/core/cast.dart';
import 'package:jellydroid/core/discovery.dart';

/// Spielt einen Chromecast: gleiche Rahmen und Antworten wie Googles Standard-Empfänger, mit eigenem Zertifikat.
class Empfaenger {
  late SecureServerSocket server;
  Socket? s;
  final log = <Map<String, dynamic>>[];
  bool gestartet = false, schlecht = false;
  String zustand = 'IDLE';
  num zeit = 0;

  Future<int> start(Directory d) async {
    final r = await Process.run('openssl', ['req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-keyout', '${d.path}/k.pem', '-out', '${d.path}/c.pem', '-days', '2', '-subj', '/CN=test']);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    server = await SecureServerSocket.bind('127.0.0.1', 0, SecurityContext()..useCertificateChain('${d.path}/c.pem')..usePrivateKey('${d.path}/k.pem'));
    server.listen((c) {
      s = c;
      final buf = <int>[];
      c.listen((b) {
        buf.addAll(b);
        while (buf.length >= 4) {
          final n = ByteData.sublistView(Uint8List.fromList(buf.sublist(0, 4))).getUint32(0);
          if (buf.length < 4 + n) break;
          final f = CastFrame.decode(Uint8List.fromList(buf.sublist(4, 4 + n)));
          buf.removeRange(0, 4 + n);
          _antwort(f, jsonDecode(f.payload));
        }
      }, onError: (_) {});
    });
    return server.port;
  }

  void sende(String ns, String von, Map m) {
    final b = CastFrame(von, 'sender-0', ns, jsonEncode(m)).encode();
    // In zwei Teilen, wie es im Netz vorkommt.
    s!.add(b.sublist(0, 7));
    s!.add(b.sublist(7));
  }

  void medien([int req = 0, String? grund]) => sende('urn:x-cast:com.google.cast.media', 'web-1', {
        'type': 'MEDIA_STATUS', 'requestId': req,
        'status': [
          {'mediaSessionId': 7, 'playerState': zustand, 'currentTime': zeit, 'media': {'duration': 600}, 'idleReason': ?grund},
        ],
      });

  void _antwort(CastFrame f, Map<String, dynamic> m) {
    log.add({...m, 'an': f.dest});
    final req = m['requestId'] as int? ?? 0;
    switch (m['type']) {
      case 'LAUNCH' || 'GET_STATUS' || 'STOP' || 'SET_VOLUME':
        final vorher = gestartet;
        if (m['type'] == 'LAUNCH') gestartet = true;
        if (m['type'] == 'STOP') gestartet = false;
        sende('urn:x-cast:com.google.cast.receiver', 'receiver-0', {
          'type': 'RECEIVER_STATUS', 'requestId': req,
          'status': {
            'volume': {'level': .4, 'muted': false},
            if (gestartet && vorher)
              'applications': [{'appId': 'CC1AD845', 'sessionId': 'sitzung', 'transportId': 'web-1', 'namespaces': [{'name': 'urn:x-cast:com.google.cast.media'}]}],
          },
        });
      case 'LOAD':
        if (schlecht) return sende('urn:x-cast:com.google.cast.media', 'web-1', {'type': 'LOAD_FAILED', 'requestId': req});
        zustand = 'PLAYING';
        zeit = m['currentTime'];
        medien(req);
      case 'PAUSE':
        zustand = 'PAUSED';
        medien(req);
      case 'PLAY':
        zustand = 'PLAYING';
        medien(req);
      case 'SEEK':
        zeit = m['currentTime'];
        medien(req);
    }
  }

  Map<String, dynamic> letzte(String typ) => log.lastWhere((m) => m['type'] == typ);
}

void main() {
  test('Chromecast: starten, steuern, beenden', () async {
    final d = await Directory.systemTemp.createTemp('cast'), e = Empfaenger(), c = Cast();
    final geraet = Found('Wohnzimmer', '127.0.0.1', await e.start(d), const {});
    final enden = <bool>[];
    c.onEnd = enden.add;

    await c.load(geraet, url: 'http://192.0.2.1/x.m3u8', title: 'Nordlicht', line: 'S1 · F3', start: const Duration(seconds: 90), subtitle: 'http://192.0.2.1/x.vtt');
    expect((c.playing, c.duration), (true, const Duration(minutes: 10)));
    expect(c.position.inSeconds, inInclusiveRange(90, 91));
    final l = e.letzte('LOAD');
    expect([l['an'], l['currentTime'], l['media']['contentId'], l['activeTrackIds']], ['web-1', 90, 'http://192.0.2.1/x.m3u8', [1]]);
    expect(e.log.where((m) => m['type'] == 'CONNECT').map((m) => m['an']), ['receiver-0', 'web-1']);

    await c.toggle();
    expect(c.playing, false);
    await c.seek(const Duration(minutes: 5));
    expect(c.position, const Duration(minutes: 5));
    await c.toggle();
    expect(c.playing, true);
    await c.setVolume(.7);
    expect(e.letzte('SET_VOLUME')['volume']['level'], .7);

    e.sende('urn:x-cast:com.google.cast.tp.heartbeat', 'receiver-0', {'type': 'PING'});
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(e.log.last['type'], 'PONG');

    e.zustand = 'IDLE';
    e.medien(0, 'FINISHED');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(enden, [true]);

    await c.stop();
    expect(e.letzte('STOP')['sessionId'], 'sitzung');
    expect(c.device, isNull);

    e
      ..schlecht = true
      ..gestartet = false;
    await expectLater(c.load(geraet, url: 'http://192.0.2.1/y.m3u8', title: 'Y'), throwsA(anything));
    expect((c.device, c.loading), (null, false));
    await e.server.close();
    await d.delete(recursive: true);
  });
}
