import SwiftUI

/// Box with rows, radius 26. In a sheet it follows the sheet corners.
struct RowBox<I: View>: View {
  var title: String?
  var pad = EdgeInsets(top: 0, leading: Metrics.edgeInset, bottom: 26, trailing: Metrics.edgeInset)
  @ViewBuilder let contentView: I
  @Environment(\.palette) private var f
  @Environment(\.innerRadius) private var r

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      if let title { Text(title).disp(17, line: 22, f.ink).accessibilityAddTraits(.isHeader) }
      VStack(spacing: 0) { Divided { contentView } }
        .background { RoundedRectangle(cornerRadius: r, style: .continuous).fill(f.a(0.07)).strokeBorder(f.a(0.08), lineWidth: 1) }
    }
    .padding(pad)
  }
}

/// Puts a line between the rows.
private struct Divided<I: View>: View {
  @ViewBuilder let contentView: I
  @Environment(\.palette) private var f
  var body: some View {
    Group(subviews: contentView) { l in
      ForEach(l) { z in
        if z.id != l.first?.id { Rectangle().fill(f.a(0.08)).frame(height: 1).padding(.horizontal, 18) }
        z
      }
    }
  }
}

extension EdgeInsets {
  static let noInsets = EdgeInsets()
  static func bottomInset(_ n: Double) -> EdgeInsets { EdgeInsets(top: 0, leading: 0, bottom: n, trailing: 0) }
}

struct ListRow<R: View>: View {
  let text: String
  var value: String?
  var icon: String?
  var chevron = true
  var onTap: (() -> Void)?
  @ViewBuilder let right: R
  @Environment(\.palette) private var f

  init(_ text: String, value: String? = nil, icon: String? = nil, chevron: Bool = true, onTap: (() -> Void)? = nil, @ViewBuilder right: () -> R) {
    self.text = text
    self.value = value
    self.icon = icon
    self.chevron = chevron
    self.onTap = onTap
    self.right = right()
  }

  var body: some View {
    if let onTap { Pressing(scale: 0.985, onTap: onTap) { rowView } } else { rowView.accessibilityElement(children: .combine) }
  }

  private var rowView: some View {
    HStack(spacing: 12) {
      if let icon { Ic(icon).foregroundStyle(f.dim) }
      Text(text).txt(16, line: 21, f.ink).frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
      if let value { AtMost(w: 190) { Text(value).txt(15, line: 20, f.dim, monospacedDigits: true).lineLimit(1) }.layoutPriority(1) }
      right
      if R.self == EmptyView.self, chevron, onTap != nil { Ic("chevR", size: 14).foregroundStyle(f.a(0.5)) }
    }
    .padding(.horizontal, 18).padding(.vertical, 3).frame(minHeight: Metrics.rowHeight)
  }
}

extension ListRow where R == EmptyView {
  init(_ text: String, value: String? = nil, icon: String? = nil, chevron: Bool = true, onTap: (() -> Void)? = nil) { self.init(text, value: value, icon: icon, chevron: chevron, onTap: onTap) { EmptyView() } }
}

struct ToggleRow: View {
  let text: String
  let on: Bool
  var icon: String?
  let onChange: (Bool) -> Void
  @Environment(\.palette) private var f

  init(_ text: String, _ on: Bool, icon: String? = nil, onChange: @escaping (Bool) -> Void) {
    self.text = text
    self.on = on
    self.icon = icon
    self.onChange = onChange
  }

  var body: some View {
    ListRow(text, icon: icon, onTap: { applyValue(!on) }) {
      Toggle("", isOn: Binding { on } set: { applyValue($0) }).labelsHidden().tint(Palette.toggleControl)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(text)
    .accessibilityValue(on ? "Ein" : "Aus")
    .accessibilityAddTraits(.isToggle)
    .accessibilityAction { applyValue(!on) }
  }

  private func applyValue(_ v: Bool) {
    Haptics.selection()
    onChange(v)
  }
}

/// Row with a value pill. The list covers the content, the selection is green.
struct Dropdown: View {
  let text: String
  let options: [String]
  let current: Int
  let onPick: (Int) -> Void

  init(_ text: String, _ options: [String], _ current: Int, onPick: @escaping (Int) -> Void) {
    self.text = text
    self.options = options
    self.current = current
    self.onPick = onPick
  }

