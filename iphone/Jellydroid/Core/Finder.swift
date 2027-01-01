import Foundation
import Observation

struct Found: Hashable {
  let name: String
  let host: String
  let port: Int
  var attrs: [String: String] = [:]
}

/// Looks for a service on the home network (Bonjour) while start is active.
@Observable
final class Finder: NSObject, NetServiceBrowserDelegate, NetServiceDelegate {
  @ObservationIgnored private let type: String
  private var foundByName: [String: Found] = [:]
  @ObservationIgnored private var browser: NetServiceBrowser?
  @ObservationIgnored private var resolvingServices: [String: NetService] = [:]

  init(_ type: String) { self.type = type }

  var found: [Found] { foundByName.values.sorted { $0.name < $1.name } }

  func start() {
    guard browser == nil else { return }
    let b = NetServiceBrowser()
    b.delegate = self
    browser = b
    b.searchForServices(ofType: type + ".", inDomain: "local.")
  }

  func stop() {
    browser?.stop()
    browser = nil
    resolvingServices.values.forEach { $0.stop() }
    resolvingServices = [:]
  }

  /// Search again, for example after a network change.
  func restart() {
    stop()
    foundByName = [:]
    start()
  }

  func netServiceBrowser(_ b: NetServiceBrowser, didFind s: NetService, moreComing: Bool) {
    resolvingServices[s.name] = s
    s.delegate = self
    s.resolve(withTimeout: 8)
  }

  func netServiceBrowser(_ b: NetServiceBrowser, didRemove s: NetService, moreComing: Bool) {
    resolvingServices[s.name] = nil
    foundByName[s.name] = nil
  }

  func netServiceBrowser(_ b: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
    if b === browser { browser = nil }
  }

  func netServiceDidResolveAddress(_ s: NetService) {
    let hostAddresses = (s.addresses ?? []).compactMap(Self.numericAddress)
    guard let host = hostAddresses.first(where: { !$0.contains(":") }) ?? hostAddresses.first ?? s.hostName else { return }
    let txt = s.txtRecordData().map(NetService.dictionary(fromTXTRecord:)) ?? [:]
    foundByName[s.name] = Found(name: s.name, host: host, port: s.port, attrs: txt.mapValues { String(decoding: $0, as: UTF8.self) })
  }

  private static func numericAddress(_ d: Data) -> String? {
    d.withUnsafeBytes { r -> String? in
      guard let a = r.baseAddress?.assumingMemoryBound(to: sockaddr.self) else { return nil }
      var h = [CChar](repeating: 0, count: Int(NI_MAXHOST))
      return getnameinfo(a, socklen_t(d.count), &h, socklen_t(h.count), nil, 0, NI_NUMERICHOST) == 0 ? String(cString: h) : nil
    }
  }
}
