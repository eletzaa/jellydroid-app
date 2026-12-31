import AVFoundation
import SwiftUI

/// Koppeln über einen Link, den die Kamera des iPhones geöffnet hat.
func koppelnMit(_ l: PairLink) async {
  guard app.ready else {
    Einrichtung.offen?.uebernehmen(l)
    return
  }
  do {
    try await koppeln(l)
    zuReiter(3)
    meldung("Fernseher verbunden")
  } catch { meldung(koppelFehler(error)) }
}

private func koppeln(_ l: PairLink) async throws {
  let p = Pairing(l.host, l.port)
  defer { p.close() }
  try await p.start(qr: true)
  try await p.prove(l.secret)
}

private func koppelFehler(_ e: Error) -> String {
  guard let e = e as? TvError, e.code == "wrong_code" else { return "Der Fernseher ist nicht erreichbar" }
  let n = e.left ?? 0
  return n == 0 ? "Der Code ist abgelaufen" : n == 1 ? "Falscher Code, noch 1 Versuch" : "Falscher Code, noch \(n) Versuche"
}

/// Übernimmt die Konten des gekoppelten Fernsehers. Der Fernseher bestätigt dafür einen Quick-Connect-Code.
private func kontenVomFernseher() async throws {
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
    if !ok { throw Zeitablauf() }
    try await app.jf.quickFinish(secret)
  }
  if let u = s["url"].str { app.seerr.adopt(u, s["cookie"].str ?? "", s["userId"].int ?? 0) }
}

/// Passwort der letzten Anmeldung, nur im Arbeitsspeicher, damit Seerr nicht noch einmal danach fragt.
private var passwort: String?

/// Meldet bei Seerr an: zuerst ohne Passwort über Jellyfin, sonst mit dem eben getippten.
func seerrAnmelden() async throws {
  do { try await app.seerr.loginWith(app.jf) } catch {
    if let passwort { return try await app.seerr.login(app.jf.userName, passwort) }
    let ok = await withCheckedContinuation { c in zeigeBlatt(onWeg: { c.resume(returning: app.seerr.loggedIn) }) { SeerrPasswort() } }
    if !ok { throw Fehler("Nicht bei Seerr angemeldet") }
  }
}

private struct SeerrPasswort: View {
  @State private var u = app.jf.userName
  @State private var p = ""
  @State private var busy = false

  var body: some View {
    Blattrahmen("Bei Seerr anmelden") {
      VStack(spacing: 14) {
        Feld(label: "Benutzer", text: $u, taste: .next, inhalt: .username)
        Feld(label: "Passwort", text: $p, passwort: true, taste: .go, inhalt: .password, onDone: { los() })
        Knopf("Anmelden", icon: "check", primary: true, wide: true, busy: busy) { los() }
      }
    }
  }

  private func los() {
    if busy { return }
    busy = true
    Task {
      do {
        try await app.seerr.login(u.trimmingCharacters(in: .whitespaces), p)
        wege.blatt = nil
      } catch { meldung(AppModell.fehler(error)) }
      busy = false
    }
  }
}

/// Ablauf der Einrichtung.
@Observable
final class Einrichtung {
  static weak var offen: Einrichtung?
  let nurTv: Bool

  /// 0 Willkommen, 1 bis 5 die Schritte, 6 vom Fernseher übernommen.
  private(set) var k: Int
  var jf = app.jf.url
  var sr = app.seerr.url
  var u = ""
  var p = ""
  var mitJf = true
  private(set) var busy = false
  private(set) var ueber = false
  var fehler: String?
  var scannt = false

  init(nurTv: Bool) {
    self.nurTv = nurTv
    k = nurTv ? 4 : 0
  }

  func zu(_ n: Int) {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    withAnimation(Zeit.ruhig ? nil : Zeit.kurz) {
      k = n
      fehler = nil
    }
    busy = false
    Fenster.wurzel?.neu()
    if n == 4 { tv.finder.start() }
  }

  private func mit(_ f: @escaping () async throws -> Void, _ text: @escaping (Error) -> String) {
    if busy { return }
    busy = true
    fehler = nil
    Task {
      do { try await f() } catch {
        print("Einrichten: \(error)")
        fehler = text(error)
      }
      busy = false
    }
  }

