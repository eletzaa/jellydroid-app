import SwiftUI

struct ProfileButton: View {
  var body: some View {
    Pressing(label: "Profil und Einstellungen", scale: 1.1, onTap: { push(.settingsList) }) {
      Avatar(app.jf.userName, 44, image: app.jf.loggedIn ? app.jf.profileImage(app.jf.userId) : nil).frame(width: Metrics.tapTarget, height: Metrics.tapTarget)
    }
  }
}

struct HomePage: View {
  @Environment(\.palette) private var f

  var body: some View {
    let cw = app.visible(app.resume), next = app.visible(app.next), newItems = app.visible(app.latest)
    if app.offline {
      ScrollPage {
        PageHeader("Start") { ProfileButton() }
        NoticeBox(text: "Keine Verbindung. Downloads sind verfügbar.")
        DownloadList(completedOnly: true)
      }
    } else if app.jfOk == false, newItems.isEmpty {
      ScrollPage(onRefresh: { await app.home(force: true) }) {
        PageHeader("Start") { ProfileButton() }
        EmptyState("plug", app.jf.loggedIn ? "Jellyfin ist nicht erreichbar" : "Nicht bei Jellyfin angemeldet") {
          if app.jf.loggedIn { PillButton("Erneut verbinden", icon: "reset", primary: true, busy: app.loadingHome) { Task { await app.refresh(force: true) } } }
          PillButton(app.jf.loggedIn ? "Adresse prüfen" : "Anmelden", icon: "gear") { push(.accounts) }
        }
      }
    } else if let h = cw.first ?? next.first ?? newItems.first {
      contentView(h, Array(cw.dropFirst()), next.filter { $0.id != h.id }, newItems)
    } else {
      ScrollPage(onRefresh: { await app.home(force: true) }) {
        PageHeader("Start") {
          DeviceButton()
          ProfileButton()
        }
        if app.jfOk == nil || app.loadingHome { LoadingView(topInset: 180) } else { EmptyState("lib", "Die Mediathek ist leer") }
      }
    }
  }

  private func contentView(_ h: Media, _ remaining: [Media], _ episodeItems: [Media], _ newItems: [Media]) -> some View {
    ScrollPage(topInset: false, onRefresh: { await app.home(force: true) }) {
      ZStack(alignment: .bottomLeading) {
        Pressing(label: h.title, scale: 1, onTap: { showDetail(h) }) { HeroImage(url: h.backdrop, fallback: h.image).frame(height: 500) }
        VStack(alignment: .leading, spacing: 0) {
          Text(h.title).disp(38, .boldWeight, line: 42, spacing: -0.03, f.ink).lineLimit(2).minimumScaleFactor(0.7).allowsHitTesting(false)
          if !h.subtitle.isEmpty { Text(h.subtitle).txt(15, line: 20, f.dim).lineLimit(1).padding(.top, 2).allowsHitTesting(false) }
          if h.progress > 0 { RemainingTime(m: h).padding(.top, 14) }
          GlassGroup(gapWidth: 10) {
            HStack(spacing: 10) {
              PillButton(h.progress > 0 ? "Weiterschauen" : "Abspielen", icon: "play", primary: true, wide: true) { startPlayback(h) }
              RoundButton("info", "Details", size: 48) { showDetail(h) }
            }
          }
          .padding(.top, 16)
        }
        .frame(maxWidth: Metrics.narrow, alignment: .leading).padding(EdgeInsets(top: 0, leading: 20, bottom: 4, trailing: 20))
      }
      .frame(height: 500)
      .overlay(alignment: .topTrailing) {
        GlassGroup(gapWidth: 8, picture: true) {
          HStack(spacing: 4) {
            DeviceButton(picture: true)
            ProfileButton()
          }
        }
        .padding(.trailing, 14).padding(.top, AppWindow.topInset + 6)
      }
      .padding(.bottom, 26)
      UpdateNotice()
      if !remaining.isEmpty { MediaRow("Weiterschauen") { ForEach(remaining) { MediaTile(m: $0, w: 236, progressValue: true, playsOnTap: true) } } }
      if !episodeItems.isEmpty { MediaRow("Nächste Folgen") { ForEach(episodeItems) { MediaTile(m: $0, w: 200, playsOnTap: true) } } }
      if tv.connected { AppRow() }
      if !newItems.isEmpty {
        MediaRow("Neu in der Mediathek", onTap: {
          router.librarySection = 0
          app.prefs.set("sort", 1)
          selectTab(2)
        }) { ForEach(newItems) { MediaTile(m: $0, w: 200) } }
      }
    }
  }
}

struct NoticeBox: View {
  let text: String
  @Environment(\.palette) private var f
  var body: some View {
    HStack(spacing: 12) {
      Ic("info", size: 20)
      Text(text).txt(15, line: 20).frame(maxWidth: .infinity, alignment: .leading)
    }
    .foregroundStyle(f.ink).padding(.horizontal, 16).padding(.vertical, 14).background(f.a(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous)).padding(EdgeInsets(top: 0, leading: 20, bottom: 18, trailing: 20))
  }
}
