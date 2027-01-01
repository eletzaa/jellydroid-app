import Foundation

/// Read access to JSON without checking every step.
struct J {
  let v: Any?
  init(_ v: Any?) { self.v = v is NSNull ? nil : v }
  init(text: String) { self.init(try? JSONSerialization.jsonObject(with: Data(text.utf8), options: .fragmentsAllowed)) }

  subscript(k: String) -> J { J((v as? [String: Any])?[k]) }
  subscript(i: Int) -> J {
    let l = v as? [Any]
    return J(l.flatMap { i < $0.count ? $0[i] : nil })
  }
  var exists: Bool { v != nil }
  var map: [String: Any]? { v as? [String: Any] }
  var list: [J] { (v as? [Any] ?? []).map(J.init) }
  var str: String? { v as? String }
  var num: Double? { (v as? NSNumber)?.doubleValue }
  var int: Int? { (v as? NSNumber)?.intValue }
  var bool: Bool { (v as? NSNumber)?.boolValue ?? false }
}

func jsonText(_ o: Any) -> String {
  guard let d = try? JSONSerialization.data(withJSONObject: o, options: .fragmentsAllowed) else { return "null" }
  return String(decoding: d, as: UTF8.self)
}

struct HttpError: Error {
  let code: Int
  let body: String
}

/// Error with a finished text for the interface.
struct UserError: Error {
  let text: String
  init(_ text: String) { self.text = text }
}

/// Something unexpected answers at this address.
struct UnexpectedServer: Error {}
struct TimeoutFailure: Error {}

struct Reply {
  let body: String
  let cookies: [String]
  var json: J { J(text: body) }
}

private let httpSession: URLSession = {
  let c = URLSessionConfiguration.ephemeral
  // The app manages cookies itself, they live in the keychain
  c.httpShouldSetCookies = false
  c.httpCookieAcceptPolicy = .never
  c.requestCachePolicy = .reloadIgnoringLocalCacheData
  c.urlCache = nil
  c.httpAdditionalHeaders = ["User-Agent": "Jellydroid", "Accept": "application/json"]
  return URLSession(configuration: c)
}()

@discardableResult
func send(_ method: String, _ url: String, headers: [String: String] = [:], body: Any? = nil, timeout: Double = 20) async throws -> Reply {
  guard let u = URL(string: url), u.host != nil else { throw UnexpectedServer() }
  var r = URLRequest(url: u, timeoutInterval: timeout)
  r.httpMethod = method
  for (k, v) in headers { r.setValue(v, forHTTPHeaderField: k) }
  if let body {
    r.httpBody = try JSONSerialization.data(withJSONObject: body)
    r.setValue("application/json", forHTTPHeaderField: "Content-Type")
  }
  let (d, a) = try await httpSession.data(for: r)
  let text = String(decoding: d, as: UTF8.self), h = a as? HTTPURLResponse, code = h?.statusCode ?? 0
  guard (200...299).contains(code) else { throw HttpError(code: code, body: text) }
  let headerFields = h?.allHeaderFields as? [String: String] ?? [:]
  return Reply(body: text, cookies: HTTPCookie.cookies(withResponseHeaderFields: headerFields, for: u).map { "\($0.name)=\($0.value)" })
}

/// Adds https:// and removes trailing slashes. On the home network (IP, .local, port 8096) http:// applies.
func cleanUrl(_ s: String) -> String {
  var u = s.trimmingCharacters(in: .whitespacesAndNewlines)
  while u.hasSuffix("/") { u.removeLast() }
  if u.isEmpty || u.contains("://") { return u }
  let host = String(u.prefix { $0 != "/" && $0 != ":" })
  let isLocalHost = host.range(of: #"^(\d+\.){3}\d+$"#, options: .regularExpression) != nil || host.hasSuffix(".local") || host == "localhost" || !host.contains(".")
  return (isLocalHost ? "http://" : "https://") + u
}

/// The same address with http instead of https and vice versa.
func otherScheme(_ u: String) -> String { u.hasPrefix("https") ? "http" + u.dropFirst(5) : "https" + u.dropFirst(4) }

private let permitted = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")
func enc(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: permitted) ?? s }

func pause(_ secondsOf: Double) async { try? await Task.sleep(nanoseconds: UInt64(secondsOf * 1e9)) }

/// Result that arrives later. Waiters get it once, with a deadline if they want.
final class Deferred {
  private var outcome: Result<J, Error>?
  private var waitingTasks: [CheckedContinuation<J, Error>] = []
  var isDone: Bool { outcome != nil }

  func fulfill(_ v: J = J(nil)) { applyValue(.success(v)) }
  func fail(_ e: Error) { applyValue(.failure(e)) }

  private func applyValue(_ r: Result<J, Error>) {
    guard outcome == nil else { return }
    outcome = r
    let w = waitingTasks
    waitingTasks = []
    w.forEach { $0.resume(with: r) }
  }

  @discardableResult
  func awaitValue(withDeadline: Double, _ e: Error = TimeoutFailure()) async throws -> J {
    if let r = outcome { return try r.get() }
    let timeoutTask = Task { [weak self] in
      try await Task.sleep(nanoseconds: UInt64(withDeadline * 1e9))
      self?.fail(e)
    }
    defer { timeoutTask.cancel() }
    return try await withCheckedThrowingContinuation { waitingTasks.append($0) }
  }
}
