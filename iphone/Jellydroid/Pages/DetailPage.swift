import SwiftUI

struct DetailPage: View {
  private let initialItem: Media
  @State private var m: Media
  /// Episode to continue with.
  @State private var episodeItem: Media?
  @State private var seriesItem: Media?
  @State private var mediaFile: Source?
  @State private var episodeItems: [Media] = []
  @State private var similarItems: [Media] = []
  @State private var selectedSeason: Int?
  @State private var info = false

  /// What is still loading keeps its place with a placeholder.
  @State private var textLoaded = false
  @State private var episodesLoaded = false
  @State private var fileLoaded = false
  @State private var detailLoaded = false

  private struct CachedDetail {
    let fullItem: Media?, episodeItems: [Media], mediaFile: Source?, similarItems: [Media]
  }
  /// Recently opened titles, so they are complete right away next time.
  private static var cachedDetails: [String: CachedDetail] = [:]
  private static var cacheOrder: [String] = []

  @Environment(\.palette) private var f
  @Environment(\.dismiss) private var goBack

  init(_ m: Media) {
    initialItem = m
    _m = State(initialValue: m)
    if m.isEpisode {
      _episodeItem = State(initialValue: m)
      _selectedSeason = State(initialValue: m.season)
    }
    if let g = Self.cachedDetails[m.id] {
      _seriesItem = State(initialValue: g.fullItem)
      _episodeItems = State(initialValue: g.episodeItems)
      _mediaFile = State(initialValue: g.mediaFile)
      _similarItems = State(initialValue: g.similarItems)
      _textLoaded = State(initialValue: true)
      _episodesLoaded = State(initialValue: true)
      _fileLoaded = State(initialValue: true)
    }
  }

  private var isSeriesOrEpisode: Bool { m.type == "Series" || m.type == "Episode" }
  private var isMissing: Bool { m.isSeerr && !m.inLibrary }
  /// The complete title, for episodes the series.
  private var fullItem: Media { seriesItem ?? m }
  private var persons: [Person] { m.people.isEmpty ? fullItem.people : m.people }
  private var trailer: String? { m.trailer ?? fullItem.trailer }

  var body: some View {
    let heroHeight = AppWindow.availableWidth >= 700 ? 440.0 : 330.0
    ScrollPage(topInset: false) {
      HeroImage(url: m.backdrop, fallback: m.image).frame(height: heroHeight).padding(.bottom, -54)
        .overlay(alignment: .top) {
          GlassGroup(heroHeight: true) {
            HStack {
              RoundButton("back", "Zurück", ic: 20, heroHeight: true) { goBack() }
              Spacer()
              if !isMissing { DeviceButton(heroHeight: true) }
            }
          }
          .padding(.horizontal, 14).padding(.top, AppWindow.topInset + 4)
        }
      VStack(alignment: .leading, spacing: 0) {
        head
        actionButtons.padding(.top, 18)
        text.padding(.top, 20)
      }
      .frame(maxWidth: Metrics.narrow, alignment: .leading).padding(EdgeInsets(top: 0, leading: 20, bottom: 26, trailing: 20))
      if isSeriesOrEpisode, !isMissing { if !episodeItems.isEmpty { seasonList } else if !episodesLoaded { EpisodeSkeleton() } }
      if isMissing, !m.seasons.isEmpty {
        RowBox(title: "Staffeln") { ForEach(m.seasons, id: \.number) { s in ListRow("Staffel \(s.number)", value: s.status >= 5 ? "Vorhanden" : s.status >= 2 ? "Angefragt" : "\(s.episodes) Folgen") } }.frame(maxWidth: Metrics.narrow)
      }
      if !persons.isEmpty { castRow }
      if let mediaFile, m.type != "Series" { fileInfo(mediaFile).frame(maxWidth: Metrics.narrow) }
      if !similarItems.isEmpty { MediaRow("Ähnliche Titel") { ForEach(similarItems) { MediaTile(m: $0, w: 200) } } }
    }
    .task {
      if detailLoaded { return }
      detailLoaded = true
      await loadContent()
    }
    .onDisappear(perform: remember)
  }