  var body: some View {
    let i = min(max(0, current), max(0, options.count - 1))
    DropdownList(options: options, current: i, onPick: onPick) { isOpen, toggleOpen in
      ListRow(text, onTap: options.isEmpty ? nil : toggleOpen) {
        AtMost(w: 220) { DropdownPill(text: options.isEmpty ? "Keine" : options[i], isOpen: isOpen, h: 36, pointSize: 14, textWeight: .medium, sidePadding: 14, gapWidth: 8, enabled: !options.isEmpty, onTap: toggleOpen) }
          .layoutPriority(1)
      }
    }
  }
}

/// As wide as the content, but never wider than [w].
struct AtMost: Layout {
  let w: Double
  private func availableSize(_ p: ProposedViewSize) -> ProposedViewSize { ProposedViewSize(width: min(p.width ?? w, w), height: p.height) }
  func sizeThatFits(proposal p: ProposedViewSize, subviews s: Subviews, cache: inout ()) -> CGSize { s.first?.sizeThatFits(availableSize(p)) ?? .zero }
  func placeSubviews(in r: CGRect, proposal p: ProposedViewSize, subviews s: Subviews, cache: inout ()) { s.first?.place(at: r.origin, proposal: ProposedViewSize(r.size)) }
}

/// Capsule with text and arrow, opens a list.
struct DropdownPill: View {
  let text: String
  let isOpen: Bool
  var h = 48.0
  var pointSize = 18.0
  var textWeight = FontWeight.semibold
  var sidePadding = 20.0
  var gapWidth = 16.0
  var chevron = true
  var enabled = true
  let onTap: () -> Void
  @Environment(\.palette) private var f

  var body: some View {
    let k = h - (h > 40 ? 16 : 8)
    GlassButton(label: text, enabled: enabled, onTap: {
      Haptics.selection()
      onTap()
    }) {
      HStack(spacing: gapWidth) {
        Text(text).disp(pointSize, textWeight, line: pointSize + 4).lineLimit(1)
        if chevron { ChevronCircle(isOpen: isOpen, size: k) }
      }
      .foregroundStyle(f.ink).padding(.leading, sidePadding).padding(.trailing, chevron ? (h - k) / 2 : sidePadding).frame(height: h)
    }
  }
}

/// Arrow in a circle, rotates when opened.
struct ChevronCircle: View {
  let isOpen: Bool
  var size = 28.0
  @Environment(\.palette) private var f
  var body: some View { Ic("chevD", size: size * 0.44).frame(width: size, height: size).background(f.a(0.12), in: Circle()).rotationEffect(.degrees(isOpen ? 180 : 0)).animation(Motion.quickFade, value: isOpen) }
}

/// Row with minus and plus.
struct StepperRow: View {
  let text: String
  let value: String
  let onStep: (Int) -> Void
  @Environment(\.palette) private var f

  init(_ text: String, _ value: String, onStep: @escaping (Int) -> Void) {
    self.text = text
    self.value = value
    self.onStep = onStep
  }

  var body: some View {
    ListRow(text) {
      GlassGroup(gapWidth: 8) {
        HStack(spacing: 0) {
          HoldRepeat(icon: "minus", label: "\(text) weniger", size: 36, ic: 14, start: 0.5, interval: 0.09) { onStep(-1) }
          Text(value).disp(14, .medium, line: 18, f.ink, monospacedDigits: true).frame(minWidth: 54)
          HoldRepeat(icon: "plus", label: "\(text) mehr", size: 36, ic: 14, start: 0.5, interval: 0.09) { onStep(1) }
        }
      }
      .background { Capsule().fill(f.a(0.10)).padding(2) }
    }
  }
}

/// Round button that keeps counting while held.
struct HoldRepeat: View {
  let icon: String
  let label: String
  var size = 52.0
  var ic: Double?
  var start = 0.5
  var interval = 0.18
  let performAction: () -> Void
  @State private var repeatTask: Task<Void, Never>?
  @State private var counted = false

  var body: some View {
    RoundButton(icon, label, size: size, ic: ic, onTap: { if !counted { performAction() } }, longPressed: { enabled in
      repeatTask?.cancel()
      guard enabled else { return }
      counted = false
      repeatTask = Task {
        await pause(start)
        while !Task.isCancelled {
          counted = true
          performAction()
          await pause(interval)
        }
      }
    })
    .onDisappear { repeatTask?.cancel() }
  }
}

/// Row that is selected as a whole (devices, seasons, sorting).
struct OptionRow: View {
  let text: String
  let sel: Bool
  var icon: String?
  var value: String?
  /// Leads to another view.
  var opensPage = false
  var onTap: (() -> Void)?
  @Environment(\.palette) private var f
  @Environment(\.innerRadius) private var innerRadius

