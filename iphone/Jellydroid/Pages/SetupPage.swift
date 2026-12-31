import AVFoundation
import SwiftUI

/// Pairing through a link opened with the iPhone camera.
func pairUsing(_ l: PairLink) async {
  guard app.ready else {
    SetupFlow.pendingFlow?.takeOver(l)
    return
  }
  do {
    try await pairTv(l)
    selectTab(3)
    showToast("Fernseher verbunden")
  } catch { showToast(pairingError(error)) }
}

private func pairTv(_ l: PairLink) async throws {
  let p = Pairing(l.host, l.port)
  defer { p.close() }
  try await p.start(qr: true)
  try await p.prove(l.secret)
}

private func pairingError(_ e: Error) -> String {
  guard let e = e as? TvError, e.code == "wrong_code" else { return "Der Fernseher ist nicht erreichbar" }
  let n = e.left ?? 0
  return n == 0 ? "Der Code ist abgelaufen" : n == 1 ? "Falscher Code, noch 1 Versuch" : "Falscher Code, noch \(n) Versuche"
}

/// Takes over the accounts of the paired TV. The TV approves a Quick Connect code for that.
private func accountsFromTv() async throws {
  for _ in 0..<80 where !tv.connected { await pause(0.1) }
  if !tv.connected { throw TvError("closed") }
  let a = try await tv.call("accounts"), j = a["jellyfin"], s = a["seerr"]
  if let u = j["url"].str {
    try await app.jf.probe(u)
    let (code, secret) = try await app.jf.quickStart()
    _ = try await tv.call("approve", ["code": code])
    var ok = false
    for _ in 0..<10 {
      ok = try await app.jf.quickCheck(secret)
      if ok { break }
      await pause(0.5)
    }
    if !ok { throw TimeoutFailure() }
    try await app.jf.quickFinish(secret)
  }
  if let u = s["url"].str { app.seerr.adopt(u, s["cookie"].str ?? "", s["userId"].int ?? 0) }
}

/// Password of the last sign-in, in memory only, so Seerr does not ask for it again.
private var passwordText: String?

/// Signs in to Seerr: first without a password through Jellyfin, otherwise with the one just typed.
func signInToSeerr() async throws {
  do { try await app.seerr.loginWith(app.jf) } catch {
    if let passwordText { return try await app.seerr.login(app.jf.userName, passwordText) }
    let ok = await withCheckedContinuation { c in showSheet(onDismissed: { c.resume(returning: app.seerr.loggedIn) }) { SeerrPassword() } }
    if !ok { throw UserError("Nicht bei Seerr angemeldet") }
  }
}

private struct SeerrPassword: View {
  @State private var u = app.jf.userName
  @State private var p = ""
  @State private var busy = false

  var body: some View {
    SheetFrame("Bei Seerr anmelden") {
      VStack(spacing: 14) {
        PanelField(label: "Benutzer", text: $u, pressKey: .next, contentView: .username)
        PanelField(label: "Passwort", text: $p, passwordText: true, pressKey: .go, contentView: .password, onDone: { kickOff() })
        PillButton("Anmelden", icon: "check", primary: true, wide: true, busy: busy) { kickOff() }
      }
    }
  }

  private func kickOff() {
    if busy { return }
    busy = true
    Task {
      do {
        try await app.seerr.login(u.trimmingCharacters(in: .whitespaces), p)
        router.sheetItem = nil
      } catch { showToast(AppModel.failureText(error)) }
      busy = false
    }
  }
}

/// Setup flow.
@Observable
final class SetupFlow {
  static weak var pendingFlow: SetupFlow?
  let tvOnly: Bool

  /// 0 welcome, 1 to 5 the steps, 6 taken over from the TV.
  private(set) var k: Int
  var jf = app.jf.url
  var sr = app.seerr.url
  var u = ""
  var p = ""
  var includeJellyfin = true
  private(set) var busy = false
  private(set) var asOverlay = false
  var failureText: String?
  var isScanning = false

