import Foundation
import Observation

struct Found: Hashable {
  let name: String
  let host: String
  let port: Int
  var attrs: [String: String] = [:]
}

/// Sucht einen Dienst im Heimnetz (Bonjour), solange start läuft.
@Observable
final class Finder: NSObject, NetServiceBrowserDelegate, NetServiceDelegate {
  @ObservationIgnored private let type: String
  private var alle: [String: Found] = [:]
  @ObservationIgnored private var suche: NetServiceBrowser?
  @ObservationIgnored private var dienste: [String: NetService] = [:]

  init(_ type: String) { self.type = type }

  var found: [Found] { alle.values.sorted { $0.name < $1.name } }

  func start() {
    guard suche == nil else { return }
    let b = NetServiceBrowser()
    b.delegate = self
    suche = b
    b.searchForServices(ofType: type + ".", inDomain: "local.")
  }

  func stop() {
    suche?.stop()
    suche = nil
    dienste.values.forEach { $0.stop() }
    dienste = [:]
  }

  /// Neu suchen, zum Beispiel nach einem Netzwechsel.
  func restart() {
    stop()
    alle = [:]
    start()
  }

  func netServiceBrowser(_ b: NetServiceBrowser, didFind s: NetService, moreComing: Bool) {
    dienste[s.name] = s
    s.delegate = self
    s.resolve(withTimeout: 8)
  }

  func netServiceBrowser(_ b: NetServiceBrowser, didRemove s: NetService, moreComing: Bool) {
    dienste[s.name] = nil
    alle[s.name] = nil
  }

  func netServiceBrowser(_ b: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
    if b === suche { suche = nil }
  }

  func netServiceDidResolveAddress(_ s: NetService) {
    let orte = (s.addresses ?? []).compactMap(Self.adresse)
    guard let host = orte.first(where: { !$0.contains(":") }) ?? orte.first ?? s.hostName else { return }
    let txt = s.txtRecordData().map(NetService.dictionary(fromTXTRecord:)) ?? [:]
    alle[s.name] = Found(name: s.name, host: host, port: s.port, attrs: txt.mapValues { String(decoding: $0, as: UTF8.self) })
  }

  private static func adresse(_ d: Data) -> String? {
    d.withUnsafeBytes { r -> String? in
      guard let a = r.baseAddress?.assumingMemoryBound(to: sockaddr.self) else { return nil }
      var h = [CChar](repeating: 0, count: Int(NI_MAXHOST))
      return getnameinfo(a, socklen_t(d.count), &h, socklen_t(h.count), nil, 0, NI_NUMERICHOST) == 0 ? String(cString: h) : nil
    }
  }
}
