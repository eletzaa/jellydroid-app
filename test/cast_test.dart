import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/core/cast.dart';
import 'package:jellydroid/core/discovery.dart';

/// Plays a Chromecast: the same frames and answers as Google's default receiver, with a certificate of its own.
class FakeReceiver {
  late SecureServerSocket server;
  Socket? s;
  final log = <Map<String, dynamic>>[];
  bool started = false, failing = false;
  String playerState = 'IDLE';
  num time = 0;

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
          _reply(f, jsonDecode(f.payload));
        }
      }, onError: (_) {});
    });
    return server.port;
  }

  void send(String ns, String from, Map m) {
    final b = CastFrame(from, 'sender-0', ns, jsonEncode(m)).encode();
    // In two parts, as it happens on a network.
    s!.add(b.sublist(0, 7));
    s!.add(b.sublist(7));
  }

  void mediaStatus([int req = 0, String? reason]) => send('urn:x-cast:com.google.cast.media', 'web-1', {
        'type': 'MEDIA_STATUS', 'requestId': req,
        'status': [
          {'mediaSessionId': 7, 'playerState': playerState, 'currentTime': time, 'media': {'duration': 600}, 'idleReason': ?reason},
        ],
      });

  void _reply(CastFrame f, Map<String, dynamic> m) {
    log.add({...m, 'to': f.dest});
    final req = m['requestId'] as int? ?? 0;
    switch (m['type']) {
      case 'LAUNCH' || 'GET_STATUS' || 'STOP' || 'SET_VOLUME':
        final before = started;
        if (m['type'] == 'LAUNCH') started = true;
        if (m['type'] == 'STOP') started = false;
        send('urn:x-cast:com.google.cast.receiver', 'receiver-0', {
          'type': 'RECEIVER_STATUS', 'requestId': req,
          'status': {
            'volume': {'level': .4, 'muted': false},
            if (started && before)
              'applications': [{'appId': 'CC1AD845', 'sessionId': 'session', 'transportId': 'web-1', 'namespaces': [{'name': 'urn:x-cast:com.google.cast.media'}]}],
          },
        });
      case 'LOAD':
        if (failing) return send('urn:x-cast:com.google.cast.media', 'web-1', {'type': 'LOAD_FAILED', 'requestId': req});
        playerState = 'PLAYING';
        time = m['currentTime'];
        mediaStatus(req);
      case 'PAUSE':
        playerState = 'PAUSED';
        mediaStatus(req);
      case 'PLAY':
        playerState = 'PLAYING';
        mediaStatus(req);
      case 'SEEK':
        time = m['currentTime'];
        mediaStatus(req);
    }
  }

  Map<String, dynamic> last(String type) => log.lastWhere((m) => m['type'] == type);
}

void main() {
  test('Chromecast: start, control, stop', () async {
    final d = await Directory.systemTemp.createTemp('cast'), e = FakeReceiver(), c = Cast();
    final deviceName = Found('Wohnzimmer', '127.0.0.1', await e.start(d), const {});
    final ends = <bool>[];
    c.onEnd = ends.add;

    await c.load(deviceName, url: 'http://192.0.2.1/x.m3u8', title: 'Nordlicht', line: 'S1 · F3', start: const Duration(seconds: 90), subtitle: 'http://192.0.2.1/x.vtt');
    expect((c.playing, c.duration), (true, const Duration(minutes: 10)));
    expect(c.position.inSeconds, inInclusiveRange(90, 91));
    final l = e.last('LOAD');
    expect([l['to'], l['currentTime'], l['media']['contentId'], l['activeTrackIds']], ['web-1', 90, 'http://192.0.2.1/x.m3u8', [1]]);
    expect(e.log.where((m) => m['type'] == 'CONNECT').map((m) => m['to']), ['receiver-0', 'web-1']);

    await c.toggle();
    expect(c.playing, false);
    await c.seek(const Duration(minutes: 5));
    expect(c.position, const Duration(minutes: 5));
    await c.toggle();
    expect(c.playing, true);
    await c.setVolume(.7);
    expect(e.last('SET_VOLUME')['volume']['level'], .7);

    e.send('urn:x-cast:com.google.cast.tp.heartbeat', 'receiver-0', {'type': 'PING'});
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(e.log.last['type'], 'PONG');

    e.playerState = 'IDLE';
    e.mediaStatus(0, 'FINISHED');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(ends, [true]);

    await c.stop();
    expect(e.last('STOP')['sessionId'], 'session');
    expect(c.device, isNull);

    e
      ..failing = true
      ..started = false;
    await expectLater(c.load(deviceName, url: 'http://192.0.2.1/y.m3u8', title: 'Y'), throwsA(anything));
    expect((c.device, c.loading), (null, false));
    await e.server.close();
    await d.delete(recursive: true);
  });
}
