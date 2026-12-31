import Foundation

/// Lesender Zugriff auf JSON, ohne jeden Schritt zu prüfen.
struct J {
  let v: Any?
  init(_ v: Any?) { self.v = v is NSNull ? nil : v }
  init(text: String) { self.init(try? JSONSerialization.jsonObject(with: Data(text.utf8), options: .fragmentsAllowed)) }

  subscript(k: String) -> J { J((v as? [String: Any])?[k]) }
  subscript(i: Int) -> J {
    let l = v as? [Any]
    return J(l.flatMap { i < $0.count ? $0[i] : nil })
  }
  var da: Bool { v != nil }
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

/// Fehler mit fertigem Text für die Oberfläche.
struct Fehler: Error {
  let text: String
  init(_ text: String) { self.text = text }
}

/// Unter der Adresse antwortet nicht das Erwartete.
struct FalscherServer: Error {}
struct Zeitablauf: Error {}

struct Reply {
  let body: String
  let cookies: [String]
  var json: J { J(text: body) }
}

private let sitzung: URLSession = {
  let c = URLSessionConfiguration.ephemeral
  // Cookies verwaltet die App selbst, sie liegen im Schlüsselbund
  c.httpShouldSetCookies = false
  c.httpCookieAcceptPolicy = .never
  c.requestCachePolicy = .reloadIgnoringLocalCacheData
  c.urlCache = nil
  c.httpAdditionalHeaders = ["User-Agent": "Jellydroid", "Accept": "application/json"]
  return URLSession(configuration: c)
}()

@discardableResult
func send(_ method: String, _ url: String, headers: [String: String] = [:], body: Any? = nil, timeout: Double = 20) async throws -> Reply {
  guard let u = URL(string: url), u.host != nil else { throw FalscherServer() }
  var r = URLRequest(url: u, timeoutInterval: timeout)
  r.httpMethod = method
  for (k, v) in headers { r.setValue(v, forHTTPHeaderField: k) }
  if let body {
    r.httpBody = try JSONSerialization.data(withJSONObject: body)
    r.setValue("application/json", forHTTPHeaderField: "Content-Type")
  }
  let (d, a) = try await sitzung.data(for: r)
  let text = String(decoding: d, as: UTF8.self), h = a as? HTTPURLResponse, code = h?.statusCode ?? 0
  guard (200...299).contains(code) else { throw HttpError(code: code, body: text) }
  let felder = h?.allHeaderFields as? [String: String] ?? [:]
  return Reply(body: text, cookies: HTTPCookie.cookies(withResponseHeaderFields: felder, for: u).map { "\($0.name)=\($0.value)" })
}

/// Ergänzt https://, entfernt Schrägstriche am Ende. Im Heimnetz (IP, .local, Port 8096) gilt http://.
func cleanUrl(_ s: String) -> String {
  var u = s.trimmingCharacters(in: .whitespacesAndNewlines)
  while u.hasSuffix("/") { u.removeLast() }
  if u.isEmpty || u.contains("://") { return u }
  let host = String(u.prefix { $0 != "/" && $0 != ":" })
  let lokal = host.range(of: #"^(\d+\.){3}\d+$"#, options: .regularExpression) != nil || host.hasSuffix(".local") || host == "localhost" || !host.contains(".")
  return (lokal ? "http://" : "https://") + u
}

/// Dieselbe Adresse mit http statt https und umgekehrt.
func andereArt(_ u: String) -> String { u.hasPrefix("https") ? "http" + u.dropFirst(5) : "https" + u.dropFirst(4) }

private let erlaubt = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")
func enc(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: erlaubt) ?? s }

func pause(_ sekunden: Double) async { try? await Task.sleep(nanoseconds: UInt64(sekunden * 1e9)) }

/// Ergebnis, das später kommt. Wartende bekommen es einmal, auf Wunsch mit Frist.
final class Zusage {
  private var ergebnis: Result<J, Error>?
  private var warten: [CheckedContinuation<J, Error>] = []
  var fertig: Bool { ergebnis != nil }

  func erfuelle(_ v: J = J(nil)) { setze(.success(v)) }
  func brich(_ e: Error) { setze(.failure(e)) }

  private func setze(_ r: Result<J, Error>) {
    guard ergebnis == nil else { return }
    ergebnis = r
    let w = warten
    warten = []
    w.forEach { $0.resume(with: r) }
  }

  @discardableResult
  func wert(frist: Double, _ e: Error = Zeitablauf()) async throws -> J {
    if let r = ergebnis { return try r.get() }
    let uhr = Task { [weak self] in
      try await Task.sleep(nanoseconds: UInt64(frist * 1e9))
      self?.brich(e)
    }
    defer { uhr.cancel() }
    return try await withCheckedThrowingContinuation { warten.append($0) }
  }
}
