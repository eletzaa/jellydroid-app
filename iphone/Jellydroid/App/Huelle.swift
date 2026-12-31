import SwiftUI

/// Reiter, Leiste und kleiner Player.
struct Huelle: View {
  @Environment(\.farben) private var f
  @State private var tastatur = false
  private static let t = [("Start", "house"), ("Entdecken", "compass"), ("Mediathek", "lib"), ("Fernseher", "remote")]

  var body: some View {
    TabView(selection: Binding { wege.reiter } set: { wege.tipp($0) }) {
      ForEach(Array(Self.t.enumerated()), id: \.offset) { i, t in
        Tab(value: i) {
          NavigationStack(path: Binding { wege.pfade[i] } set: { wege.pfade[i] = $0 }) {
            Group {
              switch i {
              case 0: StartSeite()
              case 1: EntdeckenSeite()
              case 2: MediathekSeite()
              default: FernseherSeite()
              }
            }
            .navigationDestination(for: Ziel.self) { ziel($0) }
          }
          .environment(\.reiterNr, i)
        } label: {
          Label { Text(t.0) } icon: { Image(uiImage: Ic.bild(t.1, 25)) }
        }
      }
    }
    .tint(f.ink)
    .overlay(alignment: .bottom) { if !tastatur { Mini().padding(.bottom, 57).ignoresSafeArea(.keyboard) } }
    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in tastatur = true }
    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in tastatur = false }
  }

  @ViewBuilder
  private func ziel(_ z: Ziel) -> some View {
    switch z {
    case .detail(let m): DetailSeite(m)
    case .sammlung(let m): SammlungSeite(m: m)
    case .suche(let q): SucheSeite(q: q)
    case .anfragen: AnfragenSeite()
    case .einstellungen: EinstellungenSeite()
    case .konten: KontenSeite()
    case .wiedergabe: WiedergabeSeite()
    case .downloads: DownloadsEinstellen()
    case .mitteilungen: MitteilungenSeite()
    case .lizenzen: LizenzenSeite()
    case .anmelden(let n): AnmeldenSeite(benutzer: n)
    case .tvEinstellungen: TvEinstellungen()
    case .update: UpdateSeite()
    case .funktionen: FunktionenSeite()
    }
  }
}

/// Zeigt, was am Fernseher, über AirPlay oder auf einem Chromecast läuft.
struct Mini: View {
  @Environment(\.farben) private var f

  var body: some View {
    let s = Fern.jetzt()
    ZStack {
      if let s { bau(s).transition(.opacity.combined(with: .move(edge: .bottom))) }
    }
    .animation(Zeit.weich(0.4), value: s != nil)
  }

  private func bau(_ s: Fern) -> some View {
    HStack(spacing: 0) {
      Druck(label: "Wiedergabe auf \(s.geraet)", onTap: { wege.zeige(.laeuft) }) {
        HStack(spacing: 12) {
          Bild(s.image).frame(width: 44, height: 44).clipShape(Circle())
          VStack(alignment: .leading, spacing: 0) {
            Text(s.title).disp(15, line: 19, f.ink).lineLimit(1)
            Zeitgeber {
              Text([s.geraet, s.dur > 0 ? "noch \(Int(((s.dur - s.pos) / 60).rounded(.up))) Min" : nil].compactMap { $0 }.joined(separator: " · ")).txt(13, line: 18, f.ink, ziffern: true).lineLimit(1)
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      if s.tv { Rund("remote", "Fernbedienung", ic: 20, leer: true) { zuReiter(3) } }
      Rund(s.playing ? "pause" : "play", s.playing ? "Pause" : "Abspielen", ic: 20, leer: true) { s.toggle() }
    }
    .padding(EdgeInsets(top: 5, leading: 7, bottom: 5, trailing: 5)).frame(height: 60)
    .overlay(alignment: .bottom) { Zeitgeber { Balken(s.dur > 0 ? s.pos / s.dur : 0, farbe: f.a(0.7), grund: .clear, h: 2) }.padding(.horizontal, 30) }
    .glas(30, dunkel: f.dark, art: .leiste)
    .frame(maxWidth: 480).padding(.horizontal, 16)
  }
}
