import SwiftUI

func showDownloadSheet(_ m: Media) { showSheet { DownloadSheet(m: m) } }
func showSeriesDownloadSheet(_ s: Media, _ episodeItems: [Media], _ upNext: Media?) { showSheet { SeriesDownloadSheet(seriesItem: s, episodeItems: episodeItems, upNext: upNext) } }
func showRequestSheet(_ m: Media) {
  guard app.seerr.loggedIn else { return showToast("Seerr ist nicht verbunden") }
  showSheet { RequestSheet(m: m) }
}

/// Error text in the middle of a sheet.
struct SheetError: View {
  let text: String
  @Environment(\.palette) private var f
  var body: some View { Text(text).txt(15, line: 20, f.dim).multilineTextAlignment(.center).frame(maxWidth: .infinity) }
}

/// Download sheet with quality and size.
private struct DownloadSheet: View {
  let m: Media
  @State private var resolvedItem: Media?
  @State private var mediaFile: Source?
  @State private var failureText: String?
  @State private var q = app.prefs.i("dlq")

  var body: some View {
    SheetFrame("Laden") {
      OptionBox(bottomInset: 0) {
        ForEach(Array(Preferences.downloadOptions.enumerated()), id: \.offset) { i, l in
          OptionRow(l, sel: q == i, value: mediaFile.map { gigabytes(Downloads.estimate($0, resolvedItem?.runtime ?? 0, i)) } ?? (failureText == nil ? "…" : nil)) { q = i }
        }
      }
    } footer: {
      PillButton(failureText ?? (resolvedItem?.isEpisode == true ? "\(resolvedItem?.label ?? "Folge") laden" : m.isSeries ? "Folge laden" : "Film laden"), icon: "install", primary: true, wide: true, enabled: mediaFile != nil) {
        guard let t = resolvedItem else { return }
        router.sheetItem = nil
        showToast(app.prefs.b("dlw") && !app.wifi ? "Lädt, sobald WLAN da ist" : "Wird geladen")
        transmit { try await downloads.add(t, q) }
      }
    }
    .task {
      do {
        let x = try await app.jf.playable(m)
        resolvedItem = x
        mediaFile = try await downloads.info(x)
      } catch { failureText = AppModel.failureText(error) }
    }
  }
}

func seasonTitle(_ n: Int) -> String { n == 0 ? "Extras" : "Staffel \(n)" }

/// Seasons in order, extras at the end.
func seasonsOf(_ l: [Media]) -> [Int] { Set(l.map { $0.season ?? 0 }).sorted { ($0 == 0 ? 999 : $0) < ($1 == 0 ? 999 : $1) } }

/// The next three episodes after the given one, without extras, downloaded and watched ones.
func nextEpisodes(_ l: [Media], _ since: Media?, _ downloaded: (Media) -> Bool) -> [Media] {
  let i = since.flatMap { a in l.firstIndex { $0.id == a.id } } ?? 0
  return Array(l.dropFirst(i).filter { ($0.season ?? 0) > 0 && !downloaded($0) && (!$0.played || $0.id == since?.id) }.prefix(3))
}

/// Download sheet of a series: whole series, next three episodes or a custom selection across all seasons.
private struct SeriesDownloadSheet: View {
  let seriesItem: Media
  @State var episodeItems: [Media]
  @State var upNext: Media?
  @State private var mediaFiles: [String: Source] = [:]
  @State private var choice = 1
  @State private var picking = false
  @State private var q = app.prefs.i("dlq")
  @State private var failureText: String?
  @State private var selectedSeason: Int?
  @State private var sel = Set<String>()
  @Environment(\.palette) private var f

  private func isDownloaded(_ e: Media) -> Bool { downloads.of(e.id) != nil }
  private var whole: [Media] { episodeItems.filter { ($0.season ?? 0) > 0 && !isDownloaded($0) } }
  private var three: [Media] { nextEpisodes(episodeItems, upNext, isDownloaded) }
  private var picked: [Media] { episodeItems.filter { sel.contains($0.id) && !isDownloaded($0) } }
  private var chosen: [Media] { picking || choice == 2 ? picked : choice == 0 ? whole : three }
  private func countLabel(_ n: Int) -> String { n == 1 ? "1 Folge" : "\(n) Folgen" }
  private func bytes(_ l: [Media], _ q: Int) -> Int { l.reduce(0) { s, e in s + (mediaFiles[e.id].map { Downloads.estimate($0, e.runtime, q) } ?? 0) } }
  private func sizeText(_ l: [Media], _ q: Int) -> String { mediaFiles.isEmpty ? (failureText == nil ? "…" : "") : gigabytes(bytes(l, q)) }