  func weiter() {
    switch k {
    case 1:
      mit({ [self] in
        try await app.jf.probe(jf)
        jf = app.jf.url
        zu(app.jf.loggedIn ? 3 : 2)
      }) { _ in "Unter der Adresse antwortet kein Jellyfin" }
    case 3:
      mit({ [self] in
        do { try await app.seerr.probe(sr) } catch { throw Fehler("Unter der Adresse antwortet kein Seerr") }
        sr = app.seerr.url
        if mitJf { try await seerrAnmelden() } else { try await app.seerr.login(u.trimmingCharacters(in: .whitespaces), p) }
        zu(tv.paired ? 5 : 4)
      }, AppModell.fehler)
    case 5:
      passwort = nil
      withAnimation(Zeit.kurz) { app.finish() }
      Fenster.wurzel?.neu()
      Task { await app.refresh(force: true) }
    default: break
    }
  }

  func scanne(ueber: Bool) {
    self.ueber = ueber
    withAnimation(Zeit.weich(0.32)) { scannt = true }
  }

  /// [l] ist der gelesene Link oder nil für die Eingabe von Hand.
  func gescannt(_ l: PairLink?) {
    withAnimation(Zeit.raus) { scannt = false }
    guard let l else { return zu(4) }
    if ueber { return uebernehmen(l) }
    mit({ [self] in
      try await koppeln(l)
      verbunden()
    }, koppelFehler)
  }

  func uebernehmen(_ l: PairLink) {
    mit({ [self] in
      try await koppeln(l)
      try await kontenVomFernseher()
      zu(6)
    }) { $0 is TvError ? koppelFehler($0) : AppModell.fehler($0) }
  }

  func verbunden() {
    Haptik.stoss(.medium)
    if nurTv {
      zuReiter(3)
      meldung("Fernseher verbunden")
    } else if ueber {
      ueber = false
      busy = false
      mit({ [self] in
        try await kontenVomFernseher()
        zu(6)
      }, AppModell.fehler)
    } else {
      zu(5)
    }
  }

  func zurueck() {
    if nurTv { return wege.zeige(nil) }
    if ueber, k == 4 {
      ueber = false
      return zu(0)
    }
    zu(k == 6 ? 0 : k == 3 && app.jf.loggedIn ? 1 : k - 1)
  }
}

struct EinrichtenSeite: View {
  private static let namen = ["", "Jellyfin", "Anmelden", "Seerr", "Fernseher", "Mitteilungen"]
  @State private var e: Einrichtung
  @Environment(\.farben) private var f

  init(nurTv: Bool = false) { _e = State(initialValue: Einrichtung(nurTv: nurTv)) }

  var body: some View {
    ZStack {
      Grund()
      if e.k == 0 { willkommen.transition(.opacity) } else { schritt.transition(.opacity) }
      if e.scannt { ScanSeite(e: e).transition(.opacity).zIndex(1) }
    }
    .foregroundStyle(f.ink)
    .listenebene()
    .onAppear {
      if !e.nurTv { Einrichtung.offen = e }
      if e.k == 4 { tv.finder.start() }
      Fenster.wurzel?.neu()
    }
  }

