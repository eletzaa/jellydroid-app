import SwiftUI
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
  /// Allowed orientations: portrait, landscape in the player.
  static var supportedOrientation: UIInterfaceOrientationMask = .portrait

  func application(_ a: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    #if DEBUG
      DemoMode.configure()
    #endif
    Store.start()
    app.start()
    downloads.start()
    play.start()
    tv.onStateChange = {
      update.tvChanged()
      tvApps.tvChanged()
    }
    play.onRestore = { router.present(.player) }
    play.onRoute = { n in Task { await airplayPicked(n) } }
    play.onPipEnd = {
      // Picture in picture closed without returning to the app
      Task {
        await pause(0.6)
        if router.fullScreen != .player, !play.pip, !play.far, play.active { await play.stop() }
      }
    }
    Notify.onOpen = { p in Task { await openNotification(p) } }
    Notify.start()
    return true
  }

  func application(_ a: UIApplication, supportedInterfaceOrientationsFor w: UIWindow?) -> UIInterfaceOrientationMask { Self.supportedOrientation }

  func application(_ a: UIApplication, handleEventsForBackgroundURLSession id: String, completionHandler: @escaping () -> Void) { Downloader.reportFinished = completionHandler }

  func application(_ a: UIApplication, configurationForConnecting s: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
    let c = UISceneConfiguration(name: nil, sessionRole: s.role)
    c.delegateClass = SceneDelegate.self
    return c
  }
}

/// Opens the title from a notification.
private func openNotification(_ p: String) async {
  do {
    if p.hasPrefix("jf:") {
      let m = try await app.jf.item(String(p.dropFirst(3)))
      selectTab(0)
      showDetail(m)
    } else if p.hasPrefix("seerr-"), let m = try await app.seerr.myRequests(limit: 40).first(where: { $0.id == p }) {
      selectTab(1)
      showDetail(m)
    }
  } catch { showToast(AppModel.failureText(error)) }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?

  func scene(_ s: UIScene, willConnectTo captureSession: UISceneSession, options: UIScene.ConnectionOptions) {
    guard let s = s as? UIWindowScene else { return }
    let w = UIWindow(windowScene: s)
    w.rootViewController = RootController(rootView: RootView())
    w.backgroundColor = UIColor(Palette.night.bg)
    w.makeKeyAndVisible()
    window = w
    link(options.urlContexts)
  }

  func scene(_ s: UIScene, openURLContexts l: Set<UIOpenURLContext>) { link(l) }

  /// The QR code on the TV can also be opened with the iPhone camera.
  private func link(_ l: Set<UIOpenURLContext>) { if let p = l.lazy.compactMap({ PairLink.parse($0.url.absoluteString) }).first { Task { await pairUsing(p) } } }

  func sceneWillEnterForeground(_ s: UIScene) {
    #if DEBUG
      if DemoMode.isActive { return DemoMode.start() }
    #endif
    tv.resume()
    update.resume()
    cast.resume()
    Task {
      if app.ready { await app.refresh() }
      await downloads.sync()
    }
  }

  func sceneDidEnterBackground(_ s: UIScene) {
    tv.pause()
    update.pause()
    cast.finder.stop()
    Notify.schedule()
  }
}

/// Hosts the interface and controls the status bar and home indicator.
final class RootController: UIHostingController<RootView> {
  func rebuild() {
    setNeedsStatusBarAppearanceUpdate()
    setNeedsUpdateOfHomeIndicatorAutoHidden()
  }

  /// The player, the now playing page and the first setup page are always dark.
  private var darkGlass: Bool { router.fullScreen == .player || router.fullScreen == .nowPlaying || (router.fullScreen == nil && router.lightStatusBar) || (!app.ready && (SetupFlow.pendingFlow?.k ?? 0) == 0) }
  override var preferredStatusBarStyle: UIStatusBarStyle { darkGlass ? .lightContent : traitCollection.userInterfaceStyle == .dark ? .lightContent : .darkContent }
  override var childForStatusBarStyle: UIViewController? { nil }
  override var childForStatusBarHidden: UIViewController? { nil }
  override var childForHomeIndicatorAutoHidden: UIViewController? { nil }
  override var prefersStatusBarHidden: Bool { router.fullScreen == .player }
  override var prefersHomeIndicatorAutoHidden: Bool { router.fullScreen == .player }
}

struct RootView: View {
  @Environment(\.colorScheme) private var system

  var body: some View {
    let d = app.prefs.design, f = d == "LIGHT" || (d == "SYS" && system == .light) ? Palette.tag : .night
    ZStack {
      Group { if app.ready { MainTabs() } else { SetupPage() } }.accessibilityHidden(router.fullScreen != nil)
      if let v = router.fullScreen {
        Group {
          switch v {
          case .player: PlayerPage()
          case .nowPlaying: NowPlayingPage()
          case .pairing: SetupPage(tvOnly: true)
          }
        }
        .transition(Motion.reducedMotion ? .opacity : .opacity.combined(with: .offset(y: 40))).zIndex(1)
      }
    }
    .design(f)
    // Large text up to 130 %, beyond that buttons and bars would break
    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    .sheet(item: Binding { router.sheetItem } set: { router.sheetItem = $0 }) { b in b.contentView.design(f).dynamicTypeSize(...DynamicTypeSize.xxLarge) }
    .environment(\.locale, Locale(identifier: "de"))
    .onChange(of: d, initial: true) { _, d in
      AppWindow.activeScene?.windows.forEach { $0.overrideUserInterfaceStyle = d == "LIGHT" ? .light : d == "DARK" ? .dark : .unspecified }
      AppWindow.rootController?.rebuild()
    }
    .onChange(of: system) { AppWindow.rootController?.rebuild() }
  }
}

/// Without the iOS navigation bar the swipe back from the edge turns itself off, this keeps it on.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
  override open func viewDidLoad() {
    super.viewDidLoad()
    interactivePopGestureRecognizer?.delegate = self
    if #available(iOS 26.0, *) { interactiveContentPopGestureRecognizer?.delegate = self }
    interactivePopGestureRecognizer?.addTarget(self, action: #selector(traceState))
    if #available(iOS 26.0, *) { interactiveContentPopGestureRecognizer?.addTarget(self, action: #selector(traceState)) }
  }
  @objc func traceState(_ g: UIGestureRecognizer) { if g.state != .changed { traceLine("state \(type(of: g)) \(g.state.rawValue)") } }
  public func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive t: UITouch) -> Bool {
    traceLine("touch \(type(of: g)) enabled \(g.isEnabled) x \(t.location(in: nil).x) pages \(viewControllers.count) moving \(transitionCoordinator != nil) presented \(view.window?.rootViewController?.presentedViewController != nil) view \(t.view.map { String(describing: type(of: $0)) } ?? "-") others \((t.gestureRecognizers ?? []).map { "\(type(of: $0)):\($0.state.rawValue)" })")
    return true
  }
  public func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
    traceLine("begin \(type(of: g)) pages \(viewControllers.count) moving \(transitionCoordinator != nil)")
    return viewControllers.count > 1
  }
}

func traceLine(_ s: String) {
  guard let p = ProcessInfo.processInfo.environment["JD_TRACE"] else { return }
  let line = Data("\(Date().timeIntervalSince1970) \(s)\n".utf8)
  if let h = FileHandle(forWritingAtPath: p) { h.seekToEndOfFile(); h.write(line); try? h.close() } else { try? line.write(to: URL(fileURLWithPath: p)) }
}
