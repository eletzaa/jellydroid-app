import SwiftUI

/// Short toast above the tab bar. It lives in its own window so it is visible above sheets too.
func showToast(_ text: String) { ToastCenter.onlyInstance.present(text) }

@Observable
private final class ToastCenter {
  static let onlyInstance = ToastCenter()
  private(set) var text: String?
  @ObservationIgnored private var overlayWindow: UIWindow?
  @ObservationIgnored private var timerTask: Task<Void, Never>?

  func present(_ t: String) {
    guard let activeScene = AppWindow.activeScene else { return }
    if overlayWindow?.windowScene !== activeScene {
      let w = UIWindow(windowScene: activeScene), c = UIHostingController(rootView: RemoteImage())
      c.view.backgroundColor = .clear
      w.rootViewController = c
      w.windowLevel = .statusBar + 1
      w.isUserInteractionEnabled = false
      overlayWindow = w
    }
    overlayWindow?.isHidden = false
    timerTask?.cancel()
    withAnimation(Motion.quickFade) { text = t }
    UIAccessibility.post(notification: .announcement, argument: t)
    timerTask = Task {
      await pause(2.6)
      if Task.isCancelled { return }
      withAnimation(Motion.fadeOut) { text = nil }
      await pause(0.3)
      if !Task.isCancelled { overlayWindow?.isHidden = true }
    }
  }

  private struct RemoteImage: View {
    var body: some View {
      GeometryReader { g in
        VStack {
          Spacer()
          if let t = ToastCenter.onlyInstance.text {
            Text(t).txt(14, line: 19, .white).multilineTextAlignment(.center).padding(.horizontal, 20).padding(.vertical, 12)
              .glassSurface(22, darkGlass: true, mediaKind: .picture).environment(\.colorScheme, .dark)
              .id(t).transition(.opacity.combined(with: .offset(y: 14)))
          }
        }
        .frame(maxWidth: .infinity).padding(.horizontal, 24).padding(.bottom, g.size.height < 500 ? 70 : 148)
      }
    }
  }
}
