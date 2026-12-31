import SwiftUI

/// Where playback would start right now: phone, tv or a Chromecast in reach.
var playbackTarget: String {
  let t = app.target
  if t == "tv" { return tv.connected ? "tv" : "phone" }
  if t == "phone" { return t }
  return chromecast(t) != nil ? t : "phone"
}

func chromecast(_ name: String) -> Found? { play.chromecast?.name == name ? play.chromecast : cast.devices.first { $0.name == name } }
let thisDevice = "Dieses iPhone"
func targetName(_ z: String) -> String { z == "phone" ? thisDevice : z == "tv" ? tv.name : chromecast(z).map(Cast.nameOf) ?? z }

/// Starts a title on the selected device.
func startPlayback(_ m: Media, from: Double? = nil, destinationId: String? = nil) {
  let z = destinationId ?? playbackTarget
  Haptics.impact(.light)
  Task {
    do { try await beginOn(m, from: from, destinationId: z) } catch {
      showToast(AppModel.failureText(error))
      if router.fullScreen == .nowPlaying, !play.active, tv.player == nil { router.present(nil) }
    }
  }
}

private func beginOn(_ m: Media, from: Double?, destinationId z: String) async throws {
  if z == "tv" {
    if play.active { await play.stop() }
    try await tv.play(m.isSeerr ? m.jellyfinId ?? m.id : m.id, pos: from)
    router.present(.nowPlaying)
  } else if z != "phone" {
    router.present(.nowPlaying)
    try await play.start(m, from: from, on: chromecast(z))
  } else {
    router.present(play.airplay ? .nowPlaying : .player)
    try await play.start(m, from: from)
  }
}

/// Switches the device. If something is playing it continues there at the same position.
func switchDevice(_ z: String) async {
  let sourceId = tv.player != nil && !play.active ? "tv" : play.chromecast?.name ?? "phone", didRun = play.active || (sourceId == "tv" && app.target == "tv")
  app.target = z
  if !didRun || z == sourceId { return }
  do {
    if sourceId == "tv" {
      let (id, pos) = try await tv.take()
      try await beginOn(try await app.jf.item(id), from: pos, destinationId: z)
    } else {
      guard let previousValue = await play.stop() else { return }
      if z == "tv" {
        try await tv.play(previousValue.heading.id, pos: previousValue.pos, audio: previousValue.audio < 0 ? nil : previousValue.audio, sub: previousValue.sub)
        router.present(.nowPlaying)
      } else {
        router.present(z == "phone" ? .player : .nowPlaying)
        try await play.start(previousValue.heading, from: previousValue.pos, on: z == "phone" ? nil : chromecast(z), audio: previousValue.audio, sub: previousValue.sub)
      }
    }
  } catch { showToast(AppModel.failureText(error)) }
}

/// AirPlay appends a number to equal names on the network: "Wohnzimmer (2)".
func isSameTv(_ a: String, _ b: String) -> Bool {
  func n(_ s: String) -> String { s.replacingOccurrences(of: #"\s*\(\d+\)\s*$"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces).lowercased() }
  return !n(a).isEmpty && n(a) == n(b)
}

private var handoff = false

/// The AirPlay picker of iOS also lists the Jellydroid TV. Depending on the version it only accepts
/// screen mirroring there, so it plays the title itself.
func airplayPicked(_ name: String) async {
  if handoff || play.chromecast != nil { return }
  handoff = true
  defer { handoff = false }
  if !tv.paired {
    tv.finder.start()
    await pause(2)
    if !tv.paired, !play.airplay, tv.finder.found.contains(where: { isSameTv($0.name, name) }) { showToast("\(name) zuerst unter „Fernseher“ verbinden") }
    return
  }
  guard isSameTv(tv.name, name) else { return }
  for _ in 0..<20 where tv.link == .searching { await pause(0.25) }
  if !tv.connected {
    if !play.airplay { showToast("\(tv.name) ist gerade nicht erreichbar") }
    return
  }
  videoPlayer.stayHere()
  await switchDevice("tv")
}

/// Brings playback from the TV or Chromecast to this device.
func continueHere() {
  if play.airplay { return videoPlayer.pickAudioOutput() }
  if !play.active { app.target = "tv" }
  Task { await switchDevice("phone") }
}

/// "Abspielen auf" button in the headers, green for another device.
struct DeviceButton: View {
  var picture = false
  var body: some View {
    if !app.offline {
      let z = playbackTarget
      RoundButton(z == "tv" ? "tv" : "cast", "Abspielen auf", on: z != "phone", picture: picture) {
        showSheet {
          SheetFrame("Abspielen auf") {
            DeviceList { z in
              router.sheetItem = nil
              Task { await switchDevice(z) }
            }
          }
        }
      }
    }
  }
}

/// Device list, the same in the sheet and in the player. AirPlay opens the iOS picker.
struct DeviceList: View {
  let onPick: (String) -> Void

  var body: some View {
    let z = play.chromecast?.name ?? (tv.player != nil && !play.active ? "tv" : playbackTarget)
    VStack(spacing: 0) {
      OptionBox {
        OptionRow(thisDevice, sel: z == "phone" && !play.airplay, icon: "phone") { onPick("phone") }
        if tv.paired {
          OptionRow(tv.name, sel: z == "tv", icon: "tv", value: tv.connected ? (tv.on ? "Jellydroid" : "Schaltet ein") : tv.link == .searching ? "Sucht" : "Nur im Heimnetz", onTap: tv.connected ? { onPick("tv") } : nil)
        }
      }
      if !cast.devices.isEmpty {
        OptionBox { ForEach(cast.devices, id: \.self) { d in OptionRow(Cast.nameOf(d), sel: z == d.name, icon: "cast", value: "Chromecast") { onPick(d.name) } } }
      }
      if play.airplay {
        OptionBox(bottomInset: 0) { OptionRow(play.airplayName, sel: true, icon: "airplay", value: "AirPlay") { videoPlayer.pickAudioOutput() } }
      } else {
        RowBox(pad: .noInsets) { ListRow("AirPlay", icon: "airplay", onTap: { videoPlayer.pickAudioOutput() }) }
      }
      if !tv.paired {
        PillButton("Fernseher verbinden", icon: "plus") {
          router.sheetItem = nil
          router.present(.pairing)
        }
        .padding(.top, 18)
      }
    }
    .onAppear { cast.finder.start() }
  }
}
