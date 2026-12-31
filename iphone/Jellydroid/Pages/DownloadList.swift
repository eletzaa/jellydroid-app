import SwiftUI

struct DownloadList: View {
  var completedOnly = false
  @Environment(\.palette) private var f

  var body: some View {
    let l = downloads.list.filter { !completedOnly || $0.done }
    if !completedOnly { StorageBar().padding(EdgeInsets(top: 0, leading: 20, bottom: 14, trailing: 20)) }
    if l.isEmpty { EmptyState("install", "Noch keine Downloads") { if !completedOnly { PillButton("Zur Mediathek", icon: "lib", primary: true) { router.librarySection = 0 } } } }
    ForEach(l) { d in rowFor(d).padding(EdgeInsets(top: 0, leading: 20, bottom: 4, trailing: 16)) }
  }

  private func rowFor(_ d: Download) -> some View {
    let isPausedOrFailed = d.state == "pause" || d.state == "fehler"
    return ImageRow(image: downloads.poster(d) ?? d.media.image, title: d.media.title, sub: [d.media.isEpisode ? d.media.subtitle : Preferences.downloadOptions[d.quality], statusText(d)].joined(separator: " · "), onTap: { if d.done { startPlayback(d.media, destinationId: "phone") } else { toggleDownload(d) } }) {
      if d.media.played { WatchedMark().cornerInset(.topTrailing, 6) }
      if d.done, d.media.progress > 0 { ProgressLine(d.media.progress, tone: .white, baseQuery: .white.opacity(0.32)).cornerInset(.bottom, 8) }
    } belowContent: {
      if !d.done { ProgressLine(d.progress, tone: Palette.ok, baseQuery: f.a(0.16)).padding(.top, 7) }
    } right: {
      if d.done {
        RoundButton("trash", "Löschen", size: 40) { deleteItem(d) }
      } else {
        RoundButton(isPausedOrFailed ? "install" : "pause", d.state == "pause" ? "Fortsetzen" : d.state == "fehler" ? "Erneut versuchen" : "Anhalten", size: 40, onTap: { toggleDownload(d) }, onLong: { deleteItem(d) })
      }
    }
  }

  private func statusText(_ d: Download) -> String {
    switch d.state {
    case "fertig": gigabytes(d.size)
    case "fehler": "Fehler, tippen für neuen Versuch"
    case "pause": "Angehalten"
    case "warten": app.prefs.b("dlw") && !app.wifi ? "Wartet auf WLAN" : "Wartet"
    default: "\(gigabytes(d.got)) von \(gigabytes(d.size))"
    }
  }

  private func toggleDownload(_ d: Download) { transmit { try await downloads.toggle(d) } }

  private func deleteItem(_ d: Download) {
    showConfirmSheet(d.media.title, "Download löschen", icon: "trash", cancelLabel: "Behalten") {
      downloads.remove(d)
      showToast("„\(d.media.title)“ gelöscht")
    }
  }
}

/// Used storage: Jellydroid, other, free.
struct StorageBar: View {
  @Environment(\.palette) private var f

  var body: some View {
    let t = max(1, downloads.total), u = downloads.used, isOriginal = downloads.free, remaining = min(t, max(0, t - isOriginal - u))
    VStack(alignment: .leading, spacing: 10) {
      GeometryReader { g in
        let w = g.size.width, a = min(w, max(6, w * Double(u) / Double(t))), b = min(max(0, w - 9 - a), max(0, (w - 9) * Double(remaining) / Double(t)))
        HStack(spacing: 3) {
          Palette.ok.frame(width: a)
          f.a(0.35).frame(width: b)
        }
      }
      .frame(height: 10).background(f.a(0.12)).clipShape(RoundedRectangle(cornerRadius: 5))
      HStack(spacing: 10) {
        dotView(Palette.ok, "Jellydroid \(gigabytes(u))")
        Spacer(minLength: 0)
        dotView(f.a(0.35), "Anderes \(gigabytes(remaining))")
        Spacer(minLength: 0)
        dotView(nil, "Frei \(gigabytes(isOriginal))")
      }
    }
    .padding(.horizontal, 18).padding(.vertical, 16).background(f.a(0.07), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
  }

  private func dotView(_ c: Color?, _ s: String) -> some View {
    HStack(spacing: 6) {
      if let c { Circle().fill(c).frame(width: 8, height: 8) }
      Text(s).txt(12, line: 16, f.dim, monospacedDigits: true).lineLimit(1).minimumScaleFactor(0.8)
    }
  }
}
