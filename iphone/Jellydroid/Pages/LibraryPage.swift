import SwiftUI

struct LibraryPage: View {
  private static let sectionNames = ["Filme", "Serien", "Sammlungen", "Merkliste", "Downloads"], boxType = ["Movie", "Series", "BoxSet", "Movie,Series"]
  @State private var l: [Media]?
  @State private var itemCount = 0
  @State private var requestRun = 0
  @State private var hasMore = false
  @State private var failureText: String?
  @Environment(\.palette) private var f

  /// If any of this changes, the page reloads.
  private var reloadKey: String { "\(router.librarySection) \(app.prefs.i("sort")) \(app.prefs.b("unseen")) \(app.jf.loggedIn ? app.jf.userId ?? "" : "") \(app.offline)" }

  var body: some View {
    let t = router.librarySection, extra = t == 3 ? app.markedMissing : [], allOf = extra + (l ?? [])
    ScrollPage(onRefresh: { await loadContent() }, onReachEnd: { Task { await loadContent(proceed: true) } }) {
      PageHeader("Mediathek") {
        RoundButton("search", "Suchen") { push(.searchNow("")) }
        DeviceButton()
        ProfileButton()
      }
      Chips(names: Self.sectionNames, current: t) { router.librarySection = $0 }
      if t == 4 {
        DownloadList()
      } else if app.offline {
        EmptyState("plug", "Keine Verbindung") { PillButton("Zu den Downloads", icon: "install", primary: true) { router.librarySection = 4 } }
      } else if let failureText, allOf.isEmpty {
        EmptyState("plug", failureText) { PillButton("Erneut versuchen", icon: "reset", primary: true) { Task { await loadContent() } } }
      } else if l == nil {
        LoadingView()
      } else {
        if t != 2 { sortControl(t, itemCount + extra.count) }
        if allOf.isEmpty {
          if t == 3 {
            EmptyState("mark", "Die Merkliste ist leer") { PillButton("Entdecken", icon: "compass", primary: true) { selectTab(1) } }
          } else {
            EmptyState(t == 2 ? "lib" : "check", t == 2 ? "Keine Sammlungen" : app.prefs.b("unseen") ? "Alles gesehen" : "Nichts gefunden")
          }
        } else {
          TileGrid(l: allOf) { m in
            if t == 2 { MediaTile(m: m, sub: (m.childCount ?? 0) > 0 ? "\(m.childCount ?? 0) Titel" : " ") { push(.collection(m)) } } else { MediaTile(m: m, sub: m.isSeerr ? nil : captionLine(m)) }
          }
        }
      }
    }
    .task(id: reloadKey) {
      l = nil
      await loadContent()
    }
  }

  private func sortControl(_ t: Int, _ n: Int) -> some View {
    HStack {
      Pressing(label: "Sortieren", onTap: { showSheet { SortSheet(sectionIndex: t) } }) {
        HStack(spacing: 8) {
          Text(Preferences.sortOptions[app.prefs.i("sort")]).disp(15, .mediumWeight, line: 20, f.ink)
          ChevronCircle(isOpen: false, size: 24)
        }
        .frame(height: Metrics.tapTarget)
      }
      Spacer()
      Text("\(n) Titel\(t < 2 && app.prefs.b("unseen") ? " ungesehen" : "")").txt(13, line: 18, f.dim, monospacedDigits: true)
    }
    .padding(EdgeInsets(top: 0, leading: 20, bottom: 8, trailing: 20))
  }

  private func loadContent(proceed: Bool = false) async {
    let t = router.librarySection
    if t == 4 || app.offline || !app.jf.loggedIn { return }
    if proceed, hasMore || l == nil || (l?.count ?? 0) >= itemCount { return }
    if !proceed { requestRun += 1 }
    let r = requestRun
    hasMore = true
    defer { if r == requestRun { hasMore = false } }
    do {
      let (page, n) = try await app.jf.library(Self.boxType[t], sort: t == 2 ? 0 : app.prefs.i("sort"), unseen: t < 2 && app.prefs.b("unseen"), favorites: t == 3, start: proceed ? l?.count ?? 0 : 0)
      guard r == requestRun else { return }
      l = proceed ? (l ?? []) + page : page
      itemCount = n
      failureText = nil
    } catch { if r == requestRun, !Task.isCancelled { failureText = AppModel.failureText(error) } }
  }
}