  init(tvOnly: Bool) {
    self.tvOnly = tvOnly
    k = tvOnly ? 4 : 0
  }

  func goTo(_ n: Int) {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    withAnimation(Motion.reducedMotion ? nil : Motion.quickFade) {
      k = n
      failureText = nil
    }
    busy = false
    AppWindow.rootController?.rebuild()
    if n == 4 { tv.finder.start() }
  }

  private func runReporting(_ f: @escaping () async throws -> Void, _ text: @escaping (Error) -> String) {
    if busy { return }
    busy = true
    failureText = nil
    Task {
      do { try await f() } catch {
        print("Einrichten: \(error)")
        failureText = text(error)
      }
      busy = false
    }
  }

  func proceed() {
    switch k {
    case 1:
      runReporting({ [self] in
        try await app.jf.probe(jf)
        jf = app.jf.url
        goTo(app.jf.loggedIn ? 3 : 2)
      }) { _ in "Unter der Adresse antwortet kein Jellyfin" }
    case 3:
      runReporting({ [self] in
        do { try await app.seerr.probe(sr) } catch { throw UserError("Unter der Adresse antwortet kein Seerr") }
        sr = app.seerr.url
        if includeJellyfin { try await signInToSeerr() } else { try await app.seerr.login(u.trimmingCharacters(in: .whitespaces), p) }
        goTo(tv.paired ? 5 : 4)
      }, AppModel.failureText)
    case 5:
      passwordText = nil
      withAnimation(Motion.quickFade) { app.finish() }
      AppWindow.rootController?.rebuild()
      Task { await app.refresh(force: true) }
    default: break
    }
  }

  func scanCode(asOverlay: Bool) {
    self.asOverlay = asOverlay
    withAnimation(Motion.smooth(0.32)) { isScanning = true }
  }

  /// [l] is the parsed link or nil for manual entry.
  func handleScan(_ l: PairLink?) {
    withAnimation(Motion.fadeOut) { isScanning = false }
    guard let l else { return goTo(4) }
    if asOverlay { return takeOver(l) }
    runReporting({ [self] in
      try await pairTv(l)
      didConnect()
    }, pairingError)
  }

  func takeOver(_ l: PairLink) {
    runReporting({ [self] in
      try await pairTv(l)
      try await accountsFromTv()
      goTo(6)
    }) { $0 is TvError ? pairingError($0) : AppModel.failureText($0) }
  }

  func didConnect() {
    Haptics.impact(.medium)
    if tvOnly {
      selectTab(3)
      showToast("Fernseher verbunden")
    } else if asOverlay {
      asOverlay = false
      busy = false
      runReporting({ [self] in
        try await accountsFromTv()
        goTo(6)
      }, AppModel.failureText)
    } else {
      goTo(5)
    }
  }

  func goBack() {
    if tvOnly { return router.present(nil) }
    if asOverlay, k == 4 {
      asOverlay = false
      return goTo(0)
    }
    goTo(k == 6 ? 0 : k == 3 && app.jf.loggedIn ? 1 : k - 1)
  }
}

struct SetupPage: View {
  private static let nameMap = ["", "Jellyfin", "Anmelden", "Seerr", "Fernseher", "Mitteilungen"]
  @State private var e: SetupFlow
  @Environment(\.palette) private var f

  init(tvOnly: Bool = false) { _e = State(initialValue: SetupFlow(tvOnly: tvOnly)) }

  var body: some View {
    ZStack {
      PageBackground()
      if e.k == 0 { welcomeStep.transition(.opacity) } else { stepSize.transition(.opacity) }
      if e.isScanning { ScanPage(e: e).transition(.opacity).zIndex(1) }
    }
    .foregroundStyle(f.ink)
    .dropdownLayer()
    .onAppear {
      if !e.tvOnly { SetupFlow.pendingFlow = e }
      if e.k == 4 { tv.finder.start() }
      AppWindow.rootController?.rebuild()
    }
  }

