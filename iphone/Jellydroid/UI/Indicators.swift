import SwiftUI

struct PairedSession: View {
  let ok: Bool
  @Environment(\.palette) private var f
  var body: some View {
    let c = ok ? f.okText : f.errorText
    HStack(spacing: 7) {
      Circle().fill(c).frame(width: 7, height: 7)
      Text(ok ? "Verbunden" : "Getrennt").txt(13, .mediumWeight, line: 17, c)
    }
    .padding(.horizontal, 11).frame(height: 28).background(ok ? Palette.okSurface : Palette.errorSurface, in: Capsule())
  }
}

struct EmptyState<I: View>: View {
  let icon: String
  let title: String
  @ViewBuilder let contentView: I
  @Environment(\.palette) private var f

  init(_ icon: String, _ title: String, @ViewBuilder contentView: () -> I) {
    self.icon = icon
    self.title = title
    self.contentView = contentView()
  }

  var body: some View {
    VStack(spacing: 14) {
      Ic(icon, size: 34).foregroundStyle(f.dim).frame(width: 84, height: 84).background(f.a(0.08), in: Circle())
      Text(title).disp(20, line: 26, f.ink).multilineTextAlignment(.center)
      contentView
    }
    .frame(maxWidth: .infinity).padding(EdgeInsets(top: 90, leading: 32, bottom: 0, trailing: 32))
  }
}
extension EmptyState where I == EmptyView {
  init(_ icon: String, _ title: String) { self.init(icon, title) { EmptyView() } }
}

struct Spinner: View {
  var size = 28.0
  var tone: Color?
  @Environment(\.palette) private var f
  var body: some View {
    TimelineView(.animation) { t in
      Circle().trim(from: 0, to: 0.75).stroke(tone ?? f.ink, style: StrokeStyle(lineWidth: size * 0.11, lineCap: .round)).padding(size * 0.055)
        .rotationEffect(.degrees(t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.8) / 0.8 * 360 - 90))
    }
    .frame(width: size, height: size).accessibilityLabel("Wird geladen")
  }
}

/// Spinner in the middle of a page that is still loading.
struct LoadingView: View {
  var topInset = 140.0
  var body: some View { Spinner().frame(maxWidth: .infinity).padding(.top, topInset) }
}

func avatarColor(_ name: String) -> Color {
  var h: UInt32 = 0
  for c in name.trimmingCharacters(in: .whitespaces).lowercased().unicodeScalars { h = h &* 31 &+ c.value }
  return Palette.avatars[Int(h % 8)]
}

/// Circle with an initial in a fixed color, covered by the photo if there is one.
struct Avatar: View {
  let name: String
  let size: Double
  var image: String?
  var twoLines = false

  init(_ name: String, _ size: Double, image: String? = nil, twoLines: Bool = false) {
    self.name = name
    self.size = size
    self.image = image
    self.twoLines = twoLines
  }

  var body: some View {
    let w = name.split(separator: " ")
    let t = w.isEmpty ? "?" : twoLines && w.count > 1 ? "\(w[0].prefix(1))\(w[w.count - 1].prefix(1))" : String(w[0].prefix(1))
    avatarColor(name)
      .overlay { Text(t.uppercased()).disp(size * 0.4, .semiboldWeight, .white).dynamicTypeSize(.large) }
      .overlay { if let image { RemoteImage(image, plain: .clear) } }
      .frame(width: size, height: size).clipShape(Circle())
  }
}

/// Thin progress line, for example below "Weiterschauen".
struct ProgressLine: View {
  let value: Double
  var tone: Color?
  var baseQuery: Color?
  var h = 4.0
  @Environment(\.palette) private var f

  init(_ value: Double, tone: Color? = nil, baseQuery: Color? = nil, h: Double = 4) {
    self.value = value
    self.tone = tone
    self.baseQuery = baseQuery
    self.h = h
  }

  var body: some View {
    GeometryReader { g in
      Capsule().fill(tone ?? f.ink).frame(width: g.size.width * min(1, max(0, value)))
    }
    .frame(height: h).background(baseQuery ?? f.a(0.22)).clipShape(Capsule()).accessibilityHidden(true)
  }
}

struct MarkerRow: View {
  let text: String
  var star = false
  @Environment(\.palette) private var f
  var body: some View { Text(star ? "★ \(text)" : text).txt(12.5, .mediumWeight, line: 16, star ? f.warmAccent : f.ink).padding(.horizontal, 9).frame(height: 24).background(f.a(0.12), in: Capsule()) }
}

