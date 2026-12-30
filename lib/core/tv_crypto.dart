import 'dart:convert';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

import 'store.dart';

/// Rechnung aus HANDY-SCHNITTSTELLE.md: P-256, HKDF-SHA256, HMAC, AES-256-GCM.
final _curve = ECCurve_secp256r1();

Uint8List _bytes(BigInt v, [int len = 32]) {
  final out = Uint8List(len);
  for (var i = len - 1; i >= 0; i--) {
    out[i] = (v & BigInt.from(255)).toInt();
    v >>= 8;
  }
  return out;
}

BigInt _int(List<int> b) => b.fold(BigInt.zero, (a, x) => (a << 8) | BigInt.from(x));

class PairKey {
  PairKey._(this._d) : public = (_curve.G * _d)!.getEncoded(false);

  factory PairKey.random() {
    while (true) {
      final d = _int(Store.randomBytes(32));
      if (d > BigInt.zero && d < _curve.n) return PairKey._(d);
    }
  }
  factory PairKey.of(List<int> secret) => PairKey._(_int(secret));

  final BigInt _d;
  final Uint8List public;

  Uint8List shared(List<int> other) {
    final q = _curve.curve.decodePoint(other);
    if (q == null || q.isInfinity) throw const FormatException('Schlüssel');
    // Punkt muss auf der Kurve liegen
    final x = q.x!, y = q.y!;
    if (y * y != x * x * x + _curve.curve.a! * x + _curve.curve.b!) throw const FormatException('Schlüssel');
    return _bytes((q * _d)!.x!.toBigInteger()!);
  }
}

Uint8List join(List<List<int>> l) => Uint8List.fromList([for (final x in l) ...x]);
Uint8List sha256(List<int> b) => SHA256Digest().process(Uint8List.fromList(b));

Uint8List hmac(List<int> key, String s) => (HMac(SHA256Digest(), 64)..init(KeyParameter(Uint8List.fromList(key)))).process(utf8.encode(s));

(Uint8List, Uint8List) derive(List<int> ikm, List<int> salt, String info) {
  final h = HKDFKeyDerivator(SHA256Digest())..init(HkdfParameters(Uint8List.fromList(ikm), 64, Uint8List.fromList(salt), utf8.encode(info)));
  final okm = Uint8List(64);
  h.deriveKey(null, 0, okm, 0);
  return (okm.sublist(0, 32), okm.sublist(32));
}

(Uint8List mac, Uint8List device) pairKeys(PairKey own, List<int> tv) => derive(own.shared(tv), sha256(join([own.public, tv])), 'jellydroid-pair-v1');

String proofText(String who, String code, String phone, String tv) => '$who|$code|$phone|$tv';

(Uint8List up, Uint8List down) sessionKeys(List<int> k, List<int> nPhone, List<int> nTv) => derive(k, join([nPhone, nTv]), 'jellydroid-session-v1');

/// Eine Richtung der Verbindung. Der Zähler läuft bei jeder Nachricht mit und wird nicht übertragen.
class Sealer {
  Sealer(this._key);
  final Uint8List _key;
  int _n = 0;

  Uint8List _run(bool enc, List<int> data) {
    final iv = Uint8List(12);
    ByteData.sublistView(iv).setUint64(4, _n++);
    final c = GCMBlockCipher(AESEngine())..init(enc, AEADParameters(KeyParameter(_key), 128, iv, Uint8List(0)));
    return c.process(Uint8List.fromList(data));
  }

  Uint8List seal(String text) => _run(true, utf8.encode(text));
  String open(List<int> data) => utf8.decode(_run(false, data));
}

bool same(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var d = 0;
  for (var i = 0; i < a.length; i++) {
    d |= a[i] ^ b[i];
  }
  return d == 0;
}