  private var stepSize: some View {
    VStack(alignment: .leading, spacing: 0) {
      ZStack {
        RoundButton("back", "Zurück", ic: 20) { e.goBack() }.offset(x: -10).frame(maxWidth: .infinity, alignment: .leading)
        if !e.tvOnly, e.k < 6 { StepDots(k: e.k) }
      }
      .frame(height: 60)
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Text(e.k == 6 ? "Vom Fernseher übernommen" : Self.nameMap[e.k]).disp(34, .boldWeight, line: 40, spacing: -0.03, f.ink).accessibilityAddTraits(.isHeader).padding(.top, 14).padding(.bottom, 24)
          contentView
          if let t = e.failureText { Text(t).txt(15, line: 20, f.errorText).padding(.top, 14) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .id(e.k).transition(.opacity)
      }
      .scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively).scrollBounceBehavior(.basedOnSize).scrollClipDisabled()
      footerBar.padding(.top, 12)
    }
    .frame(maxWidth: Metrics.narrow).padding(EdgeInsets(top: 0, leading: 24, bottom: 12, trailing: 24))
  }

  private var welcomeStep: some View {
    let n = Palette.night
    return ZStack(alignment: .bottom) {
      n.bg.ignoresSafeArea()
      Color.clear.overlay(alignment: .top) { Mosaic().padding(.horizontal, -60).padding(.top, -30) }.clipped().ignoresSafeArea()
      LinearGradient(stops: [.init(color: n.bg.opacity(0), location: 0), .init(color: n.bg.opacity(0), location: 0.2), .init(color: n.bg.opacity(0.75), location: 0.52), .init(color: n.bg, location: 0.72)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
      VStack(spacing: 0) {
        Text("Jellydroid").disp(50, .boldWeight, line: 56, spacing: -0.035, .white).padding(.bottom, 22)
        if let t = e.failureText { Text(t).txt(15, line: 20, n.errorText).multilineTextAlignment(.center).padding(.bottom, 14) }
        GlassGroup(gapWidth: 10) {
          VStack(spacing: 10) {
            PillButton("Einrichten", icon: "chevR", primary: true, wide: true, h: 54, enabled: !e.busy) { e.goTo(1) }
            PillButton("Vom Fernseher übernehmen", icon: "scan", wide: true, h: 54, busy: e.busy) { e.scanCode(asOverlay: true) }
          }
        }
      }
      .frame(maxWidth: Metrics.narrow).padding(EdgeInsets(top: 0, leading: 24, bottom: 20, trailing: 24))
    }
    .design(n)
  }

  private func tapped() { if e.failureText != nil { e.failureText = nil } }

  @ViewBuilder
  private var contentView: some View {
    @Bindable var e = e
    switch e.k {
    case 1:
      PanelField(label: "Adresse", text: $e.jf, hint: "https://", addressText: true, pressKey: .go, onChange: tapped) { e.proceed() }
    case 2: SignInForm { e.goTo(3) }
    case 3:
      PanelField(label: "Adresse", text: $e.sr, hint: "https://", addressText: true, pressKey: .go, onChange: tapped) { e.proceed() }
      RowBox(pad: .noInsets) { ToggleRow("Mit dem Jellyfin-Konto anmelden", e.includeJellyfin) { n in withAnimation(Motion.quickFade) { e.includeJellyfin = n } } }.padding(.top, 14)
      if !e.includeJellyfin {
        VStack(spacing: 14) {
          PanelField(label: "E-Mail oder Benutzer", text: $e.u, pressKey: .next, contentView: .username, onChange: tapped)
          PanelField(label: "Passwort", text: $e.p, passwordText: true, pressKey: .go, contentView: .password, onChange: tapped) { e.proceed() }
        }
        .padding(.top, 14).transition(.opacity)
      }
    case 4: TvPicker { e.didConnect() }
    case 5: NotificationSettings(allOf: false)
    default: takenOver
    }
  }

  @ViewBuilder
  private var takenOver: some View {
    let l = [app.jf.loggedIn ? ("Jellyfin", "play") : nil, app.seerr.loggedIn ? ("Seerr", "plus") : nil, ("Fernseher \(tv.name)", "tv")].compactMap { $0 }
    ForEach(Array(l.enumerated()), id: \.offset) { i, x in
      Entrance(index: i) {
        HStack(spacing: 14) {
          Ic("check", size: 20).foregroundStyle(Palette.okInk).frame(width: 44, height: 44).background(Palette.ok, in: Circle())
          Text(x.0).disp(17, line: 22, f.ink).frame(maxWidth: .infinity, alignment: .leading)
          Ic(x.1, size: 20).foregroundStyle(f.dim)
        }
        .padding(.leading, 12).padding(.trailing, 20).frame(minHeight: 68).background(f.a(0.08), in: RoundedRectangle(cornerRadius: 34))
      }
      .padding(.bottom, 12)
    }
  }

  private var footerBar: some View {
    func isBlank(_ s: String) -> Bool { s.trimmingCharacters(in: .whitespaces).isEmpty }
    let isMissing = e.k == 1 ? isBlank(e.jf) : e.k == 3 && (isBlank(e.sr) || (!e.includeJellyfin && isBlank(e.u)))
    return GlassGroup(gapWidth: 10) {
      VStack(spacing: 10) {
        switch e.k {
        case 1, 3: PillButton("Weiter", icon: "chevR", primary: true, wide: true, h: 54, busy: e.busy, enabled: !isMissing) { e.proceed() }
        case 5: PillButton("Fertig", icon: "check", primary: true, wide: true, h: 54) { e.proceed() }
        case 6: PillButton("Weiter", icon: "chevR", primary: true, wide: true, h: 54) { e.goTo(app.jf.loggedIn ? 5 : 1) }
        case 4: PillButton("QR-Code scannen", icon: "scan", primary: true, wide: true, h: 54, busy: e.busy) { e.scanCode(asOverlay: e.asOverlay) }
        default: EmptyView()
        }
        if e.k == 3 || e.k == 4, !e.tvOnly, !e.asOverlay { PillButton("Überspringen", wide: true, h: 54) { e.goTo(e.k == 3 && tv.paired ? 5 : e.k + 1) } }
      }
    }
  }
}

/// Dots connected by a line, finished ones are green.
private struct StepDots: View {
  let k: Int
  @Environment(\.palette) private var f
  var body: some View {
    HStack(spacing: 0) {
      ForEach(1..<6, id: \.self) { i in
        if i > 1 { Rectangle().fill(i <= k ? Palette.ok : f.a(0.22)).frame(width: 20, height: 2) }
        Circle().fill(i < k ? Palette.ok : i == k ? f.ink : f.a(0.22)).frame(width: 9, height: 9).background { if i == k { Circle().fill(f.a(0.18)).padding(-4) } }
      }
    }
    .accessibilityElement(children: .ignore).accessibilityLabel("Schritt \(k) von 5")
  }
}

private struct AboutPage: View {
  let text: String
  @Environment(\.palette) private var f
  init(_ text: String) { self.text = text }
  var body: some View { Text(text).disp(16, line: 20, f.ink).padding(.bottom, 10) }
}

private struct Discovery: View {
  let title: String, sub: String, icon: String
  let onTap: () -> Void
  @Environment(\.palette) private var f
  var body: some View {
    GlassButton(label: "\(title), \(sub)", r: 26, onTap: onTap) {
      HStack(spacing: 14) {
        Ic(icon, size: 22).foregroundStyle(f.ink)
        VStack(alignment: .leading, spacing: 0) {
          Text(title).disp(16, line: 21, f.ink)
          Text(sub).txt(13, line: 18, f.dim)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        Ic("chevR", size: 14).foregroundStyle(f.a(0.5))
      }
      .padding(.horizontal, 18).frame(minHeight: 72)
    }
    .padding(.bottom, 10)
  }
}

private struct Mosaic: View {
  private static let b = ["polarlicht", "neon", "meer", "weltall", "herbst", "berge", "canyon", "wald", "stadt", "see", "schnee", "wueste"]
  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      ForEach(0..<3, id: \.self) { s in
        VStack(spacing: 12) {
          ForEach(Array(stride(from: s, to: 12, by: 3)), id: \.self) { i in SamplePhoto(Self.b[i]).aspectRatio(16 / 11, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous)) }
        }
        .padding(.top, s == 1 ? 34 : 0)
      }
    }
    .rotationEffect(.degrees(-7)).accessibilityHidden(true)
  }
}

