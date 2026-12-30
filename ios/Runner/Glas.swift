import Flutter
import UIKit

/// Liquid Glass von iOS 26: Flächen, runde Knöpfe, Schalter, Umschalter und die Tableiste.
final class GlasFactory: NSObject, FlutterPlatformViewFactory {
  enum Art: String, CaseIterable { case glas, glastaste, glastabs, glasschalter, glaswahl, glasrand }

  static var da: Bool {
    if #available(iOS 26.0, *) { return true }
    return false
  }

  static func register(_ r: FlutterPluginRegistrar) {
    for a in Art.allCases { r.register(GlasFactory(a, r.messenger()), withId: "jellydroid/\(a.rawValue)") }
  }

  private let art: Art
  private let messenger: FlutterBinaryMessenger

  private init(_ art: Art, _ messenger: FlutterBinaryMessenger) {
    self.art = art
    self.messenger = messenger
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol { FlutterStandardMessageCodec.sharedInstance() }

  func create(withFrame frame: CGRect, viewIdentifier id: Int64, arguments args: Any?) -> FlutterPlatformView {
    let a = args as? [String: Any] ?? [:]
    if #available(iOS 26.0, *) {
      let kanal = FlutterMethodChannel(name: "jellydroid/\(art.rawValue)/\(id)", binaryMessenger: messenger)
      switch art {
      case .glas: return Glasflaeche(a, kanal)
      case .glastaste: return Glastaste(a, kanal)
      case .glastabs: return Glastabs(a, kanal)
      case .glasschalter: return Glasschalter(a, kanal)
      case .glaswahl: return Glaswahl(a, kanal)
      case .glasrand: return Glasrand(a, kanal)
      }
    }
    return Leer()
  }
}

private final class Leer: NSObject, FlutterPlatformView {
  private let v = UIView()
  func view() -> UIView { v }
}

private func farbe(_ a: [String: Any]) -> UIColor {
  let n = (a["farbe"] as? NSNumber)?.uint32Value ?? 0xFFFF_FFFF
  func t(_ s: UInt32) -> CGFloat { CGFloat((n >> s) & 0xFF) / 255 }
  return UIColor(red: t(16), green: t(8), blue: t(0), alpha: t(24))
}

private func symbol(_ d: Any?, _ a: [String: Any]) -> UIImage? {
  guard let d = (d as? FlutterStandardTypedData)?.data else { return nil }
  return UIImage(data: d, scale: (a["dpr"] as? NSNumber)?.doubleValue ?? 3)?.withRenderingMode(.alwaysTemplate)
}

@available(iOS 26.0, *)
private final class Glasflaeche: NSObject, FlutterPlatformView {
  private let glass = UIVisualEffectView()

  init(_ a: [String: Any], _ kanal: FlutterMethodChannel) {
    super.init()
    glass.isUserInteractionEnabled = false
    setze(a)
    kanal.setMethodCallHandler { [weak self] c, result in
      UIView.animate(withDuration: 0.2) { self?.setze(c.arguments as? [String: Any] ?? [:]) }
      result(nil)
    }
  }

  private func setze(_ a: [String: Any]) {
    let e = UIGlassEffect(style: a["klar"] as? Bool ?? false ? .clear : .regular)
    if a["farbe"] is NSNumber { e.tintColor = farbe(a) }
    glass.overrideUserInterfaceStyle = a["dunkel"] as? Bool ?? true ? .dark : .light
    glass.effect = e
    glass.cornerConfiguration = .corners(radius: .fixed((a["r"] as? NSNumber)?.doubleValue ?? 0))
  }

  func view() -> UIView { glass }
}

@available(iOS 26.0, *)
private final class Glasschalter: NSObject, FlutterPlatformView {
  private let box = UIView()
  private let schalter = UISwitch()

  init(_ a: [String: Any], _ kanal: FlutterMethodChannel) {
    super.init()
    box.isUserInteractionEnabled = false
    // Die Zeile meldet den Zustand schon
    box.accessibilityElementsHidden = true
    schalter.translatesAutoresizingMaskIntoConstraints = false
    box.addSubview(schalter)
    NSLayoutConstraint.activate([schalter.trailingAnchor.constraint(equalTo: box.trailingAnchor), schalter.centerYAnchor.constraint(equalTo: box.centerYAnchor)])
    setze(a, false)
    kanal.setMethodCallHandler { [weak self] c, result in
      self?.setze(c.arguments as? [String: Any] ?? [:], true)
      result(nil)
    }
  }

