import Flutter
import UIKit

/// Liquid Glass für die schwebenden Leisten. Flutter zeichnet Symbole und Schrift darüber.
final class GlasFactory: NSObject, FlutterPlatformViewFactory {
  static var da: Bool {
    if #available(iOS 26.0, *) { return true }
    return false
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol { FlutterStandardMessageCodec.sharedInstance() }

  func create(withFrame frame: CGRect, viewIdentifier id: Int64, arguments args: Any?) -> FlutterPlatformView {
    let a = args as? [String: Any] ?? [:]
    return Glasflaeche(r: a["r"] as? Double ?? 0, dark: a["dunkel"] as? Bool ?? true)
  }
}

private final class Glasflaeche: NSObject, FlutterPlatformView {
  private let glass = UIVisualEffectView()

  init(r: Double, dark: Bool) {
    super.init()
    glass.isUserInteractionEnabled = false
    glass.overrideUserInterfaceStyle = dark ? .dark : .light
    if #available(iOS 26.0, *) {
      glass.effect = UIGlassEffect(style: .regular)
      glass.cornerConfiguration = .corners(radius: .fixed(r))
    }
  }

  func view() -> UIView { glass }
}
