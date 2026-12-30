import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/core/cast.dart';
import 'package:jellydroid/core/tv.dart';
import 'package:jellydroid/core/tv_crypto.dart';

Uint8List un(String s) => Uint8List.fromList([for (var i = 0; i < s.length; i += 2) int.parse(s.substring(i, i + 2), radix: 16)]);
String hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

void main() {
  test('Prüfwerte der Schnittstelle', () {
    final p = PairKey.of(List.filled(32, 1)), t = PairKey.of(List.filled(32, 2));
    expect(hex(p.public), '046ff03b949241ce1dadd43519e6960e0a85b41a69a05c328103aa2bce1594ca163c4f753a55bf01dc53f6c0b0c7eee78b40c6ff7d25a96e2282b989cef71c144a');
    expect(hex(p.shared(t.public)), 'eb459a6b30d70eb4c0ddcd34ea96ed59e8f8d1843c22dd895ab603aa13d9a81d');
    final (mac, k) = pairKeys(p, t.public);
    expect(hex(mac), 'd62a7556b09a7538b87f1685475e0f375bc574ae4f07536b6d34c32a15bd8590');
    expect(hex(k), 'fa8660ad8637bfa834777c4011b2ccab6195ca3fbb97a86ad75ca97d03433786');
    expect(hex(hmac(mac, proofText('phone', 'A1B2C3', 'handy-0001', 'tv-0001'))), '73e01fb4990778b15254ff4f419d2d4c876375ffdb22f4fb257fcc129633974a');
    expect(hex(hmac(mac, proofText('tv', 'A1B2C3', 'handy-0001', 'tv-0001'))), '2977cd56169d2e10ce777d35c2a118bd979965f822bc67fa279059154ba5b523');
    final (up, down) = sessionKeys(k, List.filled(16, 3), List.filled(16, 4));
    expect(hex(up), '228138478980aa89dbcf9de4366768e935d523ca3ce78a215c5a0f9060c51de9');
    expect(hex(down), 'd2c46386f174047142aa41f21552ddd75711eab41301b835893425e2ed541392');
    final s = Sealer(up);
    expect(hex(s.seal('{"id":1,"m":"state"}')), 'c2a2f3cd3472fda61c18e0946ad56db5fec9d669dd616f3248f6ce448c6dbe2fa9e0899e');
    expect(hex(s.seal('{"id":1,"m":"state"}')), 'c95956ce422902ce7708d47e877680939ae34b17ea5ef396a4cd724509a728fa24186306');
    expect(Sealer(up).open(un('c2a2f3cd3472fda61c18e0946ad56db5fec9d669dd616f3248f6ce448c6dbe2fa9e0899e')), '{"id":1,"m":"state"}');
  });

  test('fremde Schlüssel werden abgelehnt', () {
    final p = PairKey.random(), bad = PairKey.random().public;
    bad[64] ^= 1;
    expect(() => p.shared(bad), throwsA(anything));
  });

  test('QR-Link', () {
    final l = PairLink.parse('jellydroid://pair?v=1&h=192.0.2.4&p=8975&i=tv-1&n=Wohn%20zimmer&s=abc_-')!;
    expect((l.host, l.port, l.id, l.name, l.secret), ('192.0.2.4', 8975, 'tv-1', 'Wohn zimmer', 'abc_-'));
    expect(PairLink.parse('https://example.org'), isNull);
  });

  test('Cast-Rahmen hin und zurück', () {
    final long = 'ä' * 400, f = CastFrame('sender-0', 'receiver-0', 'urn:x', long), b = f.encode();
    expect(ByteData.sublistView(b).getUint32(0), b.length - 4);
    final r = CastFrame.decode(b.sublist(4));
    expect((r.source, r.dest, r.ns, r.payload), ('sender-0', 'receiver-0', 'urn:x', long));
  });
}
