import BackgroundTasks
import Foundation
import UserNotifications

/// Notifications without a server of our own: the app checks for news in the background.
/// iOS decides how often that happens.
final class Notify: NSObject, UNUserNotificationCenterDelegate {
  static let onlyInstance = Notify()
  private static let taskIdentifier = "de.jellydroid.app.neues"

  /// Opens the title from a tapped notification.
  static var onOpen: ((String) -> Void)?

  /// Has to run before the app finishes launching.
  static func start() {
    UNUserNotificationCenter.current().delegate = onlyInstance
    BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier, using: .main) { t in
      MainActor.assumeIsolated {
        schedule()
        let work = Task {
          await check()
          t.setTaskCompleted(success: !Task.isCancelled)
        }
        t.expirationHandler = { work.cancel() }
      }
    }
    downloads.onDone = { d in show(d.id, "Download fertig", [d.media.title, d.media.label].compactMap { $0 }.joined(separator: " · "), "jf:\(d.media.seriesId ?? d.id)") }
  }

  static func ask() async -> Bool { (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false }

  static func schedule() {
    guard app.prefs.b("pReq") || app.prefs.b("pEp") else { return BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: taskIdentifier) }
    let r = BGAppRefreshTaskRequest(identifier: taskIdentifier)
    r.earliestBeginDate = Date(timeIntervalSinceNow: 3600)
    try? BGTaskScheduler.shared.submit(r)
  }

  static func show(_ id: String, _ heading: String, _ text: String, _ playbackTarget: String) {
    let c = UNMutableNotificationContent()
    c.title = heading
    c.body = text
    c.userInfo = ["payload": playbackTarget]
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: nil))
  }

  /// Compares with the last snapshot. The first time it only stores, without notifying.
  static func check() async {
    if app.prefs.b("pReq"), app.seerr.loggedIn, let l = try? await app.seerr.myRequests(limit: 40) {
      if let previousValue = Store.json("stand.anfragen").map {
        for m in l { if let s = m.seerr, s >= 4, let v = J(previousValue[m.id]).int, v < s { show(m.id, "„\(m.name)“ ist verfügbar", "Deine Anfrage", m.jellyfinId.map { "jf:\($0)" } ?? m.id) } }
      }
      Store.setJson("stand.anfragen", Dictionary(l.map { ($0.id, $0.seerr ?? 1) }) { a, _ in a })
    }
    if app.prefs.b("pEp"), app.jf.loggedIn, let w = try? await app.jf.continueWatching(), let n = try? await app.jf.nextUp(), let eps = try? await app.jf.latestEpisodes() {
      // Only series that are currently being watched
      let ownRequests = Set((w + n).compactMap(\.seriesId))
      if Store.has("stand.folgen") {
        let previousValue = Set(Store.json("stand.folgen").list.compactMap(\.str))
        var seriesList = Set<String>()
        for e in eps where !previousValue.contains(e.id) && !e.played && seriesList.count < 4 {
          if let s = e.seriesId, ownRequests.contains(s), seriesList.insert(s).inserted { show(e.id, "Neue Folge von „\(e.title)“", e.subtitle, "jf:\(s)") }
        }
      }
      Store.setJson("stand.folgen", eps.map(\.id))
    }
  }

  nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .list, .sound] }

  nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
    let info = r.notification.request.content.userInfo
    // Notifications from the Flutter app carry the target the same way
    if let p = info["payload"] as? String { await MainActor.run { Notify.onOpen?(p) } }
  }
}