/// Jellyfin sign-in with Quick Connect or password.
struct SignInForm: View {
  let onDone: () -> Void
  @State private var u: String
  @State private var p = ""
  @State private var authMode = 0
  @State private var code: String?
  @State private var failureText: String?
  @State private var busy = false
  @Environment(\.palette) private var f

  init(accountName: String = "", onDone: @escaping () -> Void) {
    self.onDone = onDone
    _u = State(initialValue: accountName)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      SegmentSwitch(names: ["Quick Connect", "Passwort"], current: authMode) { authMode = $0 }
      if authMode == 0 { quick } else { form }
    }
    .task { await pollCode() }
  }

  private var quick: some View {
    VStack(spacing: 18) {
      if let code { CodeField(code: code) } else { Spinner().frame(height: 62) }
      Text("Jellyfin öffnen › Profil › Quick Connect").txt(15, line: 20, f.dim).multilineTextAlignment(.center)
      PillButton("Code kopieren", enabled: code != nil) {
        UIPasteboard.general.string = code
        showToast("Code kopiert")
      }
    }
    .frame(maxWidth: .infinity).padding(.top, 34)
  }

  private var form: some View {
    VStack(alignment: .leading, spacing: 14) {
      PanelField(label: "Benutzer", text: $u, pressKey: .next, contentView: .username, onChange: { failureText = nil })
      PanelField(label: "Passwort", text: $p, passwordText: true, pressKey: .go, contentView: .password, onChange: { failureText = nil }) { kickOff() }
      if let failureText { Text(failureText).txt(15, line: 20, f.errorText) }
      PillButton("Anmelden", icon: "chevR", primary: true, wide: true, h: 54, busy: busy, enabled: !u.trimmingCharacters(in: .whitespaces).isEmpty) { kickOff() }.padding(.top, 6)
    }
    .padding(.top, 20)
  }

  /// Asks every two seconds whether the code is approved. An expired one is renewed.
  private func pollCode() async {
    while !Task.isCancelled {
      let secret: String
      do {
        let q = try await app.jf.quickStart()
        code = q.code
        secret = q.secret
      } catch {
        // Turned off on the server
        if !Task.isCancelled { authMode = 1 }
        return
      }
      while !Task.isCancelled {
        await pause(2)
        if Task.isCancelled { return }
        do {
          guard try await app.jf.quickCheck(secret) else { continue }
          try await app.jf.quickFinish(secret)
          Haptics.impact(.medium)
          return onDone()
        } catch is HttpError { break } catch {}
      }
    }
  }

  private func kickOff() {
    let n = u.trimmingCharacters(in: .whitespaces)
    if busy || n.isEmpty { return }
    busy = true
    failureText = nil
    Task {
      do {
        try await app.jf.login(n, p)
        passwordText = p
        onDone()
      } catch { failureText = AppModel.failureText(error) }
      busy = false
    }
  }
}