  // MARK: Parts

  @ViewBuilder
  private var head: some View {
    let x = isSeriesOrEpisode ? episodeItem ?? m : m, markings = markings
    Text(m.title).disp(34, .boldWeight, line: 38, spacing: -0.03, f.ink).accessibilityAddTraits(.isHeader)
    if m.isEpisode { Text(m.subtitle).txt(15, line: 20, f.dim).padding(.top, 2) }
    if !markings.isEmpty || !(fileLoaded || isMissing) {
      FlowLayout(gapWidth: 6) {
        ForEach(markings, id: \.text) { MarkerRow(text: $0.text, star: $0.star) }
        if !fileLoaded, !isMissing {
          Shimmer { Block(w: 54, h: 24, r: 12) }
          Shimmer { Block(w: 58, h: 24, r: 12) }
        }
      }
      .padding(.top, 10)
    }
    Text([isSeriesOrEpisode ? "Serie" : "Film", m.year.map(String.init), x.minutes > 0 ? "\(x.minutes) Min" : nil, m.genres.first ?? fullItem.genres.first].compactMap { $0 }.joined(separator: " · ")).txt(14, line: 19, f.dim, monospacedDigits: true).padding(.top, 8)
    if !isMissing, x.progress > 0 { RemainingTime(m: x).padding(.top, 14) }
  }

  private var actionButtons: some View {
    let x = isSeriesOrEpisode ? episodeItem ?? m : m, z = playbackTarget, dl = downloads.of(x.id), cachedDetails = app.isMarked(fullItem), toggleWatched = fullItem.played
    let allDownloaded = !episodeItems.isEmpty && episodeItems.allSatisfy { ($0.season ?? 0) == 0 || downloads.of($0.id) != nil }
    return GlassGroup {
      VStack(spacing: 0) {
        if isMissing {
          if let s = m.statusLabel, m.seerr != 4, m.requestStatus != 3 {
            PillButton(s, icon: "clock", wide: true) { push(.requestTitles) }
          } else {
            PillButton("Anfragen", icon: "plus", primary: true, wide: true) { showRequestSheet(m) }
          }
          if let d = services.first(where: { $0.key == m.service }) { PillButton("Bei \(d.name) suchen", icon: "search", wide: true) { openService(d) }.padding(.top, 10) }
        } else {
          PillButton([x.progress > 0 ? "Weiterschauen" : "Abspielen", z != "phone" ? targetName(z) : isSeriesOrEpisode && !m.isEpisode ? x.label : nil].compactMap { $0 }.joined(separator: " · "), icon: "play", primary: true, wide: true, enabled: !isSeriesOrEpisode || episodeItem != nil) { startPlayback(x) }
        }
        HStack(alignment: .top, spacing: 0) {
          if !isMissing {
            if m.type == "Series" {
              ActionButton(icon: "install", text: allDownloaded ? "Geladen" : "Laden", on: allDownloaded) { if allDownloaded { openDownloads() } else { showSeriesDownloadSheet(m, episodeItems, episodeItem) } }
            } else {
              ActionButton(icon: "install", text: dl.map { $0.done ? "Geladen" : $0.state == "fehler" ? "Fehler" : "\(Int(($0.progress * 100).rounded())) %" } ?? "Laden", on: dl != nil) { if dl == nil { showDownloadSheet(x) } else { openDownloads() } }
            }
          }
          ActionButton(icon: cachedDetails ? "markon" : "mark", text: "Merken", on: cachedDetails) { transmit { try await app.mark(fullItem, !cachedDetails) } }
          if !isMissing { ActionButton(icon: "check", text: "Gesehen", on: toggleWatched) { transmit { try await setWatched(!toggleWatched) } } }
          if let t = trailer {
            ActionButton(icon: "youtube", text: "Trailer", on: false) { openLink(t) { if !$0 { showToast("Der Trailer lässt sich nicht öffnen") } } }
          } else if !textLoaded, !isMissing {
            Shimmer {
              VStack(spacing: 9) {
                Block(w: 48, h: 48, r: 24)
                Block(w: 40, h: 10, r: 5)
              }
              .padding(.bottom, 2)
            }
            .frame(maxWidth: .infinity)
          }
          if m.isEpisode, let s = m.seriesId { ActionButton(icon: "tv", text: "Serie", on: false) { showDetail(seriesItem ?? emptySeries(s)) } }
        }
        .padding(.top, 18)
      }
    }
  }

