import CryptoKit
import Foundation

/// Math from HANDY-SCHNITTSTELLE.md: P-256, HKDF-SHA256, HMAC, AES-256-GCM.
struct PairKey {
  private let k: P256.KeyAgreement.PrivateKey
  init() { k = .init() }
  init(_ secrets: Data) throws { k = try .init(rawRepresentation: secrets) }

  var pub: Data { k.publicKey.x963Representation }

  /// CryptoKit rejects points that are not on the curve.
  func shared(_ peerKey: Data) throws -> Data {
    try k.sharedSecretFromKeyAgreement(with: .init(x963Representation: peerKey)).withUnsafeBytes { Data($0) }
  }
}

func hmac(_ key: Data, _ s: String) -> Data { Data(HMAC<SHA256>.authenticationCode(for: Data(s.utf8), using: SymmetricKey(data: key))) }

private func derive(_ ikm: Data, _ salt: Data, _ info: String) -> (Data, Data) {
  let k = HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: ikm), salt: salt, info: Data(info.utf8), outputByteCount: 64).withUnsafeBytes { Data($0) }
  return (k.prefix(32), Data(k.suffix(32)))
}

func pairKeys(_ own: PairKey, _ tv: Data) throws -> (mac: Data, device: Data) {
  derive(try own.shared(tv), Data(SHA256.hash(data: own.pub + tv)), "jellydroid-pair-v1")
}

func proofText(_ who: String, _ code: String, _ phone: String, _ tv: String) -> String { "\(who)|\(code)|\(phone)|\(tv)" }

func sessionKeys(_ k: Data, _ noncePhone: Data, _ nonceTv: Data) -> (up: Data, down: Data) { derive(k, noncePhone + nonceTv, "jellydroid-session-v1") }

/// One direction of the connection. The counter advances with every message and is not transmitted.
final class Sealer {
  private let key: SymmetricKey
  private var n: UInt64 = 0
  init(_ key: Data) { self.key = SymmetricKey(data: key) }

  private func nonce() throws -> AES.GCM.Nonce {
    defer { n += 1 }
    return try AES.GCM.Nonce(data: Data(count: 4) + withUnsafeBytes(of: n.bigEndian) { Data($0) })
  }

  func seal(_ text: String) throws -> Data {
    let b = try AES.GCM.seal(Data(text.utf8), using: key, nonce: nonce())
    return b.ciphertext + b.tag
  }

  func open(_ d: Data) throws -> String {
    guard d.count >= 16 else { throw TvError("failed") }
    let b = try AES.GCM.SealedBox(nonce: nonce(), ciphertext: d.dropLast(16), tag: d.suffix(16))
    return String(decoding: try AES.GCM.open(b, using: key), as: UTF8.self)
  }
}

func same(_ a: Data, _ b: Data) -> Bool { a.count == b.count && zip(a, b).reduce(0) { $0 | ($1.0 ^ $1.1) } == 0 }
