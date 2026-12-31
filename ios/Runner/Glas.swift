import Flutter
import CoreText
import UIKit

/// Liquid Glass von iOS 26: Flächen, runde Knöpfe, Schalter, Umschalter und die Tableiste.
final class GlasFactory: NSObject, FlutterPlatformViewFactory {
  enum Art: String, CaseIterable { case glas, glastaste, glastabs, glasschalter, glaswahl, glasrand, probe }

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
      case .probe: return Probe()
      }
    }
    return Leer()
  }
}

private final class Leer: NSObject, FlutterPlatformView {
  private let v = UIView()
  func view() -> UIView { v }
}

/// Reine Flächen dürfen keine Berührung annehmen. Flutter packt sie in zwei Ansichten, die sonst alles darunter verdecken.
private func durchlassen(_ v: UIView) {
  v.superview?.isUserInteractionEnabled = false
  if let k = v.superview?.superview, !(k.next is UIViewController) { k.isUserInteractionEnabled = false }
}

/// Glas passt sich erst im Bild an seinen Grund an und ist bis dahin fast schwarz. Fast durchsichtig rechnet iOS schon mit.
private func waerme(_ v: UIView) {
  guard v.window != nil else { return }
  v.layer.removeAllAnimations()
  v.alpha = 0.02
  UIView.animate(withDuration: 0.15, delay: 0.7, options: .allowUserInteraction) { v.alpha = 1 }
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
  private final class Flaeche: UIVisualEffectView {
    override func didMoveToWindow() {
      super.didMoveToWindow()
      durchlassen(self)
    }
  }

  private let glass = Flaeche()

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
    schalter.addAction(UIAction { [weak self] _ in kanal.invokeMethod("tipp", arguments: self?.schalter.isOn ?? false ? 1 : 0) }, for: .valueChanged)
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
    let an = a["an"] as? Bool ?? false
    if schalter.isOn != an { schalter.setOn(an, animated: weich) }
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
    override func didMoveToWindow() {
      super.didMoveToWindow()
      durchlassen(self)
    }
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

/// Schrift der App, damit Knöpfe von iOS wie der Rest aussehen.
private enum Schrift {
  private static var arten: [String: CTFontDescriptor] = [:]
  static func hol(_ name: String, _ groesse: Double) -> UIFont {
    if arten[name] == nil, let p = Bundle.main.path(forResource: FlutterDartProject.lookupKey(forAsset: "assets/schrift/\(name).ttf"), ofType: nil),
      let d = (CTFontManagerCreateFontDescriptorsFromURL(URL(fileURLWithPath: p) as CFURL) as? [CTFontDescriptor])?.first {
      arten[name] = d
    }
    return arten[name].map { CTFontCreateWithFontDescriptor($0, groesse, nil) as UIFont } ?? .systemFont(ofSize: groesse, weight: .semibold)
  }
}

/// Knopf von iOS mit Symbol, Text oder beidem. Er wächst, verzerrt sich und leuchtet beim Drücken von selbst.
@available(iOS 26.0, *)
private final class Glastaste: NSObject, FlutterPlatformView {
  /// Sofort gedrückt. Wer gleich weiterzieht, rollt die Seite, und der Knopf lässt los.
  private final class Taste: UIButton {
    var lang = false
    private var ort = CGPoint.zero, zeit = 0.0

    override func beginTracking(_ t: UITouch, with e: UIEvent?) -> Bool {
      ort = t.location(in: nil)
      zeit = t.timestamp
      lang = false
      return super.beginTracking(t, with: e)
    }

    override func continueTracking(_ t: UITouch, with e: UIEvent?) -> Bool {
      let p = t.location(in: nil)
      // Gleiche Grenzen wie in liquid.dart
      if t.timestamp - zeit < 0.3, hypot(p.x - ort.x, p.y - ort.y) > 18 {
        cancelTracking(with: e)
        Self.loslassen(self)
        return false
      }
      return super.continueTracking(t, with: e)
    }

    private static func loslassen(_ v: UIView) {
      for g in v.gestureRecognizers ?? [] where g.isEnabled {
        g.isEnabled = false
        g.isEnabled = true
      }
      v.subviews.forEach(loslassen)
    }
  }

  private final class Box: UIView {
    var angeordnet: (() -> Void)?, erschienen: (() -> Void)?
    override func didMoveToWindow() {
      super.didMoveToWindow()
      if window != nil { erschienen?() }
    }
    override func layoutSubviews() {
      super.layoutSubviews()
      angeordnet?()
    }
  }

  private let box = Box()
  private let knopf = Taste(configuration: .glass())
  /// Gleicher Knopf ohne Glas. Er liegt darüber, bis sich das Glas angepasst hat: Was darunter läge, sähe das Glas als seinen Grund.
  private let decke = UIButton(configuration: .plain())
  private let kanal: FlutterMethodChannel
  private var a: [String: Any] = [:]
  private var halten: UILongPressGestureRecognizer?
  private var breite = -1.0

  init(_ a: [String: Any], _ kanal: FlutterMethodChannel) {
    self.kanal = kanal
    super.init()
    box.addSubview(knopf)
    decke.isUserInteractionEnabled = false
    decke.accessibilityElementsHidden = true
    decke.isHidden = true
    box.addSubview(decke)
    box.angeordnet = { [weak self] in self?.ordne() }
    box.erschienen = { [weak self] in self?.verdecke() }
    knopf.addAction(UIAction { [weak self] _ in
      if self?.knopf.lang == false { kanal.invokeMethod("tipp", arguments: 0) }
    }, for: .primaryActionTriggered)
    setze(a)
    kanal.setMethodCallHandler { [weak self] c, result in
      self?.setze(c.arguments as? [String: Any] ?? [:])
      result(nil)
    }
  }

  private func zahl(_ k: String) -> Double { (a[k] as? NSNumber)?.doubleValue ?? 0 }

  private func ordne() {
    let l = zahl("luft")
    knopf.frame = box.bounds.insetBy(dx: l, dy: l)
    decke.frame = knopf.frame
    if knopf.bounds.width != breite {
      breite = knopf.bounds.width
      if a["mitte"] as? Bool ?? false || a["schriftfarbe"] is NSNumber { zeige(aussehen()) }
    }
  }

  private func zeige(_ c: UIButton.Configuration) {
    knopf.configuration = c
    if !decke.isHidden { decke.configuration = flach(c) }
  }

  /// Farben wie _Flach in liquid.dart.
  private func flach(_ c: UIButton.Configuration) -> UIButton.Configuration {
    let dunkel = box.overrideUserInterfaceStyle == .dark
    var d = UIButton.Configuration.plain()
    d.image = c.image
    d.attributedTitle = c.attributedTitle
    d.titleTextAttributesTransformer = c.titleTextAttributesTransformer
    d.titleAlignment = c.titleAlignment
    d.titleLineBreakMode = c.titleLineBreakMode
    d.imagePlacement = c.imagePlacement
    d.imagePadding = c.imagePadding
    d.contentInsets = c.contentInsets
    d.showsActivityIndicator = c.showsActivityIndicator
    d.baseForegroundColor = c.baseForegroundColor
    d.cornerStyle = c.cornerStyle
    d.background.cornerRadius = c.background.cornerRadius
    if a["farbe"] is NSNumber {
      d.background.backgroundColor = farbe(a)
    } else {
      d.background.backgroundColor = dunkel ? UIColor(red: 0.165, green: 0.173, blue: 0.188, alpha: 0.6) : UIColor(white: 1, alpha: 0.7)
      d.background.strokeColor = UIColor(white: dunkel ? 1 : 0, alpha: 0.12)
      d.background.strokeWidth = 1
    }
    decke.contentHorizontalAlignment = knopf.contentHorizontalAlignment
    decke.isEnabled = knopf.isEnabled
    return d
  }

  private func verdecke() {
    decke.isHidden = false
    decke.configuration = flach(aussehen())
    decke.layer.removeAllAnimations()
    decke.alpha = 1
    waerme(knopf)
    UIView.animate(withDuration: 0.15, delay: 0.7) { self.decke.alpha = 0 } completion: { if $0 { self.decke.isHidden = true } }
  }

  @objc private func gehalten(_ g: UILongPressGestureRecognizer) {
    guard g.state == .began else { return }
    knopf.lang = true
    kanal.invokeMethod("lang", arguments: nil)
  }

  /// Symbol, auf Wunsch in seinem Kreis.
  private func bild() -> UIImage? {
    guard let s = symbol(a["bild"], a) else { return nil }
    let k = zahl("kreis"), um = a["um"] as? Bool ?? false
    if k == 0 { return s }
    return UIGraphicsImageRenderer(size: CGSize(width: k, height: k)).image { r in
      let g = r.cgContext
      g.setFillColor(UIColor(white: 1, alpha: 0.13).cgColor)
      g.fillEllipse(in: CGRect(x: 0, y: 0, width: k, height: k))
      g.translateBy(x: k / 2, y: k / 2)
      if um { g.rotate(by: .pi) }
      s.withTintColor(.white, renderingMode: .alwaysOriginal).draw(in: CGRect(x: -s.size.width / 2, y: -s.size.height / 2, width: s.size.width, height: s.size.height))
    }.withRenderingMode(.alwaysTemplate)
  }

  /// Text und Symbol als ein Bild, zu langer Text endet mit drei Punkten.
  private func schriftbild(_ t: String, _ s: UIFont, _ f: UIColor, _ sym: UIImage?, _ hinten: Bool, _ abstand: Double, _ platz: Double) -> UIImage {
    let absatz = NSMutableParagraphStyle()
    absatz.lineBreakMode = .byTruncatingTail
    let stil: [NSAttributedString.Key: Any] = [.font: s, .foregroundColor: f, .paragraphStyle: absatz]
    let g = sym?.size ?? .zero, l = sym == nil ? 0 : abstand
    let w = max(1, min(ceil((t as NSString).size(withAttributes: [.font: s]).width), platz - g.width - l)), z = ceil(s.lineHeight), h = max(g.height, z)
    return UIGraphicsImageRenderer(size: CGSize(width: w + l + g.width, height: h)).image { _ in
      sym?.draw(at: CGPoint(x: hinten ? w + l : 0, y: (h - g.height) / 2))
      (t as NSString).draw(with: CGRect(x: hinten || sym == nil ? 0 : g.width + l, y: (h - z) / 2, width: w, height: z), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], attributes: stil, context: nil)
    }.withRenderingMode(.alwaysOriginal)
  }

  private func aussehen() -> UIButton.Configuration {
    let getoent = a["farbe"] is NSNumber
    var c: UIButton.Configuration = getoent ? .prominentGlass() : .glass()
    if getoent { c.baseBackgroundColor = farbe(a) }
    // Glas wird über dunklem Inhalt dunkel, die Farbe muss mitgehen
    c.baseForegroundColor = a["schriftfarbe"] is NSNumber ? farbe(["farbe": a["schriftfarbe"]!]) : .label
    if let r = (a["r"] as? NSNumber)?.doubleValue {
      c.cornerStyle = .fixed
      c.background.cornerRadius = r
    } else {
      c.cornerStyle = .capsule
    }
    let hinten = a["hinten"] as? Bool ?? false, busy = a["busy"] as? Bool ?? false
    c.image = bild()
    // Auf getöntem Glas macht iOS Schrift und Symbol sonst halb durchsichtig
    let fest = a["schriftfarbe"] is NSNumber ? farbe(["farbe": a["schriftfarbe"]!]).withAlphaComponent(a["an"] as? Bool ?? true ? 1 : 0.45) : nil
    if let fest { c.image = c.image?.withTintColor(fest, renderingMode: .alwaysOriginal) }
    c.showsActivityIndicator = busy
    c.imagePlacement = hinten ? .trailing : .leading
    var links = zahl("links"), rechts = zahl("rechts"), abstand = zahl("abstand")
    if let t = a["text"] as? String {
      let s = Schrift.hol(a["schrift"] as? String ?? "", zahl("groesse"))
      var stil: [NSAttributedString.Key: Any] = [.font: s]
      if let fest {
        stil[.foregroundColor] = fest
        c.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { alt in
          var n = alt
          n.uiKit.foregroundColor = fest
          return n
        }
      }
      c.attributedTitle = AttributedString(t, attributes: AttributeContainer(stil))
      c.titleAlignment = .center
      if !(a["mitte"] as? Bool ?? false) { c.titleLineBreakMode = .byTruncatingTail }
      // Rundungen der Textbreite dürfen nicht zum Umbruch führen
      if hinten { links = max(0, links - 2) } else { rechts = max(0, rechts - 3) }
      let sym = busy || c.image != nil
      if a["mitte"] as? Bool ?? false, sym, breite > 0 {
        let k = zahl("kreis"), w = ceil((t as NSString).size(withAttributes: [.font: s]).width)
        abstand += max(0, (breite - links - k - abstand - rechts - k * 0.7 - w) / 2)
      }
      if let fest, !busy {
        // Auch eine feste Schriftfarbe wird auf getöntem Glas blass, nur ein fertiges Bild bleibt deckend
        c.image = schriftbild(t, s, fest, c.image, hinten, abstand, breite > 0 ? breite - links - rechts : .infinity)
        c.attributedTitle = nil
        abstand = 0
      }
      knopf.contentHorizontalAlignment = sym && (a["mitte"] as? Bool ?? false || a["anfang"] as? Bool ?? false) ? .leading : .center
    } else {
      links = 0
      rechts = 0
      knopf.contentHorizontalAlignment = .center
    }
    c.imagePadding = abstand
    c.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: links, bottom: 0, trailing: rechts)
    return c
  }

  private func setze(_ neu: [String: Any]) {
    let vorher = a["name"] as? String, wechsel = !a.isEmpty && vorher != neu["name"] as? String
    a = neu
    let c = aussehen()
    // iOS färbt Schrift auf Glas nach dem Modus. Dunkle Schrift braucht deshalb Hell, auch in der dunklen App
    var dunkel = a["dunkel"] as? Bool ?? true, weiss: CGFloat = 0
    if a["schriftfarbe"] is NSNumber, farbe(["farbe": a["schriftfarbe"]!]).getWhite(&weiss, alpha: nil) { dunkel = weiss > 0.5 }
    box.overrideUserInterfaceStyle = dunkel ? .dark : .light
    knopf.accessibilityLabel = a["label"] as? String
    knopf.accessibilityTraits = a["gewaehlt"] as? Bool ?? false ? [.button, .selected] : .button
    knopf.isEnabled = a["an"] as? Bool ?? true
    let lang = a["lang"] as? Bool ?? false
    if lang, halten == nil {
      let g = UILongPressGestureRecognizer(target: self, action: #selector(gehalten))
      g.cancelsTouchesInView = false
      g.delaysTouchesEnded = false
      knopf.addGestureRecognizer(g)
      halten = g
    }
    halten?.isEnabled = lang
    if wechsel {
      UIView.transition(with: knopf, duration: 0.2, options: [.transitionCrossDissolve, .allowUserInteraction]) { self.zeige(c) }
    } else {
      zeige(c)
    }
  }

  func view() -> UIView { box }
}