  private func setze(_ a: [String: Any], _ weich: Bool) {
    box.overrideUserInterfaceStyle = a["dunkel"] as? Bool ?? true ? .dark : .light
    schalter.onTintColor = farbe(a)
    schalter.setOn(a["an"] as? Bool ?? false, animated: weich)
  }

  func view() -> UIView { box }
}

@available(iOS 26.0, *)
private final class Glaswahl: NSObject, FlutterPlatformView {
  private let wahl = UISegmentedControl()

  init(_ a: [String: Any], _ kanal: FlutterMethodChannel) {
    super.init()
    wahl.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 15, weight: .medium)], for: .normal)
    wahl.addAction(UIAction { [weak self] _ in kanal.invokeMethod("tipp", arguments: self?.wahl.selectedSegmentIndex ?? 0) }, for: .valueChanged)
    setze(a)
    kanal.setMethodCallHandler { [weak self] c, result in
      self?.setze(c.arguments as? [String: Any] ?? [:])
      result(nil)
    }
  }

  private func setze(_ a: [String: Any]) {
    wahl.overrideUserInterfaceStyle = a["dunkel"] as? Bool ?? true ? .dark : .light
    let namen = a["namen"] as? [String] ?? [], cur = (a["cur"] as? NSNumber)?.intValue ?? 0
    if (0..<wahl.numberOfSegments).map({ wahl.titleForSegment(at: $0) ?? "" }) != namen {
      wahl.removeAllSegments()
      for (n, t) in namen.enumerated() { wahl.insertSegment(withTitle: t, at: n, animated: false) }
    }
    if cur < namen.count, wahl.selectedSegmentIndex != cur { wahl.selectedSegmentIndex = cur }
  }

  func view() -> UIView { wahl }
}

/// Rand oben: zwei Weichzeichner, der stärkere nur ganz oben, darüber der Verlauf in der Farbe der Seite.
@available(iOS 26.0, *)
private final class Glasrand: NSObject, FlutterPlatformView {
  private final class Verlauf: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }
    func setze(_ orte: [Double], _ farben: [UIColor]) {
      let g = layer as! CAGradientLayer
      g.locations = orte.map { NSNumber(value: $0) }
      g.colors = farben.map(\.cgColor)
    }
  }

  private final class Box: UIView {
    var angeordnet: (() -> Void)?
    override func layoutSubviews() {
      super.layoutSubviews()
      angeordnet?()
    }
  }

  private let box = Box()
  private let tonung = Verlauf()
  private var stufen: [(sicht: UIVisualEffectView, maske: Verlauf, staerke: Double, lauf: UIViewPropertyAnimator?)] = []
  private var t = 0.0

  init(_ a: [String: Any], _ kanal: FlutterMethodChannel) {
    super.init()
    box.isUserInteractionEnabled = false
    for (staerke, ende) in [(0.10, 1.0), (0.16, 0.55)] {
      let m = Verlauf()
      m.setze([0, ende * 0.5, ende], [.black, UIColor(white: 0, alpha: 0.7), .clear])
      let v = UIVisualEffectView()
      v.mask = m
      box.addSubview(v)
      stufen.append((v, m, staerke, nil))
    }
    box.addSubview(tonung)
    box.angeordnet = { [weak self] in
      guard let self else { return }
      for s in self.stufen { s.sicht.frame = self.box.bounds; s.maske.frame = self.box.bounds }
      self.tonung.frame = self.box.bounds
    }
    neu()
    setze(a)
    // Im Hintergrund beendet iOS angehaltene Animationen, die Unschärfe stünde danach auf voll
    NotificationCenter.default.addObserver(self, selector: #selector(neu), name: UIApplication.didBecomeActiveNotification, object: nil)
    kanal.setMethodCallHandler { [weak self] c, result in
      self?.setze(c.arguments as? [String: Any] ?? [:])
      result(nil)
    }
  }

  deinit { stufen.forEach { $0.lauf?.stopAnimation(true) } }

  @objc private func neu() {
    for i in stufen.indices {
      stufen[i].lauf?.stopAnimation(true)
      let v = stufen[i].sicht
      v.effect = nil
      let l = UIViewPropertyAnimator(duration: 1, curve: .linear) { v.effect = UIBlurEffect(style: .regular) }
      l.pausesOnCompletion = true
      stufen[i].lauf = l
    }
    zeige()
  }

  /// Die Unschärfe ist eine angehaltene Animation: Anteil mal voller Weichzeichner.
  private func zeige() {
    box.isHidden = t == 0
    tonung.alpha = t
    for s in stufen { s.lauf?.fractionComplete = s.staerke * t }
  }

  private func setze(_ a: [String: Any]) {
    let orte = a["orte"] as? [Double] ?? [], deckung = a["deckung"] as? [Double] ?? [], f = farbe(a)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    tonung.setze(orte, deckung.map { f.withAlphaComponent($0) })
    CATransaction.commit()
    t = (a["t"] as? NSNumber)?.doubleValue ?? 0
    zeige()
  }

  func view() -> UIView { box }
}

