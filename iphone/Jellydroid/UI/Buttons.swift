import SwiftUI

/// Text button: capsule with its own circle for the icon, 4 points of padding everywhere.
struct PillButton: View {
  let text: String
  var icon: String?
  var primary = false
  var wide = false
  var h = 48.0
  /// On images: always dark glass with white text.
  var picture = false
  var busy = false
  var enabled = true
  let onTap: () -> Void
  @Environment(\.palette) private var f

  init(_ text: String, icon: String? = nil, primary: Bool = false, wide: Bool = false, h: Double = 48, picture: Bool = false, busy: Bool = false, enabled: Bool = true, onTap: @escaping () -> Void) {
    self.text = text
    self.icon = icon
    self.primary = primary
    self.wide = wide
    self.h = h
    self.picture = picture
    self.busy = busy
    self.enabled = enabled
    self.onTap = onTap
  }

  var body: some View {
    let fg = primary ? f.inv : picture ? .white : f.ink, slot = h - 8, compact = h <= 40, circle = icon != nil || busy
    GlassButton(label: text, tone: primary ? f.ink : nil, darkGlass: picture || f.dark, enabled: enabled || busy, onTap: tapButton) {
      HStack(spacing: 10) {
        if circle {
          ZStack {
            if busy {
              Spinner(size: compact ? 14 : 18, tone: fg).transition(.opacity)
            } else if let icon {
              Ic(icon, size: compact ? 16 : 20).id(icon).transition(.opacity)
            }
          }
          .frame(width: slot, height: slot)
          .background(fg.opacity(0.13), in: Circle())
          .animation(Motion.quickFade, value: busy)
          .animation(Motion.quickFade, value: icon)
        }
        Text(text).disp(compact ? 14 : 16, line: 20).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.85)
          .frame(maxWidth: wide ? .infinity : nil)
          .padding(.trailing, wide && circle ? slot * 0.7 : 0)
      }
      .foregroundStyle(fg)
      .padding(.leading, circle ? 4 : compact ? 16 : 22)
      .padding(.trailing, compact ? 16 : 22)
      .frame(minHeight: h)
    }
    .padding(.vertical, max(0, (Metrics.tapTarget - h) / 2))
  }

  private func tapButton() {
    if busy { return }
    Haptics.selection()
    onTap()
  }
}

/// Round icon button.
struct RoundButton: View {
  let icon: String
  let label: String
  var size = 44.0
  var ic: Double?
  /// Active = green. [picture] on images, [plain] without a surface, [lightMode] = large white play button.
  var on = false
  var picture = false
  var plain = false
  var lightMode = false
  var enabled = true
  let onTap: () -> Void
  var onLong: (() -> Void)?
  var longPressed: ((Bool) -> Void)?
  @Environment(\.palette) private var f

  init(
    _ icon: String, _ label: String, size: Double = 44, ic: Double? = nil, on: Bool = false, picture: Bool = false, plain: Bool = false, lightMode: Bool = false, enabled: Bool = true, onTap: @escaping () -> Void,
    onLong: (() -> Void)? = nil, longPressed: ((Bool) -> Void)? = nil
  ) {
    self.icon = icon
    self.label = label
    self.size = size
    self.ic = ic
    self.on = on
    self.picture = picture
    self.plain = plain
    self.lightMode = lightMode
    self.enabled = enabled
    self.onTap = onTap
    self.onLong = onLong
    self.longPressed = longPressed
  }

  var body: some View {
    Group {
      if plain {
        Pressing(label: label, enabled: enabled, glare: true, onTap: tapButton, onLong: onLong, longPressed: longPressed) { symbol }
      } else {
        GlassButton(label: label, tone: on ? Palette.ok : lightMode ? .white : nil, darkGlass: picture || f.dark, enabled: enabled, picked: on, onTap: tapButton, onLong: onLong, longPressed: longPressed) { symbol }
      }
    }
    .frame(width: max(size, Metrics.tapTarget), height: max(size, Metrics.tapTarget))
  }

  private var symbol: some View {
    let g = ic ?? (size <= 40 ? 18 : size >= 70 ? 34 : size >= 50 ? 24 : 21)
    return ZStack { Ic(icon, size: g).id(icon).transition(.opacity.combined(with: .scale(scale: 0.8))) }
      .foregroundStyle(on || lightMode ? Palette.okInk : picture ? .white : f.ink)
      .frame(width: size, height: size)
      .animation(Motion.quickFade, value: icon)
  }