@available(iOS 26.0, *)
private final class Glastabs: NSObject, FlutterPlatformView, UITabBarDelegate {
  private final class Leiste: UITabBar {
    override func didMoveToWindow() {
      super.didMoveToWindow()
      waerme(self)
    }
  }

  private let bar = Leiste()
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

@available(iOS 26.0, *)
private final class Probe: NSObject, FlutterPlatformView {
  private let box = UIView()
  override init() {
    super.init()
    func knopf(_ s: String) -> UIButton {
      var c = UIButton.Configuration.glass()
      c.image = UIImage(systemName: s)
      c.cornerStyle = .capsule
      let b = UIButton(configuration: c)
      b.overrideUserInterfaceStyle = .dark
      return b
    }
    func flaeche(_ s: String) -> UIVisualEffectView {
      let e = UIGlassEffect(style: .regular)
      e.isInteractive = true
      let v = UIVisualEffectView(effect: e)
      v.overrideUserInterfaceStyle = .dark
      v.cornerConfiguration = .capsule()
      let i = UIImageView(image: UIImage(systemName: s))
      i.tintColor = .white
      i.frame = CGRect(x: 15, y: 15, width: 18, height: 18)
      v.contentView.addSubview(i)
      return v
    }
    func behaelter(_ y: Double, _ abstand: Double) -> UIView {
      let e = UIGlassContainerEffect()
      e.spacing = abstand
      let v = UIVisualEffectView(effect: e)
      v.frame = CGRect(x: 0, y: y, width: 340, height: 60)
      box.addSubview(v)
      return v.contentView
    }
    func reihe(_ p: UIView, _ y: Double, _ l: [UIView], _ luecke: Double) {
      for (i, v) in l.enumerated() {
        v.frame = CGRect(x: 10 + Double(i) * (48 + luecke), y: y + 6, width: 48, height: 48)
        p.addSubview(v)
      }
    }
    let n = ["tv", "bookmark", "checkmark"]
    reihe(behaelter(0, 16), 0, n.map(knopf), 6)
    reihe(behaelter(60, 16), 0, n.map(knopf), -8)
    reihe(behaelter(120, 16), 0, n.map(flaeche), 6)
    reihe(behaelter(180, 16), 0, n.map(flaeche), -8)
    reihe(box, 240, n.map(knopf), -8)
    reihe(behaelter(300, 8), 0, n.map(knopf), 12)
    reihe(behaelter(360, 8), 0, n.map(flaeche), 12)
    for t in [3.0] {
      DispatchQueue.main.asyncAfter(deadline: .now() + t) { [box] in
        guard let w = box.window else { return }
        let a = CACurrentMediaTime()
        let bild = UIGraphicsImageRenderer(bounds: box.convert(CGRect(x: 0, y: 0, width: 340, height: 240), to: w)).image { _ in
          w.drawHierarchy(in: w.bounds, afterScreenUpdates: false)
        }
        NSLog("PROBE Dauer %f", CACurrentMediaTime() - a)
        let i = UIImageView(image: bild)
        i.frame = CGRect(x: 0, y: 430, width: 170, height: 120)
        box.addSubview(i)
        if let s = w.resizableSnapshotView(from: box.convert(CGRect(x: 0, y: 0, width: 340, height: 240), to: w), afterScreenUpdates: false, withCapInsets: .zero) {
          s.frame = CGRect(x: 180, y: 430, width: 170, height: 120)
          box.addSubview(s)
        }
      }
    }
  }
  func view() -> UIView { box }
}