@available(iOS 26.0, *)
private final class Glastaste: NSObject, FlutterPlatformView {
  private let box = UIView()
  private let knopf = UIButton(configuration: .glass())
  private var name: String?

  init(_ a: [String: Any], _ kanal: FlutterMethodChannel) {
    super.init()
    let luft = (a["luft"] as? NSNumber)?.doubleValue ?? 0
    knopf.frame = box.bounds.insetBy(dx: luft, dy: luft)
    knopf.translatesAutoresizingMaskIntoConstraints = false
    box.addSubview(knopf)
    NSLayoutConstraint.activate([
      knopf.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: luft), knopf.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -luft),
      knopf.topAnchor.constraint(equalTo: box.topAnchor, constant: luft), knopf.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -luft),
    ])
    knopf.addAction(UIAction { _ in kanal.invokeMethod("tipp", arguments: 0) }, for: .primaryActionTriggered)
    setze(a)
    kanal.setMethodCallHandler { [weak self] c, result in
      self?.setze(c.arguments as? [String: Any] ?? [:])
      result(nil)
    }
  }

  private func setze(_ a: [String: Any]) {
    var c = knopf.configuration ?? .glass()
    c.cornerStyle = .capsule
    c.contentInsets = .zero
    // Glas wird über dunklem Inhalt dunkel, die Farbe muss mitgehen
    c.baseForegroundColor = .label
    c.image = symbol(a["bild"], a)
    let neu = a["name"] as? String, wechsel = name != nil && name != neu
    name = neu
    box.overrideUserInterfaceStyle = a["dunkel"] as? Bool ?? true ? .dark : .light
    knopf.accessibilityLabel = a["label"] as? String
    knopf.isEnabled = a["an"] as? Bool ?? true
    if wechsel {
      UIView.transition(with: knopf, duration: 0.2, options: [.transitionCrossDissolve, .allowUserInteraction]) { self.knopf.configuration = c }
    } else {
      knopf.configuration = c
    }
  }

  func view() -> UIView { box }
}

@available(iOS 26.0, *)
private final class Glastabs: NSObject, FlutterPlatformView, UITabBarDelegate {
  private let bar = UITabBar()
  private let kanal: FlutterMethodChannel

  init(_ a: [String: Any], _ kanal: FlutterMethodChannel) {
    self.kanal = kanal
    super.init()
    bar.delegate = self
    setze(a)
    kanal.setMethodCallHandler { [weak self] c, result in
      self?.setze(c.arguments as? [String: Any] ?? [:])
      result(nil)
    }
  }

  private func setze(_ a: [String: Any]) {
    bar.overrideUserInterfaceStyle = a["dunkel"] as? Bool ?? true ? .dark : .light
    bar.tintColor = farbe(a)
    let namen = a["namen"] as? [String] ?? [], bilder = a["bilder"] as? [Any] ?? []
    if bar.items?.map({ $0.title ?? "" }) != namen {
      bar.items = namen.enumerated().map { n, t in UITabBarItem(title: t, image: n < bilder.count ? symbol(bilder[n], a) : nil, tag: n) }
    }
    let cur = (a["cur"] as? NSNumber)?.intValue ?? 0
    if let i = bar.items, cur < i.count, bar.selectedItem !== i[cur] { bar.selectedItem = i[cur] }
  }

  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) { kanal.invokeMethod("tipp", arguments: item.tag) }

  func view() -> UIView { bar }
}
