import SwiftUI

/// Notice about a new version or a running update.
struct UpdateNotice: View {
  var body: some View {
    if update.version != nil || update.targetVersion != nil {
      PillButton(update.targetVersion.map { "V\($0) wird installiert" } ?? "V\(update.version ?? "") für \(tv.name) ist da", icon: "install", wide: true) { push(.update) }
        .frame(maxWidth: Metrics.narrow).frame(maxWidth: .infinity).padding(EdgeInsets(top: 0, leading: Metrics.edgeInset, bottom: 22, trailing: Metrics.edgeInset))
    }
  }
}

struct UpdatePage: View {
  @State private var isSearching = false
  @Environment(\.palette) private var f

  var body: some View {
    let v = update.version, newFeatures = update.newFeatures, isInstalling = update.targetVersion != nil
    ScrollPage(narrow: true) {
      SubpageHeader("Updates")
      RowBox(title: tv.name) {
        ListRow("Installiert", value: update.installed.map { "V\($0)" } ?? "Unbekannt")
        if let v { ListRow("Verfügbar", value: "V\(v)") }
      }
      if !newFeatures.isEmpty { RowBox(title: "Neu in V\(v ?? "")") { ForEach(newFeatures, id: \.self) { ListRow($0) } } }
      if isInstalling { progressRow } else { versionPicker(v) }
      if !isInstalling, update.openCount > 0 {
        RowBox(title: update.finishedVersion.map { "V\($0) ist installiert" } ?? "Einrichtung") { ListRow("Noch nicht eingerichtet", value: update.openCount == 1 ? "1 Funktion" : "\(update.openCount) Funktionen", onTap: { push(.featureList) }) }.padding(.top, 26)
      }
    }
    .task { _ = await update.searchNow() }
  }

  private func text(_ t: String) -> some View { Text(t).txt(15, line: 21, f.dim).multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(EdgeInsets(top: 0, leading: 28, bottom: 18, trailing: 28)) }

  @ViewBuilder
  private var progressRow: some View {
    let p = update.phase
    if p == "loading" { ProgressLine(Double(update.percent) / 100).padding(EdgeInsets(top: 0, leading: 40, bottom: 14, trailing: 40)) }
    text(p == "loading" ? "Wird geladen · \(update.percent) %" : p == "confirm" ? "Bestätige die Installation am Fernseher" : p == "checking" ? "Wird vorbereitet" : "Wird installiert")
    if p != "loading", p != "confirm" { Spinner().frame(maxWidth: .infinity) }
  }

  @ViewBuilder
  private func versionPicker(_ v: String?) -> some View {
    if let e = update.failureText { text(e) }
    if let v {
      if !update.canUpdate {
        text("Installiere V\(v) einmal über den Installer am PC. Weitere Updates startest du dann hier.")
      } else if !tv.connected {
        text("Der Fernseher ist nicht erreichbar")
      } else {
        PillButton("Jetzt aktualisieren", icon: "install", primary: true) { transmit { try await update.startUpdate() } }.frame(maxWidth: .infinity)
      }
    } else {
      PillButton("Nach Updates suchen", icon: "reset", busy: isSearching) { Task { await checkAgain() } }.frame(maxWidth: .infinity)
    }
  }

  private func checkAgain() async {
    isSearching = true
    let ok = await update.searchNow(immediately: true)
    isSearching = false
    if !ok { showToast("GitHub ist nicht erreichbar") } else if update.version == nil { showToast("\(tv.name) ist aktuell") }
  }
}

/// Sets up features of the TV. The TV decides which fields exist.
struct FeaturesPage: View {
  @State private var allOf: [J] = []
  /// Stays fixed while the page is open: finished items do not vanish under the finger.
  @State private var visibleIds: Set<String>?
  @State private var failureText: String?
  /// Just changed, until the TV answers.
  @State private var draft: [String: Any] = [:]

  private struct TvSnapshot: Equatable { let isConnected: Bool, openCount: Int? }