  var body: some View {
    let l = chosen, seasonNumbers = seasonsOf(episodeItems)
    SheetFrame(picking ? "Folgen auswählen" : "Laden", goBack: picking ? { setPicking(false) } : nil, scrollTarget: picking ? selectedSeason ?? 0 : -1) {
      if episodeItems.isEmpty {
        if let failureText { SheetError(text: failureText) } else { Spinner().padding(30) }
      } else if picking {
        selectionView
      } else {
        mediaKinds
      }
    } footer: {
      PillButton(
        l.isEmpty ? (picking ? "Folgen auswählen" : "Laden") : ["\(countLabel(l.count)) laden", picking && !mediaFiles.isEmpty ? sizeText(l, q) : nil].compactMap { $0 }.joined(separator: " · "), icon: "install", primary: true, wide: true, enabled: !l.isEmpty
      ) {
        guard downloads.fits(bytes(l, q)) else { return showToast("Zu wenig Speicher auf dem Gerät") }
        router.sheetItem = nil
        showToast(app.prefs.b("dlw") && !app.wifi ? "Lädt, sobald WLAN da ist" : l.count == 1 ? "1 Folge wird geladen" : "\(l.count) Folgen werden geladen")
        downloads.addAll(l, q, mediaFiles)
      }
    } pinned: {
      if picking {
        Chips(names: seasonNumbers.map(chip), current: seasonNumbers.firstIndex(of: selectedSeason ?? 0) ?? 0, pad: EdgeInsets(top: 0, leading: 16, bottom: 4, trailing: 16)) { selectedSeason = seasonNumbers[$0] }
      }
    }
    .task { await loadContent() }
  }

  private func chip(_ n: Int) -> String {
    let k = picked.count { ($0.season ?? 0) == n }
    return k > 0 ? "\(seasonTitle(n)) · \(k)" : seasonTitle(n)
  }

  private func setPicking(_ enabled: Bool) {
    picking = enabled
    if !enabled { choice = !sel.isEmpty ? 2 : choice == 2 ? 1 : choice }
  }

  private func loadContent() async {
    do {
      if episodeItems.isEmpty { episodeItems = try await app.jf.episodes(seriesItem.id) }
      if upNext == nil { upNext = episodeItems.first { ($0.season ?? 0) > 0 && !$0.played } }
      selectedSeason = upNext?.season ?? seasonsOf(episodeItems).first
      if three.isEmpty, choice == 1 { choice = 0 }
      mediaFiles = try await app.jf.sources(seriesItem.id)
    } catch { failureText = AppModel.failureText(error) }
  }

  private var mediaKinds: some View {
    let allOf = whole, n3 = three, l = chosen
    return VStack(spacing: 0) {
      OptionBox {
        OptionRow("Ganze Serie", sel: choice == 0, value: allOf.isEmpty ? "Geladen" : countLabel(allOf.count), onTap: allOf.isEmpty ? nil : { choice = 0 })
        OptionRow(n3.count == 1 ? "Nächste Folge" : "Nächste \(n3.isEmpty ? 3 : n3.count) Folgen", sel: choice == 1, value: n3.isEmpty ? nil : n3.count == 1 ? n3[0].label : "ab \(n3[0].label ?? "")", onTap: n3.isEmpty ? nil : { choice = 1 })
        OptionRow("Folgen auswählen", sel: choice == 2, value: sel.isEmpty ? nil : "\(picked.count) gewählt", opensPage: true) { setPicking(true) }
      }
      OptionBox(bottomInset: 0) { ForEach(Array(Preferences.downloadOptions.enumerated()), id: \.offset) { i, t in OptionRow(t, sel: q == i, value: sizeText(l, i)) { q = i } } }
    }
  }