/// Placeholder in the size of what is still loading. Put it inside Shimmer.
struct Block: View {
  var w: Double?
  let h: Double
  var r = 7.0
  @Environment(\.palette) private var f
  var body: some View { RoundedRectangle(cornerRadius: r, style: .continuous).fill(f.a(0.12)).frame(width: w.map { CGFloat($0) }, height: h).frame(maxWidth: w == nil ? .infinity : nil) }
}

/// Moves a bright streak across placeholders.
struct Shimmer<I: View>: View {
  @ViewBuilder let contentView: I
  @Environment(\.palette) private var f
  var body: some View {
    contentView.overlay {
      if !Motion.reducedMotion {
        TimelineView(.animation) { t in
          let v = t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.5) / 1.5
          LinearGradient(colors: [f.ink.opacity(0), f.ink.opacity(0.16), f.ink.opacity(0)], startPoint: UnitPoint(x: v * 2 - 1, y: 0.5), endPoint: UnitPoint(x: v * 2, y: 0.5))
        }
        .mask { contentView }
      }
    }
    .accessibilityElement(children: .ignore).accessibilityLabel("Wird geladen")
  }
}

/// Slider for position and volume. [thick] = no knob at rest.
struct TrackSlider: View {
  let value: Double
  var label = "Position"
  var thick = false
  var marks: [Double] = []
  var buffer = 0.0
  let onChange: (Double) -> Void
  let onEnd: (Double) -> Void
  @State private var dragValue: Double?
  @Environment(\.palette) private var f

  var body: some View {
    GeometryReader { g in
      let w = g.size.width, v = min(1, max(0, dragValue ?? value)), h = thick ? 10.0 : 6.0
      ZStack(alignment: .leading) {
        ZStack(alignment: .leading) {
          f.a(0.2)
          if buffer > 0 { f.a(0.22).frame(width: w * min(1, buffer)) }
          f.ink.frame(width: w * v)
          ForEach(marks, id: \.self) { m in Color.black.opacity(0.55).frame(width: 3).offset(x: w * m - 1.5) }
        }
        .frame(height: h).clipShape(Capsule())
        knob(w, v)
      }
      .frame(maxHeight: .infinity).contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 4).onChanged { d in
          let n = min(1, max(0, d.location.x / w))
          if dragValue == nil { withAnimation(Motion.springBack) { dragValue = n } } else { dragValue = n }
          onChange(n)
        }.onEnded { _ in
          guard let n = dragValue else { return }
          withAnimation(Motion.springBack) { dragValue = nil }
          onEnd(n)
        }
      )
      .onTapGesture { p in
        let n = min(1, max(0, p.x / w))
        onChange(n)
        onEnd(n)
      }
    }
    .frame(height: 44)
    .accessibilityElement().accessibilityLabel(label).accessibilityValue("\(Int((value * 100).rounded())) %")
    .accessibilityAdjustableAction { r in
      let n = min(1, max(0, value + (r == .increment ? 0.04 : -0.04)))
      onChange(n)
      onEnd(n)
    }
  }

  /// Like iOS 26: a white knob at rest, a glass lens while dragging.
  @ViewBuilder
  private func knob(_ w: Double, _ v: Double) -> some View {
    let x = min(max(-6, w - 30), max(-6, w * v - 18))
    if #available(iOS 26.0, *) {
      if dragValue != nil {
        Color.clear.frame(width: 36, height: 22).glassSurface(Capsule(), darkGlass: f.dark, clearGlass: true).scaleEffect(1.35).offset(x: x)
      } else if !thick {
        Capsule().fill(.white).shadow(color: .black.opacity(0.3), radius: 2, y: 1).frame(width: 36, height: 22).offset(x: x)
      }
    } else if !thick {
      Circle().fill(f.ink).frame(width: 16, height: 16).scaleEffect(dragValue == nil ? 1 : 1.4).offset(x: w * v - 8)
    }
  }
}

/// Lets list entries appear from below, one after another.
struct Entrance<I: View>: View {
  var index = 0
  @ViewBuilder let contentView: I
  @State private var exists = Motion.reducedMotion
  var body: some View {
    contentView.opacity(exists ? 1 : 0).offset(y: exists ? 0 : 8).onAppear { withAnimation(Motion.quickFade.delay(Double(min(index, 8)) * 0.04)) { exists = true } }
  }
}

/// Redraws its content twice per second, for running times.
struct SecondsTicker<I: View>: View {
  @ViewBuilder let contentView: () -> I
  var body: some View { TimelineView(.periodic(from: .now, by: 0.5)) { _ in contentView() } }
}