struct SignInPage: View {
  let accountName: String
  @Environment(\.dismiss) private var goBack
  var body: some View {
    ScrollPage(narrow: true) {
      SubpageHeader("Anmelden")
      SignInForm(accountName: accountName) {
        Task { await app.refresh(force: true) }
        goBack()
        showToast("Angemeldet als \(app.jf.userName)")
      }
      .padding(.horizontal, 20)
    }
  }
}

/// Six characters in boxes, the next one is outlined while typing.
struct CodeField: View {
  let code: String
  var entry = false
  @Environment(\.palette) private var f
  var body: some View {
    let z = Array(code), form = RoundedRectangle(cornerRadius: 18, style: .continuous)
    HStack(spacing: 8) {
      ForEach(0..<6, id: \.self) { i in
        let isCurrentBox = entry && i == z.count
        Text(i < z.count ? String(z[i]) : " ").disp(28, .boldWeight, line: 34, f.ink).frame(maxWidth: 48).frame(height: 62)
          .background { form.fill(f.a(0.10)).strokeBorder(isCurrentBox ? f.ink : f.a(0.14), lineWidth: isCurrentBox ? 2 : 1) }.padding(.leading, i == 3 ? 10 : 0)
      }
    }
    .dynamicTypeSize(.large).frame(maxWidth: .infinity)
    .accessibilityElement(children: .ignore).accessibilityLabel(z.map(String.init).joined(separator: " "))
  }
}

