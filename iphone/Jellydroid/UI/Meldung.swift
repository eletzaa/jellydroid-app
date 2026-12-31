import SwiftUI

/// Kurze Meldung über der Leiste. Sie liegt in einem eigenen Fenster, damit sie auch über Blättern zu sehen ist.
func meldung(_ text: String) { Meldungen.hier.zeige(text) }

@Observable
private final class Meldungen {
  static let hier = Meldungen()
  private(set) var text: String?
  @ObservationIgnored private var fenster: UIWindow?
  @ObservationIgnored private var uhr: Task<Void, Never>?

  func zeige(_ t: String) {
    guard let szene = Fenster.szene else { return }
    if fenster?.windowScene !== szene {
      let w = UIWindow(windowScene: szene), c = UIHostingController(rootView: Bild())
      c.view.backgroundColor = .clear
      w.rootViewController = c
      w.windowLevel = .statusBar + 1
      w.isUserInteractionEnabled = false
      fenster = w
    }
    fenster?.isHidden = false
    uhr?.cancel()
    withAnimation(Zeit.kurz) { text = t }
    UIAccessibility.post(notification: .announcement, argument: t)
    uhr = Task {
      await pause(2.6)
      if Task.isCancelled { return }
      withAnimation(Zeit.raus) { text = nil }
      await pause(0.3)
      if !Task.isCancelled { fenster?.isHidden = true }
    }
  }

  private struct Bild: View {
    var body: some View {
      GeometryReader { g in
        VStack {
          Spacer()
          if let t = Meldungen.hier.text {
            Text(t).txt(14, line: 19, .white).multilineTextAlignment(.center).padding(.horizontal, 20).padding(.vertical, 12)
              .glas(22, dunkel: true, art: .bild).environment(\.colorScheme, .dark)
              .id(t).transition(.opacity.combined(with: .offset(y: 14)))
          }
        }
        .frame(maxWidth: .infinity).padding(.horizontal, 24).padding(.bottom, g.size.height < 500 ? 70 : 148)
      }
    }
  }
}
