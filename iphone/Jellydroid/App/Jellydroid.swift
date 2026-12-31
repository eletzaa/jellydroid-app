import SwiftUI
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
  /// Erlaubte Lagen: hochkant, im Player quer.
  static var lage: UIInterfaceOrientationMask = .portrait

  func application(_ a: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    #if DEBUG
      Vorfuehrung.richteEin()
    #endif
    Store.start()
    app.start()
    downloads.start()
    play.start()
    tv.geaendert = {
      update.tvGeaendert()
      tvApps.tvGeaendert()
    }
    play.onRestore = { wege.zeige(.player) }
    play.onRoute = { n in Task { await airplayGewaehlt(n) } }
    play.onPipEnd = {
      // Bild in Bild geschlossen, ohne zur App zurückzukehren
      Task {
        await pause(0.6)
        if wege.vollbild != .player, !play.pip, !play.far, play.active { await play.stop() }
      }
    }
    Notify.onOpen = { p in Task { await oeffneMitteilung(p) } }
    Notify.start()
    return true
  }

  func application(_ a: UIApplication, supportedInterfaceOrientationsFor w: UIWindow?) -> UIInterfaceOrientationMask { Self.lage }

  func application(_ a: UIApplication, handleEventsForBackgroundURLSession id: String, completionHandler: @escaping () -> Void) { Lader.fertigMelden = completionHandler }

  func application(_ a: UIApplication, configurationForConnecting s: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
    let c = UISceneConfiguration(name: nil, sessionRole: s.role)
    c.delegateClass = SceneDelegate.self
    return c
  }
}

/// Öffnet den Titel aus einer Mitteilung.
private func oeffneMitteilung(_ p: String) async {
  do {
    if p.hasPrefix("jf:") {
      let m = try await app.jf.item(String(p.dropFirst(3)))
      zuReiter(0)
      zeigeDetail(m)
    } else if p.hasPrefix("seerr-"), let m = try await app.seerr.myRequests(limit: 40).first(where: { $0.id == p }) {
      zuReiter(1)
      zeigeDetail(m)
    }
  } catch { meldung(AppModell.fehler(error)) }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?

  func scene(_ s: UIScene, willConnectTo sitzung: UISceneSession, options: UIScene.ConnectionOptions) {
    guard let s = s as? UIWindowScene else { return }
    let w = UIWindow(windowScene: s)
    w.rootViewController = Wurzelrahmen(rootView: Wurzel())
    w.backgroundColor = UIColor(Farben.nacht.bg)
    w.makeKeyAndVisible()
    window = w
    link(options.urlContexts)
  }

  func scene(_ s: UIScene, openURLContexts l: Set<UIOpenURLContext>) { link(l) }

  /// Der QR-Code am Fernseher kann auch mit der Kamera des iPhones geöffnet werden.
  private func link(_ l: Set<UIOpenURLContext>) { if let p = l.lazy.compactMap({ PairLink.parse($0.url.absoluteString) }).first { Task { await koppelnMit(p) } } }

  func sceneWillEnterForeground(_ s: UIScene) {
    #if DEBUG
      if Vorfuehrung.an { return Vorfuehrung.start() }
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
    Notify.plan()
  }
}

/// Trägt die Oberfläche und bestimmt Statusleiste und Home-Balken.
final class Wurzelrahmen: UIHostingController<Wurzel> {
  func neu() {
    setNeedsStatusBarAppearanceUpdate()
    setNeedsUpdateOfHomeIndicatorAutoHidden()
  }

  /// Player, „Läuft auf“ und die erste Seite der Einrichtung sind immer dunkel.
  private var dunkel: Bool { wege.vollbild == .player || wege.vollbild == .laeuft || (wege.vollbild == nil && wege.uhrHell) || (!app.ready && (Einrichtung.offen?.k ?? 0) == 0) }
  override var preferredStatusBarStyle: UIStatusBarStyle { dunkel ? .lightContent : traitCollection.userInterfaceStyle == .dark ? .lightContent : .darkContent }
  override var childForStatusBarStyle: UIViewController? { nil }
  override var childForStatusBarHidden: UIViewController? { nil }
  override var childForHomeIndicatorAutoHidden: UIViewController? { nil }
  override var prefersStatusBarHidden: Bool { wege.vollbild == .player }
  override var prefersHomeIndicatorAutoHidden: Bool { wege.vollbild == .player }
}

struct Wurzel: View {
  @Environment(\.colorScheme) private var system

  var body: some View {
    let d = app.wahl.design, f = d == "LIGHT" || (d == "SYS" && system == .light) ? Farben.tag : .nacht
    ZStack {
      Group { if app.ready { Huelle() } else { EinrichtenSeite() } }.accessibilityHidden(wege.vollbild != nil)
      if let v = wege.vollbild {
        Group {
          switch v {
          case .player: PlayerSeite()
          case .laeuft: LaeuftSeite()
          case .koppeln: EinrichtenSeite(nurTv: true)
          }
        }
        .transition(Zeit.ruhig ? .opacity : .opacity.combined(with: .offset(y: 40))).zIndex(1)
      }
    }
    .design(f)
    // Große Schrift bis 130 %, darüber würden Knöpfe und Leisten brechen
    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    .sheet(item: Binding { wege.blatt } set: { wege.blatt = $0 }) { b in b.inhalt.design(f).dynamicTypeSize(...DynamicTypeSize.xxLarge) }
    .environment(\.locale, Locale(identifier: "de"))
    .onChange(of: d, initial: true) { _, d in
      Fenster.szene?.windows.forEach { $0.overrideUserInterfaceStyle = d == "LIGHT" ? .light : d == "DARK" ? .dark : .unspecified }
      Fenster.wurzel?.neu()
    }
    .onChange(of: system) { Fenster.wurzel?.neu() }
  }
}

/// Ohne die Leiste von iOS schaltet sich das Zurückwischen vom Rand ab, hier bleibt es an.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
  override open func viewDidLoad() {
    super.viewDidLoad()
    interactivePopGestureRecognizer?.delegate = self
    if #available(iOS 26.0, *) { interactiveContentPopGestureRecognizer?.delegate = self }
  }
  public func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { viewControllers.count > 1 }
}