  private var schritt: some View {
    VStack(alignment: .leading, spacing: 0) {
      ZStack {
        Rund("back", "Zurück", ic: 20) { e.zurueck() }.offset(x: -10).frame(maxWidth: .infinity, alignment: .leading)
        if !e.nurTv, e.k < 6 { Schritte(k: e.k) }
      }
      .frame(height: 60)
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Text(e.k == 6 ? "Vom Fernseher übernommen" : Self.namen[e.k]).disp(34, .fett, line: 40, spacing: -0.03, f.ink).accessibilityAddTraits(.isHeader).padding(.top, 14).padding(.bottom, 24)
          inhalt
          if let t = e.fehler { Text(t).txt(15, line: 20, f.erText).padding(.top, 14) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .id(e.k).transition(.opacity)
      }
      .scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively).scrollBounceBehavior(.basedOnSize).scrollClipDisabled()
      unten.padding(.top, 12)
    }
    .frame(maxWidth: Mass.schmal).padding(EdgeInsets(top: 0, leading: 24, bottom: 12, trailing: 24))
  }

  private var willkommen: some View {
    let n = Farben.nacht
    return ZStack(alignment: .bottom) {
      n.bg.ignoresSafeArea()
      Color.clear.overlay(alignment: .top) { Mosaik().padding(.horizontal, -60).padding(.top, -30) }.clipped().ignoresSafeArea()
      LinearGradient(stops: [.init(color: n.bg.opacity(0), location: 0), .init(color: n.bg.opacity(0), location: 0.2), .init(color: n.bg.opacity(0.75), location: 0.52), .init(color: n.bg, location: 0.72)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
      VStack(spacing: 0) {
        Text("Jellydroid").disp(50, .fett, line: 56, spacing: -0.035, .white).padding(.bottom, 22)
        if let t = e.fehler { Text(t).txt(15, line: 20, n.erText).multilineTextAlignment(.center).padding(.bottom, 14) }
        GlasGruppe(abstand: 10) {
          VStack(spacing: 10) {
            Knopf("Einrichten", icon: "chevR", primary: true, wide: true, h: 54, an: !e.busy) { e.zu(1) }
            Knopf("Vom Fernseher übernehmen", icon: "scan", wide: true, h: 54, busy: e.busy) { e.scanne(ueber: true) }
          }
        }
      }
      .frame(maxWidth: Mass.schmal).padding(EdgeInsets(top: 0, leading: 24, bottom: 20, trailing: 24))
    }
    .design(n)
  }

  private func getippt() { if e.fehler != nil { e.fehler = nil } }

  @ViewBuilder
  private var inhalt: some View {
    @Bindable var e = e
    switch e.k {
    case 1:
      Feld(label: "Adresse", text: $e.jf, hint: "https://", adresse: true, taste: .go, onChange: getippt) { e.weiter() }
    case 2: AnmeldeForm { e.zu(3) }
    case 3:
      Feld(label: "Adresse", text: $e.sr, hint: "https://", adresse: true, taste: .go, onChange: getippt) { e.weiter() }
      Kasten(pad: .null) { Schalter("Mit dem Jellyfin-Konto anmelden", e.mitJf) { n in withAnimation(Zeit.kurz) { e.mitJf = n } } }.padding(.top, 14)
      if !e.mitJf {
        VStack(spacing: 14) {
          Feld(label: "E-Mail oder Benutzer", text: $e.u, taste: .next, inhalt: .username, onChange: getippt)
          Feld(label: "Passwort", text: $e.p, passwort: true, taste: .go, inhalt: .password, onChange: getippt) { e.weiter() }
        }
        .padding(.top, 14).transition(.opacity)
      }
    case 4: TvWahl { e.verbunden() }
    case 5: MitteilungenListe(alle: false)
    default: uebernommen
    }
  }

  @ViewBuilder
  private var uebernommen: some View {
    let l = [app.jf.loggedIn ? ("Jellyfin", "play") : nil, app.seerr.loggedIn ? ("Seerr", "plus") : nil, ("Fernseher \(tv.name)", "tv")].compactMap { $0 }
    ForEach(Array(l.enumerated()), id: \.offset) { i, x in
      Auftritt(index: i) {
        HStack(spacing: 14) {
          Ic("check", size: 20).foregroundStyle(Farben.okInk).frame(width: 44, height: 44).background(Farben.ok, in: Circle())
          Text(x.0).disp(17, line: 22, f.ink).frame(maxWidth: .infinity, alignment: .leading)
          Ic(x.1, size: 20).foregroundStyle(f.dim)
        }
        .padding(.leading, 12).padding(.trailing, 20).frame(minHeight: 68).background(f.a(0.08), in: RoundedRectangle(cornerRadius: 34))
      }
      .padding(.bottom, 12)
    }
  }

  private var unten: some View {
    func leer(_ s: String) -> Bool { s.trimmingCharacters(in: .whitespaces).isEmpty }
    let fehlt = e.k == 1 ? leer(e.jf) : e.k == 3 && (leer(e.sr) || (!e.mitJf && leer(e.u)))
    return GlasGruppe(abstand: 10) {
      VStack(spacing: 10) {
        switch e.k {
        case 1, 3: Knopf("Weiter", icon: "chevR", primary: true, wide: true, h: 54, busy: e.busy, an: !fehlt) { e.weiter() }
        case 5: Knopf("Fertig", icon: "check", primary: true, wide: true, h: 54) { e.weiter() }
        case 6: Knopf("Weiter", icon: "chevR", primary: true, wide: true, h: 54) { e.zu(app.jf.loggedIn ? 5 : 1) }
        case 4: Knopf("QR-Code scannen", icon: "scan", primary: true, wide: true, h: 54, busy: e.busy) { e.scanne(ueber: e.ueber) }
        default: EmptyView()
        }
        if e.k == 3 || e.k == 4, !e.nurTv, !e.ueber { Knopf("Überspringen", wide: true, h: 54) { e.zu(e.k == 3 && tv.paired ? 5 : e.k + 1) } }
      }
    }
  }
}

/// Punkte mit Linie dazwischen, erledigte sind grün.
private struct Schritte: View {
  let k: Int
  @Environment(\.farben) private var f
  var body: some View {
    HStack(spacing: 0) {
      ForEach(1..<6, id: \.self) { i in
        if i > 1 { Rectangle().fill(i <= k ? Farben.ok : f.a(0.22)).frame(width: 20, height: 2) }
        Circle().fill(i < k ? Farben.ok : i == k ? f.ink : f.a(0.22)).frame(width: 9, height: 9).background { if i == k { Circle().fill(f.a(0.18)).padding(-4) } }
      }
    }
    .accessibilityElement(children: .ignore).accessibilityLabel("Schritt \(k) von 5")
  }
}

private struct Ueber: View {
  let text: String
  @Environment(\.farben) private var f
  init(_ text: String) { self.text = text }
  var body: some View { Text(text).disp(16, line: 20, f.ink).padding(.bottom, 10) }
}

private struct Fund: View {
  let title: String, sub: String, icon: String
  let onTap: () -> Void
  @Environment(\.farben) private var f
  var body: some View {
    Glasknopf(label: "\(title), \(sub)", r: 26, onTap: onTap) {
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

private struct Mosaik: View {
  private static let b = ["polarlicht", "neon", "meer", "weltall", "herbst", "berge", "canyon", "wald", "stadt", "see", "schnee", "wueste"]
  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      ForEach(0..<3, id: \.self) { s in
        VStack(spacing: 12) {
          ForEach(Array(stride(from: s, to: 12, by: 3)), id: \.self) { i in Beispielbild(Self.b[i]).aspectRatio(16 / 11, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous)) }
        }
        .padding(.top, s == 1 ? 34 : 0)
      }
    }
    .rotationEffect(.degrees(-7)).accessibilityHidden(true)
  }
}

/// Anmeldung bei Jellyfin mit Quick Connect oder Passwort.
struct AnmeldeForm: View {
  let onDone: () -> Void
  @State private var u: String
  @State private var p = ""
  @State private var art = 0
  @State private var code: String?
  @State private var fehler: String?
  @State private var busy = false
  @Environment(\.farben) private var f

  init(benutzer: String = "", onDone: @escaping () -> Void) {
    self.onDone = onDone
    _u = State(initialValue: benutzer)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Umschalter(names: ["Quick Connect", "Passwort"], current: art) { art = $0 }
      if art == 0 { quick } else { form }
    }
    .task { await lauf() }
  }

  private var quick: some View {
    VStack(spacing: 18) {
      if let code { Codefeld(code: code) } else { Dreher().frame(height: 62) }
      Text("Jellyfin öffnen › Profil › Quick Connect").txt(15, line: 20, f.dim).multilineTextAlignment(.center)
      Knopf("Code kopieren", an: code != nil) {
        UIPasteboard.general.string = code
        meldung("Code kopiert")
      }
    }
    .frame(maxWidth: .infinity).padding(.top, 34)
  }

  private var form: some View {
    VStack(alignment: .leading, spacing: 14) {
      Feld(label: "Benutzer", text: $u, taste: .next, inhalt: .username, onChange: { fehler = nil })
      Feld(label: "Passwort", text: $p, passwort: true, taste: .go, inhalt: .password, onChange: { fehler = nil }) { los() }
      if let fehler { Text(fehler).txt(15, line: 20, f.erText) }
      Knopf("Anmelden", icon: "chevR", primary: true, wide: true, h: 54, busy: busy, an: !u.trimmingCharacters(in: .whitespaces).isEmpty) { los() }.padding(.top, 6)
    }
    .padding(.top, 20)
  }

  /// Fragt alle zwei Sekunden nach, ob der Code bestätigt ist. Ein abgelaufener wird erneuert.
  private func lauf() async {
    while !Task.isCancelled {
      let secret: String
      do {
        let q = try await app.jf.quickStart()
        code = q.code
        secret = q.secret
      } catch {
        // Auf dem Server abgeschaltet
        if !Task.isCancelled { art = 1 }
        return
      }
      while !Task.isCancelled {
        await pause(2)
        if Task.isCancelled { return }
        do {
          guard try await app.jf.quickCheck(secret) else { continue }
          try await app.jf.quickFinish(secret)
          Haptik.stoss(.medium)
          return onDone()
        } catch is HttpError { break } catch {}
      }
    }
  }

  private func los() {
    let n = u.trimmingCharacters(in: .whitespaces)
    if busy || n.isEmpty { return }
    busy = true
    fehler = nil
    Task {
      do {
        try await app.jf.login(n, p)
        passwort = p
        onDone()
      } catch { fehler = AppModell.fehler(error) }
      busy = false
    }
  }
}

