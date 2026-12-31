import SwiftUI

// Everything made of Liquid Glass is created here. Before iOS 26 the same components show a flat or frosted surface.

/// Where a piece of glass sits. Only the look before iOS 26 depends on it.
enum GlassKind { case buttonNamed, picture, bottomBar }

extension View {
  /// Glass surface with a fixed radius. [tone] tints it, [movable] makes it grow, stretch and glow under the finger.
  func glassSurface(_ r: Double, darkGlass: Bool, tone: Color? = nil, movable: Bool = false, clearGlass: Bool = false, mediaKind: GlassKind = .buttonNamed) -> some View {
    glassSurface(RoundedRectangle(cornerRadius: r, style: .continuous), darkGlass: darkGlass, tone: tone, movable: movable, clearGlass: clearGlass, mediaKind: mediaKind)
  }

  @ViewBuilder
  func glassSurface(_ form: some Shape, darkGlass: Bool, tone: Color? = nil, movable: Bool = false, clearGlass: Bool = false, mediaKind: GlassKind = .buttonNamed) -> some View {
    if #available(iOS 26.0, *) {
      glassEffect((clearGlass ? Glass.clear : .regular).tint(tone).interactive(movable), in: form)
    } else {
      background { MatteSurface(form: form, darkGlass: darkGlass, tone: tone, mediaKind: mediaKind) }
    }
  }
}

private struct MatteSurface<F: Shape>: View {
  let form: F, darkGlass: Bool, tone: Color?, mediaKind: GlassKind
  var body: some View {
    let f = darkGlass ? Palette.night : .tag
    ZStack {
      if let tone {
        form.fill(tone)
      } else if mediaKind == .buttonNamed {
        form.fill(f.a(0.10))
        form.stroke(f.a(0.16), lineWidth: 1)
      } else {
        form.fill(.ultraThinMaterial)
        form.fill(mediaKind == .picture ? Palette.imageGlass : f.sheetItem.opacity(0.6))
        form.stroke(mediaKind == .picture ? Palette.imageEdge : f.edgeInset, lineWidth: 1)
      }
    }
  }
}

private nonisolated struct OnGlassKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
  /// On a glass sheet untinted glass would be invisible.
  var onGlass: Bool {
    get { self[OnGlassKey.self] }
    set { self[OnGlassKey.self] = newValue }
  }
}

/// Glass that sits close together. It only flows into each other inside a shared container when dragged over each other.
/// At rest the parts stay separate, so the threshold is just below their [gapWidth].
struct GlassGroup<I: View>: View {
  var gapWidth = 8.0
  /// Always dark on images. iOS colors glass by its group, not by the button inside.
  var picture = false
  @ViewBuilder let contentView: I
  @Environment(\.palette) private var f

  var body: some View {
    if #available(iOS 26.0, *) {
      GlassEffectContainer(spacing: max(0, min(10, gapWidth) - 2)) { contentView }.environment(\.colorScheme, picture || f.dark ? .dark : .light)
    } else {
      contentView
    }
  }
}

/// Glass button. A capsule as long as [r] is missing.
struct GlassButton<I: View>: View {
  let label: String
  var r: Double?
  var tone: Color?
  /// Dark or light glass, by default following the page.
  var darkGlass: Bool?
  var enabled = true
  var picked = false
  var onTap: () -> Void
  var onLong: (() -> Void)?
  var longPressed: ((Bool) -> Void)?
  @ViewBuilder let contentView: I
  @Environment(\.palette) private var f

  var body: some View {
    let form = r.map { AnyShape(RoundedRectangle(cornerRadius: $0, style: .continuous)) } ?? AnyShape(Capsule())
    TappableRow(label: label, enabled: enabled, picked: picked, onTap: onTap, onLong: onLong) {
      contentView.opacity(enabled ? 1 : 0.45).contentShape(form)
    } styleValue: { GlassStyle(form: form, darkGlass: darkGlass ?? f.dark, tone: tone, enabled: enabled, longPressed: longPressed) }
  }
}

private struct GlassStyle: ButtonStyle {
  let form: AnyShape, darkGlass: Bool, tone: Color?, enabled: Bool, longPressed: ((Bool) -> Void)?
  @Environment(\.onGlass) private var onGlass

  func makeBody(configuration c: Configuration) -> some View {
    Group {
      if #available(iOS 26.0, *) {
        c.label.glassSurface(form, darkGlass: darkGlass, tone: tone ?? (onGlass ? (darkGlass ? Palette.night : .tag).a(0.10) : nil), movable: enabled)
      } else {
        c.label.glassSurface(form, darkGlass: darkGlass, tone: tone).scaleEffect(c.isPressed ? 0.96 : 1).animation(c.isPressed ? Motion.pressSpring : Motion.springBack, value: c.isPressed)
      }
    }
    // Tinted glass carries dark text, so it is light. Otherwise it follows the surface
    .environment(\.colorScheme, tone == nil && darkGlass ? .dark : .light)
    .animation(Motion.quickFade, value: tone)
    .onChange(of: c.isPressed) { _, p in longPressed?(p) }
  }
}

/// Button with long press. After holding, letting go no longer counts as a tap.
struct TappableRow<I: View, S: ButtonStyle>: View {
  var label: String?
  var enabled = true
  var picked = false
  let onTap: () -> Void
  var onLong: (() -> Void)?
  @ViewBuilder let contentView: I
  let styleValue: () -> S
  @State private var longPressedAt = Date.distantPast

