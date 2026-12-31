import SwiftUI

struct DiscoverPage: View {
  @State private var filterIndex = 0

  private func matchingSource(_ l: [Media]) -> [Media] { app.visible(l).filter { filterIndex == 0 || (filterIndex == 2) == $0.isSeries } }

  private struct Block: Identifiable {
    let id: String, heading: [Media]
    var w = 200.0
    var requestTitles = false
  }

  private var blocks: [Block] {
    var l: [Block] = []
    if app.seerr.loggedIn {
      l.append(Block(id: "Beliebt", heading: app.trending, w: 280))
      l.append(Block(id: "Deine Anfragen", heading: app.requests, requestTitles: true))
      for s in services { l.append(Block(id: "Neu bei \(s.name)", heading: app.onService[s.name] ?? [])) }
      l.append(Block(id: "Beliebte Filme", heading: app.movies))
      l.append(Block(id: "Beliebte Serien", heading: app.series))
    } else {
      l.append(Block(id: "Neu in deiner Mediathek", heading: app.latest, w: 280))
    }
    l += app.genreRows.map { Block(id: $0.name, heading: $0.heading) }
    return l.map { Block(id: $0.id, heading: matchingSource($0.heading), w: $0.w, requestTitles: $0.requestTitles) }.filter { !$0.heading.isEmpty }
  }

  var body: some View {
    if app.offline {
      ScrollPage {
        PageHeader("Entdecken") { ProfileButton() }
        EmptyState("plug", "Keine Verbindung") { PillButton("Zu den Downloads", icon: "install", primary: true, onTap: openDownloads) }
      }
    } else {
      let l = blocks
      ScrollPage(onRefresh: { await app.discover(force: true) }) {
        PageHeader("Entdecken") {
          DeviceButton()
          ProfileButton()
        }
        SearchFieldButton(text: "Filme, Serien, Personen") { push(.searchNow("")) }.padding(EdgeInsets(top: 0, leading: 20, bottom: 10, trailing: 20))
        Chips(names: ["Alle", "Filme", "Serien"], current: filterIndex) { filterIndex = $0 }
        ForEach(l) { b in MediaRow(b.id, onTap: b.requestTitles ? { push(.requestTitles) } : nil) { ForEach(b.heading) { MediaTile(m: $0, w: b.w) } } }
        if l.isEmpty { if app.loadingDisc { LoadingView() } else { EmptyState("compass", "Hier gibt es noch nichts") } }
      }
    }
  }
}

struct SearchPage: View {
  let q: String
  @State private var text: String
  @State private var filterIndex = 0
  @State private var foundItems: [Media] = []
  @State private var isMissing: [Media] = []
  @State private var isFetching = false
  @State private var genres: [String] = []
  @Environment(\.dismiss) private var goBack
  @Environment(\.palette) private var f

  init(q: String) {
    self.q = q
    _text = State(initialValue: q)
  }

  private var queryText: String { text.trimmingCharacters(in: .whitespaces) }

  private var results: [Media] {
    func k(_ m: Media) -> String { "\(m.type)\(m.tmdb ?? "")" }
    let ids = Set(foundItems.filter { $0.tmdb != nil }.map(k))
    return (foundItems + isMissing.filter { !ids.contains(k($0)) }).filter { filterIndex == 0 || (filterIndex == 1) == $0.inLibrary }
  }