  private var selectionView: some View {
    let l = episodeItems.filter { ($0.season ?? 0) == selectedSeason }, isOriginal = l.filter { !isDownloaded($0) }, fullItem = !isOriginal.isEmpty && isOriginal.allSatisfy { sel.contains($0.id) }
    return VStack(spacing: 0) {
      Pressing(scale: 0.985, enabled: !isOriginal.isEmpty, picked: fullItem, onTap: { for e in isOriginal { if fullItem { sel.remove(e.id) } else { sel.insert(e.id) } } }) {
        HStack {
          Text("Ganze Staffel").txt(16, line: 21, f.a(isOriginal.isEmpty ? 0.45 : 1))
          Spacer()
          CheckMark(on: fullItem || isOriginal.isEmpty)
        }
        .padding(.horizontal, 8).padding(.vertical, 10)
      }
      LazyVStack(spacing: 0) {
        ForEach(l) { e in
          let alreadyThere = isDownloaded(e)
          let sub = alreadyThere
            ? (downloads.has(e.id) ? "Geladen" : "Wird geladen")
            : [e.minutes > 0 ? "\(e.minutes) Min" : nil, mediaFiles[e.id] != nil ? sizeText([e], q) : nil, e.played ? "Gesehen" : nil].compactMap { $0 }.joined(separator: " · ")
          ImageRow(image: e.image, title: "\(e.episode ?? 0). \(e.name)", sub: sub, fallback: seriesItem.image, checked: alreadyThere ? nil : sel.contains(e.id), enabled: !alreadyThere, onTap: { if sel.remove(e.id) == nil { sel.insert(e.id) } }).opacity(alreadyThere ? 0.45 : 1).padding(.horizontal, 8)
        }
      }
    }
  }
}

/// Request sheet: seasons for series, quality for films.
private struct RequestSheet: View {
  let m: Media
  @State private var seasonList: [SeerrSeason]?
  @State private var sel = Set<Int>()
  @State private var uhd = 0
  @State private var isSending = false
  @State private var failureText: String?
  private var seriesItem: Bool { m.type == "Series" }

  var body: some View {
    SheetFrame(m.name) {
      if !seriesItem {
        RowBox(pad: .noInsets) { Dropdown("Qualität", ["1080p", "4K"], uhd) { uhd = $0 } }
      } else if let failureText {
        SheetError(text: failureText)
      } else if let seasonList {
        OptionBox(bottomInset: 0) {
          ForEach(seasonList, id: \.number) { x in
            OptionRow(
              "Staffel \(x.number)", sel: sel.contains(x.number), value: x.status >= 5 ? "Vorhanden" : x.status == 4 ? "Teilweise" : x.status >= 2 ? "Angefragt" : "\(x.episodes) Folgen",
              onTap: x.status > 1 ? nil : { if sel.remove(x.number) == nil { sel.insert(x.number) } })
          }
        }
      } else {
        Spinner().padding(30)
      }
    } footer: {
      PillButton(!seriesItem ? "Anfragen" : sel.isEmpty ? "Staffel wählen" : sel.count == 1 ? "1 Staffel anfragen" : "\(sel.count) Staffeln anfragen", icon: "plus", primary: true, wide: true, busy: isSending, enabled: !seriesItem || !sel.isEmpty) {
        Task { await requestTitles() }
      }
    }
    .task {
      guard seriesItem, seasonList == nil else { return }
      do {
        let l = m.seasons.isEmpty ? try await app.seerr.detail(m)?.seasons ?? [] : m.seasons
        if let n = l.first(where: { $0.status <= 1 })?.number { sel = [n] }
        seasonList = l
      } catch { failureText = AppModel.failureText(error) }
    }
  }

  private func requestTitles() async {
    isSending = true
    defer { isSending = false }
    do {
      try await app.seerr.request(m, seasons: seriesItem ? sel.sorted() : nil, uhd: uhd == 1)
      m.seerr = m.seerr == 4 ? 4 : 2
      m.requestStatus = 1
      Task { await app.loadRequests() }
      router.sheetItem = nil
      showToast("„\(m.name)“ angefragt")
    } catch { showToast(AppModel.failureText(error)) }
  }
}
