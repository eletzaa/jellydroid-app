import SwiftUI

/// Images from the network, cached in memory and on the device.
enum ImageLoader {
  private static let memoryCache: NSCache<NSString, UIImage> = {
    let c = NSCache<NSString, UIImage>()
    c.totalCostLimit = 160 << 20
    return c
  }()
  private static let imageSession: URLSession = {
    let c = URLSessionConfiguration.default
    c.urlCache = URLCache(memoryCapacity: 8 << 20, diskCapacity: 400 << 20, directory: URL.cachesDirectory.appending(path: "images"))
    c.requestCachePolicy = .returnCacheDataElseLoad
    c.httpMaximumConnectionsPerHost = 8
    return URLSession(configuration: c)
  }()
  private static var pendingLoads: [String: Task<UIImage?, Never>] = [:]

  static func remember(_ u: String, _ b: UIImage) { memoryCache.setObject(b, forKey: u as NSString, cost: Int(b.size.width * b.size.height * b.scale * b.scale * 4)) }
  static func cached(_ u: String?) -> UIImage? { u.flatMap { memoryCache.object(forKey: $0 as NSString) } }

  static func loadContent(_ u: String, head: [String: String] = [:]) async -> UIImage? {
    if let b = cached(u) { return b }
    if let t = pendingLoads[u] { return await t.value }
    let t = Task { () -> UIImage? in
      let rawData: UIImage?
      if u.hasPrefix("/") {
        rawData = UIImage(contentsOfFile: u)
      } else {
        guard let url = URL(string: u) else { return nil }
        var r = URLRequest(url: url, timeoutInterval: 30)
        head.forEach { r.setValue($1, forHTTPHeaderField: $0) }
        guard let (d, a) = try? await imageSession.data(for: r), (a as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        rawData = UIImage(data: d)
      }
      guard let rawData, let b = await rawData.byPreparingForDisplay() else { return nil }
      remember(u, b)
      return b
    }
    pendingLoads[u] = t
    let b = await t.value
    pendingLoads[u] = nil
    return b
  }
}

/// Image from the network or a download, faded in. Fills the space it gets.
struct RemoteImage: View {
  let url: String?
  var fallback: String?
  var placeholderColor: Color?
  var head: [String: String] = [:]
  @State private var picture: UIImage?
  @Environment(\.palette) private var f

  init(_ url: String?, fallback: String? = nil, placeholderColor: Color? = nil, head: [String: String] = [:]) {
    self.url = url
    self.fallback = fallback
    self.placeholderColor = placeholderColor
    self.head = head
    _picture = State(initialValue: ImageLoader.cached(url))
  }

  var body: some View {
    (placeholderColor ?? f.ph)
      .overlay { if let picture { Image(uiImage: picture).resizable().scaledToFill().transition(.opacity).allowsHitTesting(false) } }
      .clipped()
      .accessibilityHidden(true)
      .task(id: url) {
        if let b = ImageLoader.cached(url) {
          if b !== picture { picture = b }
          return
        }
        picture = nil
        for u in [url, fallback].compactMap({ $0 }) {
          guard let b = await ImageLoader.loadContent(u, head: head) else { continue }
          if Task.isCancelled { return }
          withAnimation(.easeOut(duration: 0.24)) { picture = b }
          return
        }
      }
  }
}

/// 16:9 with radius 16.
struct ImageTile<I: View>: View {
  let url: String?
  var r = Metrics.imageRadius
  var fallback: String?
  @ViewBuilder let badge: I

  init(_ url: String?, r: Double = Metrics.imageRadius, fallback: String? = nil, @ViewBuilder badge: () -> I) {
    self.url = url
    self.r = r
    self.fallback = fallback
    self.badge = badge()
  }

  var body: some View {
    RemoteImage(url, fallback: fallback).aspectRatio(16 / 9, contentMode: .fit).overlay { ZStack { badge }.frame(maxWidth: .infinity, maxHeight: .infinity) }
      .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
  }
}
extension ImageTile where I == EmptyView {
  init(_ url: String?, r: Double = Metrics.imageRadius, fallback: String? = nil) { self.init(url, r: r, fallback: fallback) { EmptyView() } }
}

extension View {
  /// Places something at the edge of an image.
  func cornerInset(_ a: Alignment, _ edgeInset: Double) -> some View { padding(edgeInset).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: a) }
}
