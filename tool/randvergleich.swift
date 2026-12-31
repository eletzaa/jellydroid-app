// Kacheln unter dem Rand-Effekt von iOS. Vorlage für EdgeBlur in iphone/Jellydroid/UI/Glass.swift.
import UIKit

func farbe(_ n: Int) -> UIColor { UIColor(red: CGFloat(n >> 16) / 255, green: CGFloat(n >> 8 & 255) / 255, blue: CGFloat(n & 255) / 255, alpha: 1) }

final class Seite: UIViewController {
  override func viewDidLoad() {
    super.viewDidLoad()
    let hell = CommandLine.arguments.contains("hell")
    overrideUserInterfaceStyle = hell ? .light : .dark
    view.backgroundColor = hell ? farbe(0xE4E8EC) : farbe(0x0D151D)
    let s = UIScrollView(frame: view.bounds)
    s.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.addSubview(s)
    let farben: [UIColor] = [0x0B6B68, 0x1D3B63, 0x8A3A16, 0x3C5217, 0x6F4A12, 0x4A4D57, 0x14506E, 0x7A2146].map(farbe)
    let w = view.bounds.width, k = (w - 62) / 4
    for n in 0..<32 {
      let l = UILabel(frame: CGRect(x: 16 + CGFloat(n % 4) * (k + 10), y: 8 + CGFloat(n / 4) * (k + 10), width: k, height: k))
      l.text = "\(n % 8)"
      l.font = .systemFont(ofSize: 34, weight: .semibold)
      l.textColor = .white
      l.textAlignment = .center
      l.backgroundColor = farben[n % 8]
      l.layer.cornerRadius = 16
      l.clipsToBounds = true
      s.addSubview(l)
    }
    s.contentSize = CGSize(width: w, height: 2000)
    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { s.contentOffset.y = 60 }
  }
}

@main final class App: UIResponder, UIApplicationDelegate {
  var window: UIWindow?
  func application(_ a: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    window = UIWindow(frame: UIScreen.main.bounds)
    window!.rootViewController = CommandLine.arguments.contains("leiste") ? UINavigationController(rootViewController: Seite()) : Seite()
    window!.makeKeyAndVisible()
    return true
  }
}