  @ViewBuilder
  private var text: some View {
    if let t = m.overview ?? fullItem.overview {
      Text(t).txt(16, line: 24, f.a(0.88)).frame(maxWidth: .infinity, alignment: .leading)
    } else if !textLoaded {
      Shimmer {
        VStack(alignment: .leading, spacing: 10) {
          Block(h: 14)
          Block(h: 14).padding(.trailing, 20)
          Block(h: 14).padding(.trailing, 100)
        }
        .padding(.vertical, 5)
      }
    }
  }

  private var castRow: some View {
    MediaRow("Besetzung") {
      ForEach(persons, id: \.self) { p in
        Pressing(label: p.name, onTap: { push(.searchNow(p.name)) }) {
          VStack(spacing: 8) {
            Avatar(p.name, 64, image: p.image, twoLines: true)
            Text(p.name).txt(13, line: 17, f.dim).lineLimit(2).multilineTextAlignment(.center)
          }
          .frame(width: 84)
        }
      }
    }
  }

  /// Every episode is its own child of the page, so only the visible ones are created.
  @ViewBuilder
  private var seasonList: some View {
    let seasonNumbers = seasonsOf(episodeItems), s = selectedSeason.flatMap { seasonNumbers.contains($0) ? $0 : nil } ?? seasonNumbers[0], l = episodeItems.filter { ($0.season ?? 0) == s }
    DropdownList(options: seasonNumbers.map(seasonTitle), current: seasonNumbers.firstIndex(of: s) ?? 0, leftSide: true, onPick: { selectedSeason = seasonNumbers[$0] }) { isOpen, toggleOpen in
      DropdownPill(text: seasonTitle(s), isOpen: isOpen, chevron: seasonNumbers.count > 1, onTap: { if seasonNumbers.count > 1 { toggleOpen() } })
    }
    .padding(EdgeInsets(top: 0, leading: 20, bottom: 10, trailing: 16))
    ForEach(Array(l.enumerated()), id: \.element.id) { i, e in
      let readyItem = downloads.of(e.id)
      ImageRow(
        image: e.image, title: "\(e.episode ?? i + 1). \(e.name)", sub: [e.minutes > 0 ? "\(e.minutes) Min" : nil, e.progress > 0 ? "noch \(e.restMin) Min" : nil].compactMap { $0 }.joined(separator: " · "), fallback: m.image, rightNow: e.id == episodeItem?.id,
        onTap: { startPlayback(e) }
      ) {
        if e.progress > 0 { ProgressLine(e.progress, tone: .white, baseQuery: .white.opacity(0.32)).cornerInset(.bottom, 8) }
        if e.played { WatchedMark().cornerInset(.topTrailing, 6) }
      } right: {
        RoundButton(readyItem?.done == true ? "check" : "install", readyItem == nil ? "Folge \(e.episode ?? i + 1) laden" : "Geladen", size: 40, on: readyItem != nil) { if readyItem == nil { showDownloadSheet(e) } else { openDownloads() } }
      }
      .padding(EdgeInsets(top: 0, leading: 20, bottom: i == l.count - 1 ? 26 : 0, trailing: 16))
    }
  }

