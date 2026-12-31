import SwiftUI

struct SettingsPage: View {
  private static let designs = ["SYS", "DARK", "LIGHT"]
  @Environment(\.palette) private var f

  var body: some View {
    let enabled = ["pReq", "pEp", "pDl"].count { app.prefs.b($0) }
    ScrollPage(narrow: true) {
      SubpageHeader("Einstellungen")
      Pressing(scale: 0.985, onTap: { showSheet { Profile() } }) {
        HStack(spacing: 16) {
          Avatar(app.jf.userName, 64, image: app.jf.loggedIn ? app.jf.profileImage(app.jf.userId) : nil)
          VStack(alignment: .leading, spacing: 0) {
            Text(app.jf.loggedIn ? app.jf.userName : "Nicht angemeldet").disp(20, line: 26, f.ink)
            Text("Jellyfin-Profil").txt(13, line: 18, f.dim)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          Ic("chevR", size: 14).foregroundStyle(f.a(0.5))
        }
        .padding(EdgeInsets(top: 0, leading: 20, bottom: 26, trailing: 20))
      }
      RowBox(title: "Design") { ChipBox(names: ["System", "Dunkel", "Hell"], cur: Self.designs.firstIndex(of: app.prefs.design) ?? 0) { app.prefs.set("design", Self.designs[$0]) } }
      RowBox(title: "Konten") {
        ListRow("Jellyfin", icon: "play", onTap: { push(.accounts) }) { PairedSession(ok: app.jf.loggedIn && app.jfOk != false) }
        ListRow("Seerr", icon: "plus", onTap: { push(.accounts) }) { PairedSession(ok: app.seerr.loggedIn && app.srOk != false) }
      }
      RowBox(title: "App") {
        ListRow("Wiedergabe", icon: "sliders", onTap: { push(.playbackSection) })
        ListRow("Downloads", value: Preferences.downloadOptions[app.prefs.i("dlq")], icon: "install", onTap: { push(.downloads) })
        ListRow("Mitteilungen", value: "\(enabled) an", icon: "bell", onTap: { push(.newsNotifier) })
        if !app.hidden.isEmpty { ListRow("Ausgeblendete Titel", value: "\(app.hidden.count)", icon: "eyeoff", onTap: hiddenTitles) }
      }
      RowBox(title: "Fernseher") {
        if tv.paired { ListRow(tv.name, value: tv.connected ? (tv.on ? "An" : "Aus") : "Nicht erreichbar", icon: "tv", onTap: { push(.tvSettingsView) }) }
        ListRow(tv.paired ? "Anderen Fernseher verbinden" : "Fernseher hinzufügen", icon: "plus", onTap: { router.present(.pairTv) })
      }
      RowBox(title: "Info") {
        ListRow("Version", value: appVersion)
        ListRow("Quellcode", onTap: { openLink("https://github.com/eletzaa/jellydroidtv") })
        ListRow("Lizenzen", onTap: { push(.licenses) })
      }
    }
  }

  private func hiddenTitles() {
    showSheet {
      SheetFrame("Ausgeblendete Titel") {
        PillButton("Wieder anzeigen", icon: "reset", primary: true, wide: true) {
          app.unhideAll()
          router.sheetItem = nil
        }
      }
    }
  }
}

struct Profile: View {
  @State private var allOf: [(id: String, name: String)] = []
  @Environment(\.palette) private var f

  private var l: [(id: String, name: String)] {
    guard let id = app.jf.userId, app.jf.loggedIn, !allOf.contains(where: { $0.id == id }) else { return allOf }
    return [(id, app.jf.userName)] + allOf
  }