  private func tapButton() {
    Haptics.selection()
    onTap()
  }
}

struct Chip: View {
  let text: String
  let sel: Bool
  let onTap: () -> Void
  @Environment(\.palette) private var f

  var body: some View {
    GlassButton(label: text, tone: sel ? Palette.ok : nil, picked: sel, onTap: {
      Haptics.selection()
      onTap()
    }) {
      Text(text).disp(15, .medium, line: 20, sel ? Palette.okInk : f.ink).lineLimit(1).padding(.horizontal, 16).frame(height: 36)
    }
    .padding(.vertical, 6)
  }
}

/// Horizontal selection. The selected chip scrolls into view.
struct Chips: View {
  let names: [String]
  let current: Int
  var pad = EdgeInsets(top: 0, leading: Metrics.edgeInset, bottom: 12, trailing: Metrics.edgeInset)
  let onPick: (Int) -> Void

  var body: some View {
    ScrollViewReader { p in
      ScrollView(.horizontal) {
        GlassGroup(gapWidth: 8) {
          HStack(spacing: 8) {
            ForEach(Array(names.enumerated()), id: \.offset) { i, n in Chip(text: n, sel: i == current) { onPick(i) }.id(i) }
          }
        }
        .padding(pad)
      }
      .scrollIndicators(.hidden)
      .scrollClipDisabled()
      .onChange(of: current) { _, i in withAnimation(Motion.reducedMotion ? nil : Motion.quickFade) { p.scrollTo(i, anchor: .center) } }
      .onAppear { if current > 0 { p.scrollTo(current, anchor: .center) } }
    }
  }
}

/// Key of a character pad: a character or an icon.
struct CharacterKey: View {
  var text: String?
  let label: String
  var icon = "back"
  var h = 58.0
  let onTap: () -> Void
  @Environment(\.palette) private var f

  var body: some View {
    GlassButton(label: label, onTap: onTap) {
      Group { if let text { Text(text).disp(22, line: 28).dynamicTypeSize(.large) } else { Ic(icon, size: 18) } }.foregroundStyle(f.ink).frame(maxWidth: .infinity).frame(height: h)
    }
  }
}

/// Two halves with a sliding marker, the iOS segmented control.
struct SegmentSwitch: View {
  let names: [String]
  let current: Int
  let onPick: (Int) -> Void

  var body: some View { OptionStrip(names: names, current: current, onPick: onPick).frame(height: 44).padding(.vertical, 2) }

  private struct OptionStrip: UIViewRepresentable {
    let names: [String], current: Int, onPick: (Int) -> Void

    final class PressTracker {
      var onPick: ((Int) -> Void)?
    }
    func makeCoordinator() -> PressTracker { PressTracker() }

    func makeUIView(context: Context) -> UISegmentedControl {
      let c = UISegmentedControl(items: names), m = context.coordinator
      c.setTitleTextAttributes([.font: UIFont(name: AppFont.displayMedium.rawValue, size: 15) ?? .systemFont(ofSize: 15, weight: .medium)], for: .normal)
      c.addAction(UIAction { [weak c] _ in m.onPick?(c?.selectedSegmentIndex ?? 0) }, for: .valueChanged)
      return c
    }
    func updateUIView(_ c: UISegmentedControl, context: Context) {
      context.coordinator.onPick = onPick
      if c.selectedSegmentIndex != current { c.selectedSegmentIndex = current }
    }
    func sizeThatFits(_ p: ProposedViewSize, uiView: UISegmentedControl, context: Context) -> CGSize? { p.replacingUnspecifiedDimensions(by: CGSize(width: 300, height: 44)) }
  }
}

/// Looks like a search field and opens the search.
struct SearchFieldButton: View {
  let text: String
  let onTap: () -> Void
  @Environment(\.palette) private var f

  var body: some View {
    GlassButton(label: "Suchen", onTap: {
      Haptics.selection()
      onTap()
    }) {
      HStack(spacing: 12) {
        Ic("search", size: 20)
        Text(text).disp(16, .medium, line: 21)
        Spacer(minLength: 0)
      }
      .foregroundStyle(f.ink).padding(.horizontal, 18).frame(height: 48)
    }
  }
}
