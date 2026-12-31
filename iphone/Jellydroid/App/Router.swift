import SwiftUI

/// Subpages that are pushed onto the stack of a tab.
enum Destination: Hashable {
  case detail(Media), collection(Media), searchNow(String), requestTitles
  case settingsList, accounts, playbackSection, downloads, newsNotifier, licenses, signInAction(String)
  case tvSettingsView, update, featureList
}

/// Full screen above everything.
enum FullScreen: Hashable { case player, nowPlaying, pairTv }

struct BottomSheet: Identifiable {
  let id = UUID()
  let contentView: AnyView
  var onDismissed: (() -> Void)?
}

let router = Router()

/// Where the app currently is. Tabs: 0 home, 1 discover, 2 library, 3 TV.
@Observable
final class Router {
  var tabIndex = 0
  var stackPaths: [[Destination]] = [[], [], [], []]
  var librarySection = 0
  var sheetItem: BottomSheet? { didSet { if oldValue?.id != sheetItem?.id { oldValue?.onDismissed?() } } }
  private(set) var fullScreen: FullScreen?

  struct ScrollRequest: Equatable {
    let tabIndex: Int
    let serial = UUID()
  }
  private(set) var scrollToTop: ScrollRequest?

  @ObservationIgnored private var lightClockIds = Set<UUID>()
  var lightStatusBar: Bool { !lightClockIds.isEmpty }
  func setClockStyle(_ id: UUID, lightMode: Bool) {
    if lightMode { lightClockIds.insert(id) } else { lightClockIds.remove(id) }
    AppWindow.rootController?.rebuild()
  }

  func tabTapped(_ i: Int) {
    if tabIndex == i, stackPaths[i].isEmpty {
      scrollToTop = ScrollRequest(tabIndex: i)
      return
    }
    stackPaths[i] = []
    tabIndex = i
  }

  func present(_ v: FullScreen?) {
    guard v != fullScreen else { return }
    setOrientation(isLandscape: v == .player)
    withAnimation(v == nil ? Motion.fadeOut : Motion.smooth(0.32)) { fullScreen = v }
    AppWindow.rootController?.rebuild()
  }
}

func push(_ z: Destination) {
  router.sheetItem = nil
  router.stackPaths[router.tabIndex].append(z)
}
func showDetail(_ m: Media) { push(.detail(m)) }

/// Switching tabs returns to the first page of that tab.
func selectTab(_ i: Int) {
  router.sheetItem = nil
  router.present(nil)
  router.stackPaths[i] = []
  router.tabIndex = i
}

func openDownloads() {
  router.librarySection = 4
  selectTab(2)
}

/// Opens a bottom sheet.
func showSheet(onDismissed: (() -> Void)? = nil, @ViewBuilder _ contentView: () -> some View) { router.sheetItem = BottomSheet(contentView: AnyView(contentView()), onDismissed: onDismissed) }

/// Confirmation with a primary button and "Abbrechen".
func showConfirmSheet(_ title: String, _ confirmLabel: String, icon: String, cancelLabel: String, performAction: @escaping () -> Void) {
  showSheet {
    SheetFrame(title) {
      VStack(spacing: 10) {
        PillButton(confirmLabel, icon: icon, primary: true, wide: true) {
          router.sheetItem = nil
          performAction()
        }
        PillButton(cancelLabel, wide: true) { router.sheetItem = nil }
      }
    }
  }
}

/// The app is portrait, the player landscape.
func setOrientation(isLandscape: Bool) {
  AppDelegate.supportedOrientation = isLandscape ? .landscape : .portrait
  guard let s = AppWindow.activeScene else { return }
  s.requestGeometryUpdate(.iOS(interfaceOrientations: AppDelegate.supportedOrientation)) { _ in }
  s.windows.forEach { $0.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations() }
}

/// Shows remote control errors as a short toast.
func transmit(_ f: @escaping () async throws -> Void) {
  Task { do { try await f() } catch { showToast(AppModel.failureText(error)) } }
}

func openLink(_ addressText: String, _ afterwards: ((Bool) -> Void)? = nil) {
  guard let u = URL(string: addressText) else {
    afterwards?(false)
    return
  }
  UIApplication.shared.open(u) { afterwards?($0) }
}