  var body: some View {
    SheetFrame("Profil") {
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 14, alignment: .top)], spacing: 16) {
        ForEach(l, id: \.id) { u in
          let isCurrent = u.id == app.jf.userId
          Pressing(label: u.name, picked: isCurrent, onTap: { if isCurrent { router.sheetItem = nil } else { push(.signInAction(u.name)) } }) {
            VStack(spacing: 8) {
              Avatar(u.name, 64, image: app.jf.profileImage(u.id)).padding(6).overlay { Circle().strokeBorder(isCurrent ? Palette.ok : .clear, lineWidth: 3) }
              Text(u.name).txt(13, line: 18, f.ink).lineLimit(1)
            }
          }
        }
      }
      .padding(.vertical, 12)
      PillButton("Mit anderem Profil anmelden", icon: "plus", wide: true) { push(.signInAction("")) }
    }
    .task { allOf = (try? await app.jf.publicUsers()) ?? [] }
  }
}

struct AccountsPage: View {
  @State private var jf = app.jf.url
  @State private var sr = app.seerr.url
  @State private var isChecking = false

  var body: some View {
    let j = jf.trimmingCharacters(in: .whitespaces), s = sr.trimmingCharacters(in: .whitespaces), edgeInset = EdgeInsets(top: 0, leading: 20, bottom: 14, trailing: 20)
    ScrollPage(narrow: true) {
      SubpageHeader("Konten")
      PanelField(label: "Jellyfin", text: $jf, hint: "https://", addressText: true, onDone: { Task { await persist(true) } }).padding(edgeInset)
      RowBox {
        ListRow("Angemeldet als", value: app.jf.loggedIn ? app.jf.userName : "Niemand", onTap: { if app.jf.loggedIn { showSheet { Profile() } } else { push(.signInAction("")) } })
        ListRow("Verbindung", onTap: { Task { await app.home(force: true) } }) { PairedSession(ok: app.jf.loggedIn && app.jfOk != false) }
      }
      if j != app.jf.url { PillButton("Adresse speichern", icon: "check", primary: true, busy: isChecking) { Task { await persist(true) } }.frame(maxWidth: .infinity).padding(.bottom, 26) }
      PanelField(label: "Seerr", text: $sr, hint: "https://", addressText: true, onDone: { Task { await persist(false) } }).padding(edgeInset)
      RowBox { ListRow("Verbindung", onTap: { Task { await app.discover(force: true) } }) { PairedSession(ok: app.seerr.loggedIn && app.srOk != false) } }
      if s != app.seerr.url || (!app.seerr.loggedIn && !s.isEmpty) {
        PillButton(s == app.seerr.url ? "Bei Seerr anmelden" : "Adresse speichern", icon: "check", primary: true, busy: isChecking) { Task { await persist(false) } }.frame(maxWidth: .infinity).padding(.bottom, 26)
      }
      PillButton("Abmelden", icon: "close") {
        showSheet {
          SheetFrame("Abmelden") {
            VStack(spacing: 10) {
              PillButton("Abmelden", icon: "close", primary: true, wide: true) { signOut(false) }
              if !downloads.list.isEmpty { PillButton("Abmelden und Downloads löschen", icon: "trash", wide: true) { signOut(true) } }
            }
          }
        }
      }
      .frame(maxWidth: .infinity)
    }
  }

  private func signOut(_ deleteDownloads: Bool) {
    router.sheetItem = nil
    Task {
      if play.active { await play.stop() }
      if deleteDownloads { downloads.removeAll() }
      await app.logout()
    }
  }

  private func persist(_ jellyfin: Bool) async {
    isChecking = true
    defer {
      isChecking = false
      Task { await app.refresh(force: true) }
    }
    do {
      if jellyfin {
        try await app.jf.probe(jf)
        jf = app.jf.url
        if !app.jf.loggedIn { return push(.signInAction("")) }
      } else if sr.trimmingCharacters(in: .whitespaces).isEmpty {
        app.seerr.logout()
      } else {
        try await app.seerr.probe(sr)
        sr = app.seerr.url
        if !app.seerr.loggedIn { try await signInToSeerr() }
      }
      showToast("Gespeichert")
    } catch is UnexpectedServer {
      showToast(jellyfin ? "Unter der Adresse antwortet kein Jellyfin" : "Unter der Adresse antwortet kein Seerr")
    } catch { showToast(AppModel.failureText(error)) }
  }
}

