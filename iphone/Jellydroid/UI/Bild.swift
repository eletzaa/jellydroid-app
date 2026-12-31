import SwiftUI

/// Bilder aus dem Netz, im Arbeitsspeicher und auf dem Gerät zwischengespeichert.
enum Bilder {
  private static let speicher: NSCache<NSString, UIImage> = {
    let c = NSCache<NSString, UIImage>()
    c.totalCostLimit = 160 << 20
    return c
  }()
  private static let netz: URLSession = {
    let c = URLSessionConfiguration.default
    c.urlCache = URLCache(memoryCapacity: 8 << 20, diskCapacity: 400 << 20, directory: URL.cachesDirectory.appending(path: "bilder"))
    c.requestCachePolicy = .returnCacheDataElseLoad
    c.httpMaximumConnectionsPerHost = 8
    return URLSession(configuration: c)
  }()
  private static var laeuft: [String: Task<UIImage?, Never>] = [:]

  static func merke(_ u: String, _ b: UIImage) { speicher.setObject(b, forKey: u as NSString, cost: Int(b.size.width * b.size.height * b.scale * b.scale * 4)) }
  static func da(_ u: String?) -> UIImage? { u.flatMap { speicher.object(forKey: $0 as NSString) } }

  static func lade(_ u: String, kopf: [String: String] = [:]) async -> UIImage? {
    if let b = da(u) { return b }
    if let t = laeuft[u] { return await t.value }
    let t = Task { () -> UIImage? in
      let roh: UIImage?
      if u.hasPrefix("/") {
        roh = UIImage(contentsOfFile: u)
      } else {
        guard let url = URL(string: u) else { return nil }
        var r = URLRequest(url: url, timeoutInterval: 30)
        kopf.forEach { r.setValue($1, forHTTPHeaderField: $0) }
        guard let (d, a) = try? await netz.data(for: r), (a as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        roh = UIImage(data: d)
      }
      guard let roh, let b = await roh.byPreparingForDisplay() else { return nil }
      merke(u, b)
      return b
    }
    laeuft[u] = t
    let b = await t.value
    laeuft[u] = nil
    return b
  }
}

/// Bild aus dem Netz oder aus einem Download, weich eingeblendet. Füllt den Platz, den es bekommt.
struct Bild: View {
  let url: String?
  var ersatz: String?
  var leer: Color?
  var kopf: [String: String] = [:]
  @State private var bild: UIImage?
  @Environment(\.farben) private var f

  init(_ url: String?, ersatz: String? = nil, leer: Color? = nil, kopf: [String: String] = [:]) {
    self.url = url
    self.ersatz = ersatz
    self.leer = leer
    self.kopf = kopf
    _bild = State(initialValue: Bilder.da(url))
  }

  var body: some View {
    (leer ?? f.ph)
      .overlay { if let bild { Image(uiImage: bild).resizable().scaledToFill().transition(.opacity).allowsHitTesting(false) } }
      .clipped()
      .accessibilityHidden(true)
      .task(id: url) {
        if let b = Bilder.da(url) {
          if b !== bild { bild = b }
          return
        }
        bild = nil
        for u in [url, ersatz].compactMap({ $0 }) {
          guard let b = await Bilder.lade(u, kopf: kopf) else { continue }
          if Task.isCancelled { return }
          withAnimation(.easeOut(duration: 0.24)) { bild = b }
          return
        }
      }
  }
}

/// 16:9 mit Radius 16.
struct Bildkachel<I: View>: View {
  let url: String?
  var r = Mass.bild
  var ersatz: String?
  @ViewBuilder let auf: I

  init(_ url: String?, r: Double = Mass.bild, ersatz: String? = nil, @ViewBuilder auf: () -> I) {
    self.url = url
    self.r = r
    self.ersatz = ersatz
    self.auf = auf()
  }

  var body: some View {
    Bild(url, ersatz: ersatz).aspectRatio(16 / 9, contentMode: .fit).overlay { ZStack { auf }.frame(maxWidth: .infinity, maxHeight: .infinity) }
      .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
  }
}
extension Bildkachel where I == EmptyView {
  init(_ url: String?, r: Double = Mass.bild, ersatz: String? = nil) { self.init(url, r: r, ersatz: ersatz) { EmptyView() } }
}

extension View {
  /// Setzt etwas an den Rand eines Bildes.
  func ecke(_ a: Alignment, _ rand: Double) -> some View { padding(rand).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: a) }
}