  var body: some View {
    let l = allOf.filter { visibleIds?.contains($0["key"].str ?? "") ?? false }
    ScrollPage(narrow: true) {
      SubpageHeader("Funktionen einrichten")
      if !tv.connected {
        EmptyState("tv", "Der Fernseher ist nicht erreichbar")
      } else if let failureText {
        EmptyState("tv", failureText) { PillButton("Erneut versuchen", icon: "reset", primary: true) { Task { await loadContent() } } }
      } else if visibleIds == nil {
        LoadingView(topInset: 120)
      } else if l.isEmpty {
        EmptyState("check", "Alles ist eingerichtet")
      } else {
        ForEach(l, id: \.secretKey) { fn in RowBox(title: fn["name"].str) { ForEach(fn["fields"].list, id: \.serialNumber) { fieldRow(fn, $0) } } }
      }
    }
    // Reload after connecting and when something was set up on the TV
    .onChange(of: TvSnapshot(isConnected: tv.connected, openCount: tv.state["todo"].int), initial: true) { _, n in if n.isConnected { Task { await loadContent() } } }
  }

  private func loadContent(_ p: [String: Any]? = nil) async {
    do {
      let r = try await tv.call("setup", p)["features"].list
      allOf = r
      draft = [:]
      failureText = nil
      if visibleIds == nil { visibleIds = Set(r.filter { !$0["done"].bool }.compactMap { $0["key"].str }) }
    } catch {
      if visibleIds == nil { return failureText = AppModel.failureText(error) }
      showToast(AppModel.failureText(error))
      if p != nil { await loadContent() }
    }
  }

  private func applyValue(_ fn: J, _ x: J, _ currentValue: Any) {
    let k = fn["key"].str ?? "", i = x["id"].str ?? ""
    draft["\(k).\(i)"] = currentValue
    Task { await loadContent(["key": k, "field": i, "value": currentValue]) }
  }

  private func submitForm() async throws {
    if let u = try await tv.call("setup", ["open": "homeassistant"])["url"].str { openLink(u) } else { await loadContent() }
  }

  @ViewBuilder
  private func fieldRow(_ fn: J, _ x: J) -> some View {
    let label = x["label"].str ?? "", currentValue = draft["\(fn["key"].str ?? "").\(x["id"].str ?? "")"].map { J($0) } ?? x["value"]
    switch x["type"].str {
    case "toggle":
      ToggleRow(label, currentValue.bool) { applyValue(fn, x, $0) }
    case "choice":
      let o = x["options"].list
      Dropdown(label, o.map { $0["label"].str ?? "" }, o.firstIndex { $0["id"].str == currentValue.str } ?? 0) { applyValue(fn, x, o[$0]["id"].str ?? "") }
    case "text":
      InputField(label: label, previousValue: currentValue.str ?? "") { applyValue(fn, x, $0) }
    case "login":
      ListRow(label, onTap: { transmit { try await submitForm() } })
    case "tv":
      ListRow(label, value: "Am Fernseher öffnen", onTap: { transmit { _ = try await tv.call("setup", ["open": "tv"]) } })
    default:  // newer TVs may know more
      EmptyView()
    }
  }

  private struct InputField: View {
    let label: String, previousValue: String
    let onDone: (String) -> Void
    @State private var text: String
    init(label: String, previousValue: String, onDone: @escaping (String) -> Void) {
      self.label = label
      self.previousValue = previousValue
      self.onDone = onDone
      _text = State(initialValue: previousValue)
    }
    var body: some View {
      let t = text.trimmingCharacters(in: .whitespaces)
      VStack(spacing: 12) {
        PanelField(label: label, text: $text, onDone: { onDone(t) })
        if t != previousValue, !t.isEmpty { PillButton("Übernehmen", icon: "check", primary: true) { onDone(t) } }
      }
      .padding(EdgeInsets(top: 14, leading: 16, bottom: 16, trailing: 16))
    }
  }
}

private extension J {
  var secretKey: String { self["key"].str ?? "" }
  var serialNumber: String { self["id"].str ?? "" }
}