private func optionList(_ k: String, _ t: String, _ o: [String]) -> Dropdown { Dropdown(t, o, app.prefs.i(k)) { app.prefs.set(k, $0) } }
private func toggleSetting(_ k: String, _ t: String) -> ToggleRow { ToggleRow(t, app.prefs.b(k)) { app.prefs.set(k, $0) } }

struct PlaybackSettingsPage: View {
  var body: some View {
    ScrollPage(narrow: true) {
      SubpageHeader("Wiedergabe")
      RowBox(title: "Qualität") {
        optionList("wifi", "Im WLAN", Preferences.qualityOptions)
        optionList("cell", "Mobilfunk", Preferences.qualityOptions)
        optionList("castq", "Beim Übertragen", Preferences.qualityOptions)
      }
      RowBox(title: "Sprache") {
        optionList("lang", "Ton", Preferences.audioOptions)
        optionList("sub", "Untertitel", Preferences.subtitleOptions)
      }
      RowBox(title: "Ablauf") {
        toggleSetting("next", "Nächste Folge automatisch")
        toggleSetting("intro", "Intro automatisch überspringen")
        toggleSetting("pip", "Bild in Bild")
      }
    }
  }
}

struct DownloadSettings: View {
  @Environment(\.palette) private var f
  var body: some View {
    ScrollPage(narrow: true) {
      SubpageHeader("Downloads")
      RowBox {
        optionList("dlq", "Qualität", Preferences.downloadOptions)
        toggleSetting("dlw", "Nur im WLAN laden")
      }
      RowBox(title: "Serien") {
        toggleSetting("auto", "Nächste 3 Folgen automatisch laden")
        toggleSetting("del", "Gesehene Folgen löschen")
      }
      Text("Speicher").disp(17, line: 22, f.ink).padding(EdgeInsets(top: 0, leading: 20, bottom: 10, trailing: 20))
      StorageBar().padding(EdgeInsets(top: 0, leading: 20, bottom: 26, trailing: 20))
    }
  }
}

/// Switches for notifications. Turning one on makes the system ask for permission.
struct NotificationSettings: View {
  var allOf = true

  var body: some View {
    RowBox(pad: EdgeInsets(top: 0, leading: allOf ? Metrics.edgeInset : 0, bottom: 0, trailing: allOf ? Metrics.edgeInset : 0)) {
      toggleControl("pReq", "Anfrage ist verfügbar", "check")
      toggleControl("pEp", "Neue Folge einer Serie", "play")
      if allOf { toggleControl("pDl", "Download fertig", "install") }
    }
  }

  private func toggleControl(_ k: String, _ t: String, _ icon: String) -> some View {
    ToggleRow(t, app.prefs.b(k), icon: icon) { v in
      Task {
        if v, !(await Notify.ask()) { return showToast("Mitteilungen sind in den Einstellungen des Handys gesperrt") }
        app.prefs.set(k, v)
        Notify.schedule()
      }
    }
  }
}

struct NotificationsPage: View {
  var body: some View {
    ScrollPage(narrow: true) {
      SubpageHeader("Mitteilungen")
      NotificationSettings()
    }
  }
}

struct LicensesPage: View {
  @Environment(\.palette) private var f
  var body: some View {
    ScrollPage(narrow: true) {
      SubpageHeader("Lizenzen")
      RowBox { ListRow("Jellydroid", value: "GPL-3.0") }
      RowBox {
        ListRow("Inter", onTap: {
          let t = Bundle.main.url(forResource: "OFL", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
          showSheet { SheetFrame("Inter") { Text(t).txt(13, line: 18, f.dim).frame(maxWidth: .infinity, alignment: .leading) } }
        })
      }
    }
  }
}