  private func fileInfo(_ s: Source) -> some View {
    var z = [("Video", [s.video, s.width > 0 ? "\(s.width) × \(s.height)" : nil, s.range].compactMap { $0 }.joined(separator: " · "))]
    for (i, t) in s.audio.enumerated() { z.append((i == 0 ? "Ton" : "", t.label)) }
    var already = Set<String>()
    if !s.subs.isEmpty { z.append(("Untertitel", s.subs.map(\.label).filter { already.insert($0).inserted }.joined(separator: ", "))) }
    if s.size > 0 { z.append(("Größe", gigabytes(s.size))) }
    if s.bitrate > 0 { z.append(("Bitrate", String(format: s.bitrate < 10_000_000 ? "%.1f" : "%.0f", Double(s.bitrate) / 1e6).replacingOccurrences(of: ".", with: ",") + " Mbit/s")) }
    if !s.container.isEmpty { z.append(("Container", s.container)) }
    return RowBox {
      VStack(spacing: 0) {
        ListRow("Dateiinfo", onTap: { withAnimation(Motion.smooth(0.42)) { info.toggle() } }) { Ic("chevR", size: 14).foregroundStyle(f.a(0.5)).rotationEffect(.degrees(info ? 90 : 0)) }
        if info {
          VStack(spacing: 0) {
            ForEach(Array(z.enumerated()), id: \.offset) { _, p in
              HStack(alignment: .top, spacing: 16) {
                Text(p.0).txt(14, line: 19, f.dim)
                Text(p.1).txt(14, .mediumWeight, line: 19, f.ink, monospacedDigits: true).multilineTextAlignment(.trailing).frame(maxWidth: .infinity, alignment: .trailing)
              }
              .padding(.horizontal, 18).padding(.vertical, 8)
            }
          }
          .padding(.bottom, 10).transition(.opacity)
        }
      }
      .clipped()
    }
  }

  private var markings: [(text: String, star: Bool)] {
    var l: [(text: String, star: Bool)] = []
    if let r = m.rating, r > 0 { l.append((String(format: "%.1f", r).replacingOccurrences(of: ".", with: ","), true)) }
    if let x = m.fsk { l.append((x, false)) }
    guard let d = mediaFile else { return l }
    if !d.resolution.isEmpty { l.append((d.resolution, false)) }
    if let r = d.range { l.append((r, false)) }
    let i = Downloads.prefAudio(d.audio, d.defaultAudio)
    if let t = d.audio.first(where: { $0.index == i }) ?? d.audio.first {
      if t.label.contains("Atmos") { l.append(("Atmos", false)) } else if t.channels >= 8 { l.append(("7.1", false)) } else if t.channels >= 6 { l.append(("5.1", false)) } else if t.channels == 2 { l.append(("Stereo", false)) }
    }
    return l
  }

  // MARK: Data

  private func emptySeries(_ id: String) -> Media {
    let s = Media(id: id, type: "Series", name: m.title)
    s.image = m.image
    s.backdrop = m.backdrop
    return s
  }

  private func openService(_ s: StreamService) {
    let q = enc(m.name)
    openLink(s.key == "netflix" ? "https://www.netflix.com/search?q=\(q)" : s.key == "prime" ? "https://www.primevideo.com/search?phrase=\(q)" : "https://www.disneyplus.com/de-de/browse/search?q=\(q)")
  }

  private func setWatched(_ enabled: Bool) async throws {
    let t = fullItem
    t.played = enabled
    do { try await app.jf.setPlayed(t.id, enabled) } catch {
      t.played = !enabled
      throw error
    }
    episodeItems.forEach { $0.played = enabled }
    app.watched()
  }

  private func remember() {
    guard !m.isSeerr, textLoaded, episodesLoaded, fileLoaded else { return }
    if Self.cachedDetails.updateValue(CachedDetail(fullItem: seriesItem ?? m, episodeItems: episodeItems, mediaFile: mediaFile, similarItems: similarItems), forKey: initialItem.id) == nil { Self.cacheOrder.append(initialItem.id) }
    if Self.cacheOrder.count > 30 { Self.cachedDetails[Self.cacheOrder.removeFirst()] = nil }
  }

