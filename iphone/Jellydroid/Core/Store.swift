import Foundation
import Security

/// Preferences in UserDefaults, sign-ins and keys in the keychain.
/// Names and storage come from the Flutter app (shared_preferences, flutter_secure_storage), so everything stays signed in after the update.
enum Store {
  private static let d = UserDefaults.standard
  private static var secrets: [String: String] = [:]
  private static let serviceName = "flutter_secure_storage_service"

  static func start() {
    // The iPhone keychain survives deleting the app, the preferences do not
    if d.string(forKey: "flutter.device_id") == nil {
      SecItemDelete(baseQuery as CFDictionary)
      set("device_id", "jellydroid-handy-\(randomId(12))")
    }
    var f = baseQuery
    f[kSecReturnData] = true
    f[kSecReturnAttributes] = true
    f[kSecMatchLimit] = kSecMatchLimitAll
    var r: CFTypeRef?
    guard SecItemCopyMatching(f as CFDictionary, &r) == errSecSuccess, let l = r as? [[CFString: Any]] else { return }
    for x in l {
      if let k = x[kSecAttrAccount] as? String, let v = x[kSecValueData] as? Data { secrets[k] = String(decoding: v, as: UTF8.self) }
    }
  }

  private static var baseQuery: [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: serviceName] }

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

  static func secret(_ k: String) -> String? { secrets[k] }
  static func setSecret(_ k: String, _ v: String?) {
    secrets[k] = v
    var f = baseQuery
    f[kSecAttrAccount] = k
    guard let v else {
      SecItemDelete(f as CFDictionary)
      return
    }
    let newValues: [CFString: Any] = [kSecValueData: Data(v.utf8), kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
    if SecItemUpdate(f as CFDictionary, newValues as CFDictionary) == errSecItemNotFound {
      SecItemAdd(f.merging(newValues) { $1 } as CFDictionary, nil)
    }
  }

  static func randomBytes(_ n: Int) -> Data { Data((0..<n).map { _ in UInt8.random(in: 0...255) }) }
  static func randomId(_ n: Int) -> String { randomBytes(n).map { String(format: "%02x", $0) }.joined() }
}