  var body: some View {
    let hits = results
    ScrollPage {
      GlassGroup(gapWidth: 14) {
        HStack(spacing: 10) {
          RoundButton("back", "Zurück", ic: 20) { goBack() }
          PanelField(text: $text, hint: "Filme, Serien, Personen", auto: q.isEmpty, searchNow: true, h: 48, pressKey: .search, onDone: { app.searched(queryText) })
        }
      }
      .padding(EdgeInsets(top: 6, leading: 14, bottom: 14, trailing: 16))
      if queryText.isEmpty {
        if !app.searches.isEmpty { RowBox(title: "Zuletzt gesucht") { ForEach(app.searches, id: \.self) { s in ListRow(s, icon: "clock") { text = s } } } }
        if !genres.isEmpty {
          TitleRow(title: "Genres")
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 240), spacing: 12)], spacing: 12) {
            ForEach(Array(genres.enumerated()), id: \.element) { i, g in Genre(name: g, i: i) { text = g } }
          }
          .padding(.horizontal, 20)
        }
      } else {
        Chips(names: ["Alle", "Vorhanden", "Anfragen"], current: filterIndex) { filterIndex = $0 }
        if hits.isEmpty { if isFetching { LoadingView(topInset: 120) } else { EmptyState("search", "Nichts zu „\(queryText)“ gefunden") } }
        ForEach(Array(hits.prefix(40).enumerated()), id: \.element.id) { i, m in Entrance(index: i) { rowFor(m) }.padding(EdgeInsets(top: 0, leading: 20, bottom: 4, trailing: 16)) }
      }
    }
    .task { if app.jf.loggedIn, !app.offline { genres = Array(((try? await app.jf.genres()) ?? []).prefix(8)) } }
    .task(id: queryText) { await searchNow() }
    .onDisappear { if !foundItems.isEmpty || !isMissing.isEmpty { app.searched(queryText) } }
  }

  private func rowFor(_ m: Media) -> some View {
    ImageRow(image: m.image, title: m.title, sub: [m.kind, m.inLibrary ? nil : m.statusLabel ?? "Nicht in der Mediathek"].compactMap { $0 }.joined(separator: " · "), onTap: {
      app.searched(queryText)
      showDetail(m)
    }, right: {
      if m.inLibrary {
        RoundButton("play", "Abspielen", size: 40) { startPlayback(m) }
      } else if m.statusLabel != nil {
        Ic(m.seerr == 5 ? "check" : "clock", size: 18).foregroundStyle(m.seerr == 5 ? f.okText : f.warmAccent).frame(width: Metrics.tapTarget, height: Metrics.tapTarget)
      } else {
        RoundButton("plus", "Anfragen", size: 40) { showRequestSheet(m) }
      }
    })
  }

  private func searchNow() async {
    let w = queryText
    guard !w.isEmpty else {
      foundItems = []
      isMissing = []
      return
    }
    isFetching = true
    if w != q || !foundItems.isEmpty { await pause(0.3) }
    if Task.isCancelled { return }
    async let a = app.jf.loggedIn ? (try? await app.jf.search(w)) ?? [] : []
    async let b = app.seerr.loggedIn ? (try? await app.seerr.search(w)) ?? [] : []
    let l = await a
    if !Task.isCancelled { foundItems = l }
    let m = await b
    if !Task.isCancelled { isMissing = m }
    if !Task.isCancelled { isFetching = false }
  }

  private struct Genre: View {
    let name: String, i: Int
    let onTap: () -> Void
    private static let b = ["wald", "neon", "weltall", "meer", "schnee", "canyon", "stadt", "polarlicht"]
    var body: some View {
      Pressing(label: name, onTap: onTap) {
        Color.clear.aspectRatio(2.2, contentMode: .fit)
          .overlay { SamplePhoto(Self.b[i % Self.b.count]) }
          .overlay { LinearGradient(colors: [Color(argb: 0x4006_080E), Color(argb: 0xB806_080E)], startPoint: .top, endPoint: .bottom) }
          .overlay(alignment: .bottomLeading) { Text(name).disp(16, line: 20, .white).lineLimit(1).padding(.horizontal, 14).padding(.bottom, 10) }
          .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
      }
    }
  }
}

/// Bundled photo.
struct SamplePhoto: View {
  let name: String
  init(_ name: String) { self.name = name }
  var body: some View {
    Color.clear.overlay { if let p = Bundle.main.path(forResource: name, ofType: "jpg"), let b = UIImage(contentsOfFile: p) { Image(uiImage: b).resizable().scaledToFill() } }.clipped()
  }
}