  private func loadContent() async {
    // Data inserted before the page transition ends makes it stutter
    let readyItem = Task { await pause(textLoaded ? 0 : 0.4) }
    defer {
      Task {
        await readyItem.value
        episodesLoaded = true
        fileLoaded = true
        textLoaded = true
      }
    }
    do {
      if m.isSeerr {
        let s = m
        Task {
          let l = (try? await app.seerr.similar(s)) ?? []
          await readyItem.value
          similarItems = app.visible(l)
        }
        if let d = try await app.seerr.detail(m) {
          if d.requestStatus == nil { d.requestStatus = m.requestStatus }
          await readyItem.value
          m = d
        }
        textLoaded = true
        guard !isMissing, let id = m.jellyfinId else { return }
        m = try await app.jf.item(id)
      } else {
        let id = m.isEpisode ? m.seriesId ?? m.id : m.id, isEpisodeRow = m.isEpisode
        Task {
          let l = (try? await app.jf.similar(id)) ?? []
          await readyItem.value
          if !l.isEmpty { similarItems = l }
        }
        Task {
          let x = try? await app.jf.item(id)
          await readyItem.value
          if let x { if isEpisodeRow { seriesItem = x } else { m = x; seriesItem = nil } }
          textLoaded = true
        }
      }
      var x: Media? = m
      if isSeriesOrEpisode {
        let start = m
        async let proceed = start.isEpisode ? start : app.jf.playable(start)
        let l = try await app.jf.episodes(m.isEpisode ? m.seriesId ?? "" : m.id)
        await readyItem.value
        episodeItems = l
        episodesLoaded = true
        let n = try await proceed
        episodeItem = l.first { $0.id == n.id } ?? n
        if selectedSeason == nil { selectedSeason = episodeItem?.season }
        x = episodeItem
      }
      if let x {
        let s = try await downloads.info(x)
        await readyItem.value
        mediaFile = s
      }
    } catch { print("Detail: \(error)") }
  }
}

/// Round button with text below.
private struct ActionButton: View {
  let icon: String, text: String, on: Bool
  let onTap: () -> Void
  @Environment(\.palette) private var f
  var body: some View {
    VStack(spacing: 6) {
      RoundButton(icon, text, size: 48, ic: 21, on: on, onTap: onTap)
      Text(text).txt(12, line: 15, f.dim, monospacedDigits: true).lineLimit(1).fixedSize().accessibilityHidden(true).onTapGesture(perform: onTap)
    }
    .frame(maxWidth: .infinity)
  }
}

/// Season button and three episodes while the episodes load.
private struct EpisodeSkeleton: View {
  var body: some View {
    Shimmer {
      VStack(alignment: .leading, spacing: 0) {
        Block(w: 128, h: 48, r: 24).padding(.bottom, 10)
        ForEach([150.0, 120, 170], id: \.self) { b in
          HStack(spacing: 14) {
            Block(w: 112, h: 63, r: 12)
            VStack(alignment: .leading, spacing: 9) {
              Block(w: b, h: 14)
              Block(w: 60, h: 11, r: 5)
            }
            Spacer(minLength: 0)
            Block(w: 40, h: 40, r: 20).padding(.trailing, 4)
          }
          .frame(height: 76)
        }
      }
    }
    .padding(EdgeInsets(top: 0, leading: 20, bottom: 26, trailing: 16))
  }
}

/// Places parts next to each other and wraps to the next line.
nonisolated struct FlowLayout: Layout {
  var gapWidth = 6.0
  private func placements(_ availableWidth: Double, _ s: Subviews) -> (placements: [CGPoint], pointSize: CGSize) {
    var x = 0.0, y = 0.0, h = 0.0, w = 0.0, l: [CGPoint] = []
    for v in s {
      let g = v.sizeThatFits(.unspecified)
      if x > 0, x + g.width > availableWidth {
        x = 0
        y += h + gapWidth
        h = 0
      }
      l.append(CGPoint(x: x, y: y))
      x += g.width + gapWidth
      h = max(h, g.height)
      w = max(w, x - gapWidth)
    }
    return (l, CGSize(width: w, height: y + h))
  }
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { placements(proposal.width ?? .infinity, subviews).pointSize }
  func placeSubviews(in r: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    for (v, o) in zip(subviews, placements(r.width, subviews).placements) { v.place(at: CGPoint(x: r.minX + o.x, y: r.minY + o.y), proposal: .unspecified) }
  }
}