private struct SortSheet: View {
  let sectionIndex: Int
  var body: some View {
    SheetFrame("Sortieren") {
      OptionBox(bottomInset: sectionIndex < 2 ? 14 : 0) {
        ForEach(Array(Preferences.sortOptions.enumerated()), id: \.offset) { i, s in
          OptionRow(s, sel: app.prefs.i("sort") == i) {
            app.prefs.set("sort", i)
            router.sheetItem = nil
          }
        }
      }
      if sectionIndex < 2 { RowBox(pad: .noInsets) { ToggleRow("Nur Ungesehenes", app.prefs.b("unseen")) { app.prefs.set("unseen", $0) } } }
    }
  }
}

private func captionLine(_ m: Media) -> String {
  let n = m.childCount ?? 0
  return [m.year.map(String.init), m.type == "Movie" && m.minutes > 0 ? "\(m.minutes) Min" : nil, m.type == "Series" && n > 0 ? (n == 1 ? "1 Staffel" : "\(n) Staffeln") : nil].compactMap { $0 }.joined(separator: " · ")
}

struct CollectionPage: View {
  let m: Media
  @State private var l: [Media]?
  @State private var failureText: String?
  var body: some View {
    ScrollPage {
      SubpageHeader(m.name) { DeviceButton() }
      if let failureText { EmptyState("plug", failureText) } else if let l { TileGrid(l: l) { MediaTile(m: $0, sub: captionLine($0)) } } else { LoadingView() }
    }
    .task {
      guard l == nil else { return }
      do { l = try await app.jf.boxItems(m.id) } catch { failureText = AppModel.failureText(error) }
    }
  }
}

struct RequestsPage: View {
  private static let st = ["Angefragt", "Genehmigt", "Lädt", "Verfügbar"]
  private static func availabilityRank(_ m: Media) -> Int { (m.seerr ?? 0) >= 5 ? 3 : (m.seerr ?? 0) >= 3 ? 2 : m.requestStatus == 2 ? 1 : 0 }
  @Environment(\.palette) private var f

  var body: some View {
    ScrollPage(narrow: true, onRefresh: { await app.loadRequests() }) {
      SubpageHeader("Deine Anfragen")
      if app.requests.isEmpty { EmptyState("clock", "Noch keine Anfragen") }
      ForEach(Array(app.requests.enumerated()), id: \.element.id) { i, m in Entrance(index: i) { cardView(m) }.padding(EdgeInsets(top: 0, leading: 20, bottom: 10, trailing: 20)) }
    }
  }

  private func cardView(_ m: Media) -> some View {
    let s = Self.availabilityRank(m), cancelLabel = m.requestStatus == 3
    return Pressing(scale: 0.985, onTap: { showDetail(m) }) {
      HStack(spacing: 14) {
        ImageTile(m.image, r: 14).frame(width: 124)
        VStack(alignment: .leading, spacing: 0) {
          Text(m.name).disp(16, line: 21, f.ink).lineLimit(2)
          Text(m.seerr == 4 ? "Einige Staffeln sind verfügbar" : m.kind).txt(13, line: 18, f.dim, monospacedDigits: true).lineLimit(2)
          HStack(spacing: 4) { ForEach(0..<4, id: \.self) { n in Capsule().fill(cancelLabel ? f.a(0.16) : s == 3 ? Palette.ok : n <= s ? f.warmAccent : f.a(0.16)).frame(height: 4) } }.padding(.top, 8).padding(.bottom, 4)
          Text(cancelLabel ? "Abgelehnt" : Self.st[s]).txt(13, line: 18, cancelLabel ? f.errorText : f.ink)
        }
        .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
      }
      .padding(12).background(f.a(0.07), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
  }
}