  var body: some View {
    let b = Button {
      if longPressedAt.timeIntervalSinceNow > -0.4 {
        longPressedAt = .distantPast
        return
      }
      longPressedAt = .distantPast
      onTap()
    } label: { contentView }
    .buttonStyle(styleValue())
    .disabled(!enabled)
    .accessibilityAddTraits(picked ? .isSelected : [])
    Group {
      if let onLong {
        b.simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in
          // Locked until released
          longPressedAt = .distantFuture
          Haptics.impact(.medium)
          onLong()
        })
        .accessibilityAction(named: "Mehr") { onLong() }
      } else {
        b
      }
    }
    .modifier(CaptionedButton(label: label))
  }
}

private struct CaptionedButton: ViewModifier {
  let label: String?
  func body(content: Content) -> some View { if let label { content.accessibilityLabel(label) } else { content } }
}

/// Press feedback for everything without its own glass: shrink, spring back on release.
struct Pressing<I: View>: View {
  var label: String?
  var scale = 0.96
  var enabled = true
  var picked = false
  /// Round button without a surface: grows and lights up.
  var glare = false
  let onTap: () -> Void
  var onLong: (() -> Void)?
  var longPressed: ((Bool) -> Void)?
  @ViewBuilder let contentView: I

  var body: some View {
    TappableRow(label: label, enabled: enabled, picked: picked, onTap: onTap, onLong: onLong) { contentView.contentShape(Rectangle()) } styleValue: { PressStyle(scale: glare ? 1.15 : scale, glare: glare, longPressed: longPressed) }
  }
}

private struct PressStyle: ButtonStyle {
  let scale: Double, glare: Bool, longPressed: ((Bool) -> Void)?
  @Environment(\.palette) private var f

  func makeBody(configuration c: Configuration) -> some View {
    c.label
      .background { if glare { Circle().fill(f.a(c.isPressed ? 0.16 : 0)) } }
      .scaleEffect(c.isPressed ? scale : 1)
      .animation(c.isPressed ? Motion.pressSpring : Motion.springBack, value: c.isPressed)
      .onChange(of: c.isPressed) { _, p in longPressed?(p) }
  }
}

/// Soft top edge as in Apple Maps: what scrolls under the clock and Dynamic Island blurs and fades out downwards.
/// Height and gradient are measured from the original (tool/randvergleich.swift).
struct EdgeBlur: UIViewRepresentable {
  /// 0 = page is at the top, 1 = scrolled.
  let t: Double
  let tone: Color

  func makeUIView(context: Context) -> TopEdge { TopEdge() }
  func updateUIView(_ v: TopEdge, context: Context) { v.applyStops(t, UIColor(tone)) }

  final class TopEdge: UIView {
    private final class FadeGradient: UIView {
      override class var layerClass: AnyClass { CAGradientLayer.self }
      func applyStops(_ stops: [Double], _ palette: [UIColor]) {
        guard let g = layer as? CAGradientLayer else { return }
        g.locations = stops.map { NSNumber(value: $0) }
        g.colors = palette.map(\.cgColor)
      }
    }
    private struct StepperButton {
      let playerSurface = UIVisualEffectView(), maskView = FadeGradient(), strength: Double
      var animator: UIViewPropertyAnimator?
      init(_ s: Double) { strength = s }
    }

    private static let stops = [0.0, 0.1, 0.2, 0.28, 0.44, 0.54, 0.64, 0.74, 0.84, 1.0], opaqueness = [0.83, 0.81, 0.75, 0.68, 0.48, 0.33, 0.20, 0.10, 0.04, 0.0]
    private let glassTint = FadeGradient()
    private var stepValues: [StepperButton] = []
    private var t = 0.0
    private var tone: UIColor?

    init() {
      super.init(frame: .zero)
      isUserInteractionEnabled = false
      for (strength, isFinal) in [(0.10, 1.0), (0.16, 0.55)] {
        let s = StepperButton(strength)
        s.maskView.applyStops([0, isFinal * 0.5, isFinal], [.black, UIColor(white: 0, alpha: 0.7), .clear])
        s.playerSurface.mask = s.maskView
        addSubview(s.playerSurface)
        stepValues.append(s)
      }
      addSubview(glassTint)
      newStrength()
      // In the background iOS ends paused animations, the blur would then be stuck at full strength
      NotificationCenter.default.addObserver(self, selector: #selector(newStrength), name: UIApplication.didBecomeActiveNotification, object: nil)
    }
    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
      super.layoutSubviews()
      for s in stepValues {
        s.playerSurface.frame = bounds
        s.maskView.frame = bounds
      }
      glassTint.frame = bounds
    }

    override func didMoveToWindow() {
      super.didMoveToWindow()
      // A running animator must not be released
      if window == nil { haltSession() } else { newStrength() }
    }

    private func haltSession() {
      for i in stepValues.indices {
        stepValues[i].animator?.stopAnimation(true)
        stepValues[i].animator = nil
      }
    }

    @objc private func newStrength() {
      haltSession()
      guard window != nil else { return }
      for i in stepValues.indices {
        let v = stepValues[i].playerSurface
        v.effect = nil
        let l = UIViewPropertyAnimator(duration: 1, curve: .linear) { v.effect = UIBlurEffect(style: .regular) }
        l.pausesOnCompletion = true
        stepValues[i].animator = l
      }
      present()
    }

    /// The blur is a paused animation: fraction times full blur.
    private func present() {
      isHidden = t == 0
      glassTint.alpha = t
      for s in stepValues { s.animator?.fractionComplete = s.strength * t }
    }

    func applyStops(_ newStrength: Double, _ f: UIColor) {
      if f != tone {
        tone = f
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        glassTint.applyStops(Self.stops, Self.opaqueness.map { f.withAlphaComponent($0) })
        CATransaction.commit()
      }
      if newStrength != t {
        t = newStrength
        present()
      }
    }
  }
}
