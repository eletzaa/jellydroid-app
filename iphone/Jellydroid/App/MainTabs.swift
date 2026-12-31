import SwiftUI

/// Tabs, tab bar and mini player.
struct MainTabs: View {
  @Environment(\.palette) private var f
  @State private var isKeyboardVisible = false
  private static let t = [("Start", "house"), ("Entdecken", "compass"), ("Mediathek", "lib"), ("Fernseher", "remote")]

  var body: some View {
    TabView(selection: Binding { router.tabIndex } set: { router.lastTap($0) }) {
      ForEach(Array(Self.t.enumerated()), id: \.offset) { i, t in
        Tab(value: i) {
          NavigationStack(path: Binding { router.stackPaths[i] } set: { router.stackPaths[i] = $0 }) {
            Group {
              switch i {
              case 0: HomePage()
              case 1: DiscoverPage()
              case 2: LibraryPage()
              default: TvPage()
              }
            }
            .navigationDestination(for: Destination.self) { destinationView($0) }
          }
          .environment(\.tabNumber, i)
        } label: {
          Label { Text(t.0) } icon: { Image(uiImage: Ic.picture(t.1, 25)) }
        }
      }
    }
    .tint(f.ink)
    .overlay(alignment: .bottom) { if !isKeyboardVisible { Mini().padding(.bottom, 57).ignoresSafeArea(.keyboard) } }
    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in isKeyboardVisible = true }
    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in isKeyboardVisible = false }
  }

  @ViewBuilder
  private func destinationView(_ z: Destination) -> some View {
    switch z {
    case .detail(let m): DetailPage(m)
    case .collection(let m): CollectionPage(m: m)
    case .searchNow(let q): SearchPage(q: q)
    case .requestTitles: RequestsPage()
    case .settingsList: SettingsPage()
    case .accounts: AccountsPage()
    case .playbackSection: PlaybackSettingsPage()
    case .downloads: DownloadSettings()
    case .newsNotifier: NotificationsPage()
    case .licenses: LicensesPage()
    case .signInAction(let n): SignInPage(accountName: n)
    case .tvSettingsView: TvSettings()
    case .update: UpdatePage()
    case .featureList: FeaturesPage()
    }
  }
}

/// Shows what is playing on the TV, over AirPlay or on a Chromecast.
struct Mini: View {
  @Environment(\.palette) private var f

  var body: some View {
    let s = RemotePlayback.rightNow()
    ZStack {
      if let s { buildLayout(s).transition(.opacity.combined(with: .move(edge: .bottom))) }
    }
    .animation(Motion.smooth(0.4), value: s != nil)
  }

  private func buildLayout(_ s: RemotePlayback) -> some View {
    HStack(spacing: 0) {
      Pressing(label: "Wiedergabe auf \(s.deviceName)", onTap: { router.present(.nowPlaying) }) {
        HStack(spacing: 12) {
          RemoteImage(s.image).frame(width: 44, height: 44).clipShape(Circle())
          VStack(alignment: .leading, spacing: 0) {
            Text(s.title).disp(15, line: 19, f.ink).lineLimit(1)
            SecondsTicker {
              Text([s.deviceName, s.dur > 0 ? "noch \(Int(((s.dur - s.pos) / 60).rounded(.up))) Min" : nil].compactMap { $0 }.joined(separator: " · ")).txt(13, line: 18, f.ink, monospacedDigits: true).lineLimit(1)
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      if s.tv { RoundButton("remote", "Fernbedienung", ic: 20, plain: true) { selectTab(3) } }
      RoundButton(s.playing ? "pause" : "play", s.playing ? "Pause" : "Abspielen", ic: 20, plain: true) { s.toggle() }
    }
    .padding(EdgeInsets(top: 5, leading: 7, bottom: 5, trailing: 5)).frame(height: 60)
    .overlay(alignment: .bottom) { SecondsTicker { ProgressLine(s.dur > 0 ? s.pos / s.dur : 0, tone: f.a(0.7), baseQuery: .clear, h: 2) }.padding(.horizontal, 30) }
    .glassSurface(30, darkGlass: f.dark, mediaKind: .bottomBar)
    .frame(maxWidth: 480).padding(.horizontal, 16)
  }
}