  init(_ text: String, sel: Bool, icon: String? = nil, value: String? = nil, opensPage: Bool = false, onTap: (() -> Void)?) {
    self.text = text
    self.sel = sel
    self.icon = icon
    self.value = value
    self.opensPage = opensPage
    self.onTap = onTap
  }

  var body: some View {
    let d = sel ? Palette.okInk.opacity(0.7) : f.dim, r = min(innerRadius - 6, 25)
    Pressing(scale: 0.985, enabled: onTap != nil, picked: sel, onTap: {
      Haptics.selection()
      onTap?()
    }) {
      HStack(spacing: 12) {
        if let icon { Ic(icon, size: 22).foregroundStyle(d) }
        Text(text).txt(16, line: 21, sel ? Palette.okInk : f.ink).frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
        if let value { Text(value).txt(15, line: 20, d, monospacedDigits: true).lineLimit(1) }
        if opensPage { Ic("chevR", size: 14).foregroundStyle(d) }
      }
      .padding(.horizontal, 14).padding(.vertical, 5).frame(minHeight: 50)
      .background { RoundedRectangle(cornerRadius: r, style: .continuous).fill(sel ? Palette.ok : .clear) }
      .opacity(onTap == nil ? 0.45 : 1)
      .animation(Motion.quickFade, value: sel)
    }
    .padding(.horizontal, 6)
  }
}

/// Box around option rows, 6 points from the marker.
struct OptionBox<I: View>: View {
  var bottomInset = 14.0
  @ViewBuilder let contentView: I
  var body: some View { RowBox(pad: .bottomInset(bottomInset)) { VStack(spacing: 0) { contentView }.padding(.vertical, 6) } }
}

/// Round check mark for multiple selection.
struct CheckMark: View {
  let on: Bool
  @Environment(\.palette) private var f
  var body: some View {
    Circle().fill(on ? Palette.ok : .clear).strokeBorder(on ? Palette.ok : f.a(0.28), lineWidth: 2)
      .overlay { if on { Ic("check", size: 16).foregroundStyle(Palette.okInk) } }
      .frame(width: 28, height: 28).animation(Motion.quickFade, value: on)
  }
}

struct ChipBox: View {
  let names: [String]
  let cur: Int
  let onPick: (Int) -> Void
  var body: some View {
    GlassGroup(gapWidth: 8) { HStack(spacing: 8) { ForEach(Array(names.enumerated()), id: \.offset) { i, n in Chip(text: n, sel: i == cur) { onPick(i) } } } }
      .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.vertical, 10)
  }
}

struct PanelField: View {
  var label: String?
  @Binding var text: String
  var hint = ""
  var passwordText = false
  var auto = false
  var addressText = false
  var isSearch = false
  var h = 52.0
  var submitKey = SubmitLabel.done
  var contentType: UITextContentType?
  var onChange: (() -> Void)?
  var onDone: (() -> Void)?
  @FocusState private var focusField: Bool
  @Environment(\.palette) private var f

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      if let label { Text(label).txt(14, line: 20, f.dim).padding(.leading, 20).accessibilityHidden(true) }
      HStack(spacing: 10) {
        if isSearch { Ic("search", size: 19).foregroundStyle(f.ink).padding(.leading, 16) }
        Group {
          let p = Text(hint).foregroundStyle(f.a(0.5))
          if passwordText { SecureField("", text: $text, prompt: p) } else { TextField("", text: $text, prompt: p) }
        }
        .focused($focusField).txt(16, line: 21, f.ink).tint(f.ink).autocorrectionDisabled().textInputAutocapitalization(.never).keyboardType(addressText ? .URL : .default).textContentType(contentType).submitLabel(submitKey)
        .onSubmit { onDone?() }
        .onChange(of: text) { onChange?() }
        .accessibilityLabel(label ?? hint)
        .padding(.leading, isSearch ? 0 : 20)
        if isSearch, !text.isEmpty {
          Pressing(label: "Löschen", onTap: { text = "" }) { Ic("close", size: 13).foregroundStyle(f.ink).frame(width: 28, height: 28).background(f.a(0.16), in: Circle()).padding(10) }
        }
      }
      .padding(.trailing, isSearch && !text.isEmpty ? 0 : 20).frame(minHeight: h)
      .contentShape(Capsule())
      .onTapGesture { focusField = true }
      .glassSurface(Capsule(), darkGlass: f.dark)
    }
    .onAppear {
      guard auto else { return }
      // Only after the page transition, otherwise it stutters
      Task {
        await pause(0.45)
        focusField = true
      }
    }
  }
}
