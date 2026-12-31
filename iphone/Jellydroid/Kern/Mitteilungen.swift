import BackgroundTasks
import Foundation
import UserNotifications

/// Mitteilungen ohne eigenen Server: Die App schaut im Hintergrund nach, was es Neues gibt.
/// Wie oft das passiert, bestimmt iOS.
final class Notify: NSObject, UNUserNotificationCenterDelegate {
  static let hier = Notify()
  private static let aufgabe = "de.jellydroid.app.neues"

  /// Titel aus einer angetippten Mitteilung öffnen.
  static var onOpen: ((String) -> Void)?

  /// Muss vor dem Ende des App-Starts laufen.
  static func start() {
    UNUserNotificationCenter.current().delegate = hier
    BGTaskScheduler.shared.register(forTaskWithIdentifier: aufgabe, using: .main) { t in
      MainActor.assumeIsolated {
        plan()
        let arbeit = Task {
          await check()
          t.setTaskCompleted(success: !Task.isCancelled)
        }
        t.expirationHandler = { arbeit.cancel() }
      }
    }
    downloads.onDone = { d in show(d.id, "Download fertig", [d.media.title, d.media.label].compactMap { $0 }.joined(separator: " · "), "jf:\(d.media.seriesId ?? d.id)") }
  }

  static func ask() async -> Bool { (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false }

  static func plan() {
    guard app.wahl.b("pReq") || app.wahl.b("pEp") else { return BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: aufgabe) }
    let r = BGAppRefreshTaskRequest(identifier: aufgabe)
    r.earliestBeginDate = Date(timeIntervalSinceNow: 3600)
    try? BGTaskScheduler.shared.submit(r)
  }

  static func show(_ id: String, _ titel: String, _ text: String, _ ziel: String) {
    let c = UNMutableNotificationContent()
    c.title = titel
    c.body = text
    c.userInfo = ["payload": ziel]
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: nil))
  }

  /// Vergleicht mit dem letzten Stand. Beim ersten Mal wird nur gemerkt, nicht gemeldet.
  static func check() async {
    if app.wahl.b("pReq"), app.seerr.loggedIn, let l = try? await app.seerr.myRequests(limit: 40) {
      if let alt = Store.json("stand.anfragen").map {
        for m in l { if let s = m.seerr, s >= 4, let v = J(alt[m.id]).int, v < s { show(m.id, "„\(m.name)“ ist verfügbar", "Deine Anfrage", m.jellyfinId.map { "jf:\($0)" } ?? m.id) } }
      }
      Store.setJson("stand.anfragen", Dictionary(l.map { ($0.id, $0.seerr ?? 1) }) { a, _ in a })
    }
    if app.wahl.b("pEp"), app.jf.loggedIn, let w = try? await app.jf.continueWatching(), let n = try? await app.jf.nextUp(), let eps = try? await app.jf.latestEpisodes() {
      // Nur Serien, die gerade geschaut werden
      let meine = Set((w + n).compactMap(\.seriesId))
      if Store.has("stand.folgen") {
        let alt = Set(Store.json("stand.folgen").list.compactMap(\.str))
        var serien = Set<String>()
        for e in eps where !alt.contains(e.id) && !e.played && serien.count < 4 {
          if let s = e.seriesId, meine.contains(s), serien.insert(s).inserted { show(e.id, "Neue Folge von „\(e.title)“", e.subtitle, "jf:\(s)") }
        }
      }
      Store.setJson("stand.folgen", eps.map(\.id))
    }
  }

  nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .list, .sound] }

  nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
    let info = r.notification.request.content.userInfo
    // Mitteilungen aus der Flutter-App tragen das Ziel genauso
    if let p = info["payload"] as? String { await MainActor.run { Notify.onOpen?(p) } }
  }
}
