import SwiftUI

/// Unterseiten, die auf den Stapel eines Reiters kommen.
enum Ziel: Hashable {
  case detail(Media), sammlung(Media), suche(String), anfragen
  case einstellungen, konten, wiedergabe, downloads, mitteilungen, lizenzen, anmelden(String)
  case tvEinstellungen, update, funktionen
}

/// Vollbild über allem.
enum Vollbild: Hashable { case player, laeuft, koppeln }

struct Blatt: Identifiable {
  let id = UUID()
  let inhalt: AnyView
  var onWeg: (() -> Void)?
}

let wege = Wege()

/// Wo die App gerade steht. Reiter: 0 Start, 1 Entdecken, 2 Mediathek, 3 Fernseher.
@Observable
final class Wege {
  var reiter = 0
  var pfade: [[Ziel]] = [[], [], [], []]
  var mediathekTeil = 0
  var blatt: Blatt? { didSet { if oldValue?.id != blatt?.id { oldValue?.onWeg?() } } }
  private(set) var vollbild: Vollbild?

  struct Rollwunsch: Equatable {
    let reiter: Int
    let nr = UUID()
  }
  private(set) var nachOben: Rollwunsch?

  @ObservationIgnored private var helleUhr = Set<UUID>()
  var uhrHell: Bool { !helleUhr.isEmpty }
  func uhr(_ id: UUID, hell: Bool) {
    if hell { helleUhr.insert(id) } else { helleUhr.remove(id) }
    Fenster.wurzel?.neu()
  }

  func tipp(_ i: Int) {
    if reiter == i, pfade[i].isEmpty {
      nachOben = Rollwunsch(reiter: i)
      return
    }
    pfade[i] = []
    reiter = i
  }

  func zeige(_ v: Vollbild?) {
    guard v != vollbild else { return }
    ausrichten(quer: v == .player)
    withAnimation(v == nil ? Zeit.raus : Zeit.weich(0.32)) { vollbild = v }
    Fenster.wurzel?.neu()
  }
}

func seite(_ z: Ziel) {
  wege.blatt = nil
  wege.pfade[wege.reiter].append(z)
}
func zeigeDetail(_ m: Media) { seite(.detail(m)) }

/// Beim Wechsel des Reiters geht es zurück auf dessen erste Seite.
func zuReiter(_ i: Int) {
  wege.blatt = nil
  wege.zeige(nil)
  wege.pfade[i] = []
  wege.reiter = i
}

func zuDownloads() {
  wege.mediathekTeil = 4
  zuReiter(2)
}

/// Öffnet ein Blatt von unten.
func zeigeBlatt(onWeg: (() -> Void)? = nil, @ViewBuilder _ inhalt: () -> some View) { wege.blatt = Blatt(inhalt: AnyView(inhalt()), onWeg: onWeg) }

/// Bestätigung mit einem Hauptknopf und "Abbrechen".
func fragBlatt(_ title: String, _ ja: String, icon: String, nein: String, tu: @escaping () -> Void) {
  zeigeBlatt {
    Blattrahmen(title) {
      VStack(spacing: 10) {
        Knopf(ja, icon: icon, primary: true, wide: true) {
          wege.blatt = nil
          tu()
        }
        Knopf(nein, wide: true) { wege.blatt = nil }
      }
    }
  }
}

/// Die App steht hochkant, der Player quer.
func ausrichten(quer: Bool) {
  AppDelegate.lage = quer ? .landscape : .portrait
  guard let s = Fenster.szene else { return }
  s.requestGeometryUpdate(.iOS(interfaceOrientations: AppDelegate.lage)) { _ in }
  s.windows.forEach { $0.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations() }
}

/// Meldet Fehler der Fernbedienung als kurze Meldung.
func sende(_ f: @escaping () async throws -> Void) {
  Task { do { try await f() } catch { meldung(AppModell.fehler(error)) } }
}

func oeffne(_ adresse: String, _ danach: ((Bool) -> Void)? = nil) {
  guard let u = URL(string: adresse) else {
    danach?(false)
    return
  }
  UIApplication.shared.open(u) { danach?($0) }
}