struct AnmeldenSeite: View {
  let benutzer: String
  @Environment(\.dismiss) private var zurueck
  var body: some View {
    Seite(schmal: true) {
      Unterkopf("Anmelden")
      AnmeldeForm(benutzer: benutzer) {
        Task { await app.refresh(force: true) }
        zurueck()
        meldung("Angemeldet als \(app.jf.userName)")
      }
      .padding(.horizontal, 20)
    }
  }
}

/// Sechs Zeichen in Kästen, beim Tippen mit Rahmen um das nächste.
struct Codefeld: View {
  let code: String
  var eingabe = false
  @Environment(\.farben) private var f
  var body: some View {
    let z = Array(code), form = RoundedRectangle(cornerRadius: 18, style: .continuous)
    HStack(spacing: 8) {
      ForEach(0..<6, id: \.self) { i in
        let jetzt = eingabe && i == z.count
        Text(i < z.count ? String(z[i]) : " ").disp(28, .fett, line: 34, f.ink).frame(maxWidth: 48).frame(height: 62)
          .background { form.fill(f.a(0.10)).strokeBorder(jetzt ? f.ink : f.a(0.14), lineWidth: jetzt ? 2 : 1) }.padding(.leading, i == 3 ? 10 : 0)
      }
    }
    .dynamicTypeSize(.large).frame(maxWidth: .infinity)
    .accessibilityElement(children: .ignore).accessibilityLabel(z.map(String.init).joined(separator: " "))
  }
}