/// TVs on the home network, then the keypad for the code.
private struct TvPicker: View {
  let onDone: () -> Void
  @State private var p: Pairing?
  @State private var code = ""
  @State private var failureText: String?
  @State private var busy = false
  @Environment(\.palette) private var f
  private static let characterSet = Array("123456789ABCDEF0").map(String.init)

  var body: some View {
    VStack(alignment: .leading, spacing: 0) { if p != nil { keyPad } else { listView } }.onDisappear { p?.close() }
  }

  @ViewBuilder
  private var errorLine: some View { if let failureText { Text(failureText).txt(15, line: 20, f.errorText).multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.top, 16) } }

  private var keyPad: some View {
    VStack(alignment: .leading, spacing: 0) {
      AboutPage("Code vom Fernseher").padding(.top, 6)
      CodeField(code: code, entry: true).padding(.top, 24)
      errorLine
      GlassGroup(gapWidth: 10) {
        VStack(spacing: 10) {
          LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) { ForEach(Self.characterSet, id: \.self) { c in CharacterKey(text: c, label: c) { pressKey(c) } } }
          CharacterKey(label: "Löschen", h: 48) { pressKey("<") }
        }
      }
      .padding(.top, 24)
    }
  }

  private var listView: some View {
    let l = tv.finder.found
    return VStack(alignment: .leading, spacing: 0) {
      AboutPage(l.isEmpty ? "Sucht im Heimnetz" : "Im Heimnetz gefunden").padding(.top, 6)
      if l.isEmpty { Spinner().frame(maxWidth: .infinity).padding(.vertical, 24) }
      ForEach(l, id: \.self) { t in Discovery(title: t.name, sub: "Jellydroid" + (t.attrs["ver"].map { " V\($0)" } ?? ""), icon: "tv") { Task { await openConnection(t) } } }
      errorLine
    }
  }

  private func openConnection(_ t: Found) async {
    if busy { return }
    busy = true
    failureText = nil
    let n = Pairing(t.host, t.port)
    do {
      try await n.start(qr: false)
      code = ""
      p = n
    } catch {
      n.close()
      failureText = pairingError(error)
    }
    busy = false
  }

  private func pressKey(_ c: String) {
    if busy { return }
    Haptics.prefs()
    failureText = nil
    if c == "<" { code = String(code.dropLast()) } else { code += c }
    guard code.count >= 6, let p else { return }
    busy = true
    Task {
      do {
        try await p.prove(code)
        self.p = nil
        onDone()
      } catch {
        code = ""
        failureText = pairingError(error)
        if (error as? TvError)?.code != "wrong_code" || ((error as? TvError)?.left ?? 0) == 0 {
          p.close()
          self.p = nil
        }
      }
      busy = false
    }
  }
}

/// Camera for the QR code on the TV.
private struct ScanPage: View {
  let e: SetupFlow
  @State private var permitted = true
  @State private var cameraReady = false

