import Foundation
import Security

/// Einstellungen in den UserDefaults, Anmeldungen und Schlüssel im Schlüsselbund.
/// Namen und Ablage stammen aus der Flutter-App (shared_preferences, flutter_secure_storage). So bleibt nach dem Update alles angemeldet.
enum Store {
  private static let d = UserDefaults.standard
  private static var geheim: [String: String] = [:]
  private static let dienst = "flutter_secure_storage_service"

  static func start() {
    // Der Schlüsselbund des iPhones überlebt das Löschen der App, die Einstellungen nicht
    if d.string(forKey: "flutter.device_id") == nil {
      SecItemDelete(grund as CFDictionary)
      set("device_id", "jellydroid-handy-\(randomId(12))")
    }
    var f = grund
    f[kSecReturnData] = true
    f[kSecReturnAttributes] = true
    f[kSecMatchLimit] = kSecMatchLimitAll
    var r: CFTypeRef?
    guard SecItemCopyMatching(f as CFDictionary, &r) == errSecSuccess, let l = r as? [[CFString: Any]] else { return }
    for x in l {
      if let k = x[kSecAttrAccount] as? String, let v = x[kSecValueData] as? Data { geheim[k] = String(decoding: v, as: UTF8.self) }
    }
  }

  private static var grund: [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: dienst] }

  static var deviceId: String { string("device_id") ?? "" }

  static func has(_ k: String) -> Bool { d.object(forKey: "flutter." + k) != nil }
  static func string(_ k: String) -> String? { d.string(forKey: "flutter." + k) }
  static func int(_ k: String) -> Int? { (d.object(forKey: "flutter." + k) as? NSNumber)?.intValue }
  static func bool(_ k: String) -> Bool? { (d.object(forKey: "flutter." + k) as? NSNumber)?.boolValue }
  static func strings(_ k: String) -> [String] { d.stringArray(forKey: "flutter." + k) ?? [] }
  static func set(_ k: String, _ v: Any?) {
    if let v { d.set(v, forKey: "flutter." + k) } else { d.removeObject(forKey: "flutter." + k) }
  }

  static func json(_ k: String) -> J { string(k).map { J(text: $0) } ?? J(nil) }
  static func setJson(_ k: String, _ v: Any?) { set(k, v.map(jsonText)) }

  static func secret(_ k: String) -> String? { geheim[k] }
  static func setSecret(_ k: String, _ v: String?) {
    geheim[k] = v
    var f = grund
    f[kSecAttrAccount] = k
    guard let v else {
      SecItemDelete(f as CFDictionary)
      return
    }
    let neu: [CFString: Any] = [kSecValueData: Data(v.utf8), kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
    if SecItemUpdate(f as CFDictionary, neu as CFDictionary) == errSecItemNotFound {
      SecItemAdd(f.merging(neu) { $1 } as CFDictionary, nil)
    }
  }

  static func randomBytes(_ n: Int) -> Data { Data((0..<n).map { _ in UInt8.random(in: 0...255) }) }
  static func randomId(_ n: Int) -> String { randomBytes(n).map { String(format: "%02x", $0) }.joined() }
}