/// Fernseher im Heimnetz, danach das Tastenfeld für den Code.
private struct TvWahl: View {
  let onDone: () -> Void
  @State private var p: Pairing?
  @State private var code = ""
  @State private var fehler: String?
  @State private var busy = false
  @Environment(\.farben) private var f
  private static let zeichen = Array("123456789ABCDEF0").map(String.init)

  var body: some View {
    VStack(alignment: .leading, spacing: 0) { if p != nil { tasten } else { liste } }.onDisappear { p?.close() }
  }

  @ViewBuilder
  private var meldungstext: some View { if let fehler { Text(fehler).txt(15, line: 20, f.erText).multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.top, 16) } }

  private var tasten: some View {
    VStack(alignment: .leading, spacing: 0) {
      Ueber("Code vom Fernseher").padding(.top, 6)
      Codefeld(code: code, eingabe: true).padding(.top, 24)
      meldungstext
      GlasGruppe(abstand: 10) {
        VStack(spacing: 10) {
          LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) { ForEach(Self.zeichen, id: \.self) { c in Zeichentaste(text: c, label: c) { taste(c) } } }
          Zeichentaste(label: "Löschen", h: 48) { taste("<") }
        }
      }
      .padding(.top, 24)
    }
  }

  private var liste: some View {
    let l = tv.finder.found
    return VStack(alignment: .leading, spacing: 0) {
      Ueber(l.isEmpty ? "Sucht im Heimnetz" : "Im Heimnetz gefunden").padding(.top, 6)
      if l.isEmpty { Dreher().frame(maxWidth: .infinity).padding(.vertical, 24) }
      ForEach(l, id: \.self) { t in Fund(title: t.name, sub: "Jellydroid" + (t.attrs["ver"].map { " V\($0)" } ?? ""), icon: "tv") { Task { await verbinde(t) } } }
      meldungstext
    }
  }

  private func verbinde(_ t: Found) async {
    if busy { return }
    busy = true
    fehler = nil
    let n = Pairing(t.host, t.port)
    do {
      try await n.start(qr: false)
      code = ""
      p = n
    } catch {
      n.close()
      fehler = koppelFehler(error)
    }
    busy = false
  }

  private func taste(_ c: String) {
    if busy { return }
    Haptik.wahl()
    fehler = nil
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
        fehler = koppelFehler(error)
        if (error as? TvError)?.code != "wrong_code" || ((error as? TvError)?.left ?? 0) == 0 {
          p.close()
          self.p = nil
        }
      }
      busy = false
    }
  }
}