  var body: some View {
    ZStack {
      Color.black.ignoresSafeArea()
      if permitted { CameraPreview(handleLink: handleLink).ignoresSafeArea() } else { Text("Kein Zugriff auf die Kamera").disp(17, line: 22, .white) }
      Corners().stroke(.white, style: StrokeStyle(lineWidth: 4, lineCap: .round)).frame(width: 250, height: 250).accessibilityHidden(true)
      VStack(spacing: 14) {
        FullScreenHeader("QR-Code scannen") { withAnimation(Motion.fadeOut) { e.isScanning = false } }
        Spacer()
        Text("Am Fernseher: Launcher Konfiguration › Handy verbinden").txt(15, line: 20, .white.opacity(0.85)).multilineTextAlignment(.center)
        PillButton("Code eingeben", icon: "keyb", picture: true) { e.handleScan(nil) }
      }
      .padding(EdgeInsets(top: 0, leading: 24, bottom: 20, trailing: 24))
    }
    .design(.night)
    .task { permitted = await AVCaptureDevice.requestAccess(for: .video) && AVCaptureDevice.default(for: .video) != nil }
  }

  private func handleLink(_ s: String) {
    guard !cameraReady, let l = PairLink.parse(s) else { return }
    cameraReady = true
    Haptics.impact(.medium)
    e.handleScan(l)
  }
}

private nonisolated struct Corners: Shape {
  func path(in r: CGRect) -> Path {
    var p = Path()
    for i in 0..<4 {
      var e = Path()
      e.move(to: CGPoint(x: 2, y: 52))
      e.addLine(to: CGPoint(x: 2, y: 28))
      e.addArc(center: CGPoint(x: 28, y: 28), radius: 26, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
      e.addLine(to: CGPoint(x: 52, y: 2))
      p.addPath(e, transform: CGAffineTransform(translationX: r.midX, y: r.midY).rotated(by: Double(i) * .pi / 2).translatedBy(x: -r.width / 2, y: -r.height / 2))
    }
    return p
  }
}

private struct CameraPreview: UIViewRepresentable {
  let handleLink: (String) -> Void

  final class PlayerSurface: UIView, AVCaptureMetadataOutputObjectsDelegate {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    nonisolated(unsafe) private let captureSession = AVCaptureSession()
    private let workQueue = DispatchQueue(label: "de.jellydroid.camera")
    var handleLink: ((String) -> Void)?

    func startSession() {
      guard let g = AVCaptureDevice.default(for: .video), let cameraInput = try? AVCaptureDeviceInput(device: g), captureSession.canAddInput(cameraInput) else { return }
      let metadataOut = AVCaptureMetadataOutput()
      captureSession.addInput(cameraInput)
      captureSession.addOutput(metadataOut)
      metadataOut.setMetadataObjectsDelegate(self, queue: .main)
      metadataOut.metadataObjectTypes = metadataOut.availableMetadataObjectTypes.filter { $0 == .qr }
      if let l = layer as? AVCaptureVideoPreviewLayer {
        l.session = captureSession
        l.videoGravity = .resizeAspectFill
      }
      workQueue.async { [self] in captureSession.startRunning() }
    }
    func haltSession() { workQueue.async { [self] in captureSession.stopRunning() } }

    nonisolated func metadataOutput(_ o: AVCaptureMetadataOutput, didOutput l: [AVMetadataObject], from c: AVCaptureConnection) {
      let t = l.compactMap { ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }
      MainActor.assumeIsolated { t.forEach { handleLink?($0) } }
    }
  }

  func makeUIView(context: Context) -> PlayerSurface {
    let v = PlayerSurface()
    v.handleLink = handleLink
    v.startSession()
    return v
  }
  func updateUIView(_ v: PlayerSurface, context: Context) { v.handleLink = handleLink }
  static func dismantleUIView(_ v: PlayerSurface, coordinator: ()) { v.haltSession() }
}