/// Kamera für den QR-Code am Fernseher.
private struct ScanSeite: View {
  let e: Einrichtung
  @State private var erlaubt = true
  @State private var da = false

  var body: some View {
    ZStack {
      Color.black.ignoresSafeArea()
      if erlaubt { Kamera(gelesen: gelesen).ignoresSafeArea() } else { Text("Kein Zugriff auf die Kamera").disp(17, line: 22, .white) }
      Ecken().stroke(.white, style: StrokeStyle(lineWidth: 4, lineCap: .round)).frame(width: 250, height: 250).accessibilityHidden(true)
      VStack(spacing: 14) {
        Fensterkopf("QR-Code scannen") { withAnimation(Zeit.raus) { e.scannt = false } }
        Spacer()
        Text("Am Fernseher: Launcher Konfiguration › Handy verbinden").txt(15, line: 20, .white.opacity(0.85)).multilineTextAlignment(.center)
        Knopf("Code eingeben", icon: "keyb", bild: true) { e.gescannt(nil) }
      }
      .padding(EdgeInsets(top: 0, leading: 24, bottom: 20, trailing: 24))
    }
    .design(.nacht)
    .task { erlaubt = await AVCaptureDevice.requestAccess(for: .video) && AVCaptureDevice.default(for: .video) != nil }
  }

  private func gelesen(_ s: String) {
    guard !da, let l = PairLink.parse(s) else { return }
    da = true
    Haptik.stoss(.medium)
    e.gescannt(l)
  }
}

private nonisolated struct Ecken: Shape {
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

private struct Kamera: UIViewRepresentable {
  let gelesen: (String) -> Void

  final class Sicht: UIView, AVCaptureMetadataOutputObjectsDelegate {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    nonisolated(unsafe) private let sitzung = AVCaptureSession()
    private let schlange = DispatchQueue(label: "de.jellydroid.kamera")
    var gelesen: ((String) -> Void)?

    func starte() {
      guard let g = AVCaptureDevice.default(for: .video), let ein = try? AVCaptureDeviceInput(device: g), sitzung.canAddInput(ein) else { return }
      let aus = AVCaptureMetadataOutput()
      sitzung.addInput(ein)
      sitzung.addOutput(aus)
      aus.setMetadataObjectsDelegate(self, queue: .main)
      aus.metadataObjectTypes = aus.availableMetadataObjectTypes.filter { $0 == .qr }
      if let l = layer as? AVCaptureVideoPreviewLayer {
        l.session = sitzung
        l.videoGravity = .resizeAspectFill
      }
      schlange.async { [self] in sitzung.startRunning() }
    }
    func halt() { schlange.async { [self] in sitzung.stopRunning() } }

    nonisolated func metadataOutput(_ o: AVCaptureMetadataOutput, didOutput l: [AVMetadataObject], from c: AVCaptureConnection) {
      let t = l.compactMap { ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }
      MainActor.assumeIsolated { t.forEach { gelesen?($0) } }
    }
  }

  func makeUIView(context: Context) -> Sicht {
    let v = Sicht()
    v.gelesen = gelesen
    v.starte()
    return v
  }
  func updateUIView(_ v: Sicht, context: Context) { v.gelesen = gelesen }
  static func dismantleUIView(_ v: Sicht, coordinator: ()) { v.halt() }
}
