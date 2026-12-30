import AVFoundation
import AVKit
import Flutter
import MediaPlayer
import UIKit

final class VideoView: UIView {
  override class var layerClass: AnyClass { AVPlayerLayer.self }
  var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}

/// Rahmen in der Flutter-Ansicht. Das Videobild selbst gibt es nur einmal, damit Bild in Bild weiterläuft,
/// wenn die Player-Seite geschlossen wird.
private final class VideoHost: NSObject, FlutterPlatformView {
  private let box = UIView()
  private weak var owner: PlayerBridge?

  init(owner: PlayerBridge) {
    self.owner = owner
    super.init()
    box.backgroundColor = .black
    owner.attach(to: box)
  }

  func view() -> UIView { box }
  deinit { owner?.detach(from: box) }
}

private final class VideoFactory: NSObject, FlutterPlatformViewFactory {
  weak var owner: PlayerBridge?
  func create(withFrame frame: CGRect, viewIdentifier id: Int64, arguments args: Any?) -> FlutterPlatformView { VideoHost(owner: owner!) }
}

/// Player am iPhone: AVPlayer hinter einem Methodenkanal. Damit gibt es AirPlay und Bild in Bild vom System.
/// Oberfläche und Jellyfin-Sitzung liegen in Dart.
final class PlayerBridge: NSObject, FlutterStreamHandler, AVPictureInPictureControllerDelegate, AVRoutePickerViewDelegate {
  private let video = VideoView()
  private let route = AVRoutePickerView(frame: CGRect(x: -100, y: -100, width: 40, height: 40))
  private let volumeView = MPVolumeView(frame: CGRect(x: -2000, y: -2000, width: 1, height: 1))
  private var player: AVPlayer?
  private var pip: AVPictureInPictureController?
  private var sink: FlutterEventSink?
  private var timer: Any?
  private var watch: [NSKeyValueObservation] = []
  private var itemWatch: [NSKeyValueObservation] = []
  private var notes: [NSObjectProtocol] = []
  private var rate: Float = 1
  private var wants = false
  private var audioIndex = -1
  private var nativeSubs = false
  private var autoPip = false
  private var before: CGFloat?
  private var info: [String: Any] = [:]
  private var cover: String?
  private var nah = false
  private var aus: DispatchWorkItem?

  init(_ registrar: FlutterPluginRegistrar) {
    super.init()
    video.backgroundColor = .black
    video.playerLayer.videoGravity = .resizeAspect
    let factory = VideoFactory()
    factory.owner = self
    registrar.register(factory, withId: "jellydroid/video")
    FlutterEventChannel(name: "jellydroid/player/events", binaryMessenger: registrar.messenger()).setStreamHandler(self)
    FlutterMethodChannel(name: "jellydroid/player", binaryMessenger: registrar.messenger()).setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result) ?? result(nil)
    }
    route.prioritizesVideoDevices = true
    route.delegate = self
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? { sink = events; return nil }
  func onCancel(withArguments arguments: Any?) -> FlutterError? { sink = nil; return nil }

  // MARK: Bildfläche

  private var window: UIWindow? {
    UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.windows.first }.first
  }

  func attach(to box: UIView) {
    video.frame = box.bounds
    video.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    box.addSubview(video)
  }

  func detach(from box: UIView) {
    guard video.superview === box else { return }
    video.removeFromSuperview()
    park()
  }

  /// Bild in Bild braucht die Ebene weiter im Fenster, hinter der Oberfläche.
  private func park() {
    guard player != nil, pip?.isPictureInPictureActive == true, let w = window else { return }
    video.frame = CGRect(x: 0, y: 0, width: 160, height: 90)
    w.insertSubview(video, at: 0)
  }

  // MARK: Befehle

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let a = call.arguments as? [String: Any] ?? [:]
    func num(_ k: String) -> Double { (a[k] as? NSNumber)?.doubleValue ?? 0 }
    switch call.method {
    case "caps": return result(["pip": AVPictureInPictureController.isPictureInPictureSupported()])
    case "glas": return result(GlasFactory.da)
    case "volume": return result(Double(AVAudioSession.sharedInstance().outputVolume))
    case "brightness": return result(Double(UIScreen.main.brightness))
    case "open": open(a)
    case "play": play()
    case "pause": wants = false; player?.pause()
    case "seek": seek(num("ms") / 1000)
    case "speed":
      rate = Float(num("v"))
      if #available(iOS 16.0, *) { player?.defaultRate = rate }
      if wants { player?.rate = rate }
    case "audio": audioIndex = Int(num("n")); selectAudio()
    case "setVolume": setVolume(Float(num("v")))
    case "setBrightness":
      if before == nil { before = UIScreen.main.brightness }
      UIScreen.main.brightness = CGFloat(num("v"))
    case "autoPip":
      autoPip = a["on"] as? Bool ?? false
      pip?.canStartPictureInPictureAutomaticallyFromInline = autoPip
    case "pip":
      guard let p = pip, p.isPictureInPicturePossible else { return result(false) }
      p.startPictureInPicture()
      return result(true)
    case "endPip": pip?.stopPictureInPicture()
    case "airplay": showRoutes()
    case "hierbleiben":
      // Sonst schickt iOS den Film zusätzlich selbst an den Fernseher
      nah = true
      player?.allowsExternalPlayback = false
    case "close": close()
    case "delay": break
    case "space":
      let v = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey])
      return result(["total": Int64(v?.volumeTotalCapacity ?? 0), "free": v?.volumeAvailableCapacityForImportantUsage ?? 0])
    case "noBackup":
      // Filme gehören nicht in die iCloud-Sicherung
      var u = URL(fileURLWithPath: a["path"] as? String ?? "")
      var r = URLResourceValues()
      r.isExcludedFromBackup = true
      try? u.setResourceValues(r)
    case "remux": return remux(a["from"] as? String ?? "", a["to"] as? String ?? "", result)
    default: return result(FlutterMethodNotImplemented)
    }
    result(nil)
  }

  private func open(_ a: [String: Any]) {
    guard let s = a["url"] as? String, let url = s.hasPrefix("/") ? URL(fileURLWithPath: s) : URL(string: s) else { return }
    kategorie()
    try? AVAudioSession.sharedInstance().setActive(true)
    audioIndex = a["audio"] as? Int ?? -1
    nativeSubs = a["subs"] as? Bool ?? false
    wants = a["playing"] as? Bool ?? true
    let p = player ?? make()
    let item = AVPlayerItem(url: url)
    item.canUseNetworkResourcesForLiveStreamingWhilePaused = true
    watchItem(item)
    p.replaceCurrentItem(with: item)
    let start = (a["start"] as? NSNumber)?.doubleValue ?? 0
    if start > 0 { item.seek(to: CMTime(seconds: start / 1000, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: CMTime(seconds: 1, preferredTimescale: 600), completionHandler: nil) }
    if wants { p.playImmediately(atRate: rate) } else { p.pause() }
    UIApplication.shared.isIdleTimerDisabled = true
    info = [MPMediaItemPropertyTitle: a["title"] as? String ?? "", MPMediaItemPropertyArtist: a["line"] as? String ?? ""]
    artwork(a["image"] as? String)
    external()
  }

  /// Mit longFormVideo merkt sich iOS das AirPlay-Gerät, sonst gilt der normale Ausgang des iPhones.
  private func kategorie() {
    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, policy: nah ? .default : .longFormVideo)
  }

  private func make() -> AVPlayer {
    let p = AVPlayer()
    p.allowsExternalPlayback = !nah
    p.usesExternalPlaybackWhileExternalScreenIsActive = true
    if #available(iOS 16.0, *) { p.defaultRate = rate }
    video.playerLayer.player = p
    pip = AVPictureInPictureController(playerLayer: video.playerLayer)
    pip?.delegate = self
    pip?.canStartPictureInPictureAutomaticallyFromInline = autoPip
    timer = p.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 2), queue: .main) { [weak self] _ in self?.state() }
    watch = [
      p.observe(\.timeControlStatus) { [weak self] _, _ in DispatchQueue.main.async { self?.status() } },
      p.observe(\.isExternalPlaybackActive) { [weak self] _, _ in DispatchQueue.main.async { self?.external() } },
    ]
    let c = NotificationCenter.default
    notes = [
      c.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
        guard let self, let t = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt else { return }
        if t == AVAudioSession.InterruptionType.ended.rawValue,
          let o = n.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt,
          AVAudioSession.InterruptionOptions(rawValue: o).contains(.shouldResume) { self.play() }
      },
      c.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] _ in self?.external() },
    ]
    remote(true)
    player = p
    return p
  }

  private func watchItem(_ item: AVPlayerItem) {
    itemWatch = [
      item.observe(\.status) { [weak self] i, _ in
        DispatchQueue.main.async {
          guard let self, i === self.player?.currentItem else { return }
          if i.status == .failed { self.sink?(["ev": "error", "text": i.error?.localizedDescription ?? "Unbekannter Fehler"]) }
          if i.status == .readyToPlay { self.selectAudio(); self.selectSubs() }
        }
      },
      item.observe(\.presentationSize) { [weak self] i, _ in
        let s = i.presentationSize
        guard s.width > 0, s.height > 0 else { return }
        DispatchQueue.main.async { self?.sink?(["ev": "size", "aspect": Double(s.width / s.height)]) }
      },
    ]
    if let o = endNote { NotificationCenter.default.removeObserver(o) }
    endNote = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
      self?.wants = false
      self?.sink?(["ev": "ended"])
    }
  }
  private var endNote: NSObjectProtocol?

  private func play() {
    wants = true
    player?.playImmediately(atRate: rate)
  }

  private func seek(_ s: Double) {
    // Ein paar Zehntel Spielraum, sonst lädt HLS beim Spulen unnötig lange
    let t = CMTime(seconds: s, preferredTimescale: 600), d = CMTime(seconds: 0.3, preferredTimescale: 600)
    player?.seek(to: t, toleranceBefore: d, toleranceAfter: d) { [weak self] _ in self?.state() }
  }

  private func close() {
    if let t = timer { player?.removeTimeObserver(t) }
    timer = nil
    watch = []
    itemWatch = []
    notes.forEach(NotificationCenter.default.removeObserver)
    notes = []
    if let o = endNote { NotificationCenter.default.removeObserver(o) }
    endNote = nil
    if pip?.isPictureInPictureActive == true { pip?.stopPictureInPicture() }
    pip = nil
    player?.replaceCurrentItem(with: nil)
    video.playerLayer.player = nil
    player = nil
    remote(false)
    MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    if let b = before { UIScreen.main.brightness = b }
    before = nil
    UIApplication.shared.isIdleTimerDisabled = false
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  /// Verpackt eine Datei ohne Umrechnen neu, damit der Index vorn steht.
  private func remux(_ from: String, _ to: String, _ result: @escaping FlutterResult) {
    let out = URL(fileURLWithPath: to)
    try? FileManager.default.removeItem(at: out)
    guard let e = AVAssetExportSession(asset: AVURLAsset(url: URL(fileURLWithPath: from)), presetName: AVAssetExportPresetPassthrough) else { return result(false) }
    e.outputURL = out
    e.outputFileType = .mp4
    e.shouldOptimizeForNetworkUse = true
    e.exportAsynchronously { DispatchQueue.main.async { result(e.status == .completed) } }
  }

  // MARK: Spuren

  private func selectAudio() {
    guard audioIndex >= 0, let item = player?.currentItem else { return }
    let n = audioIndex
    item.asset.loadMediaSelectionGroup(for: .audible) { group, _ in
      guard let g = group, n < g.options.count else { return }
      DispatchQueue.main.async { item.select(g.options[n], in: g) }
    }
  }

  /// Untertitel zeichnet sonst Dart. Nur bei AirPlay muss sie der Player selbst zeigen.
  private func selectSubs() {
    guard let item = player?.currentItem else { return }
    let on = nativeSubs
    item.asset.loadMediaSelectionGroup(for: .legible) { group, _ in
      guard let g = group else { return }
      DispatchQueue.main.async { item.select(on ? g.options.first : nil, in: g) }
    }
  }

  // MARK: Zustand

  private func status() {
    guard let p = player else { return }
    // Pause von außen (Kopfhörer, AirPlay-Gerät, Bild in Bild)
    if p.timeControlStatus == .paused, wants, p.currentItem?.status == .readyToPlay { wants = false }
    if p.timeControlStatus == .playing { wants = true }
    state()
  }

  private func state() {
    guard let p = player, let i = p.currentItem else { return }
    let pos = p.currentTime().seconds, dur = i.duration.seconds
    let buf = i.loadedTimeRanges.map { $0.timeRangeValue.end.seconds }.max() ?? 0
    let loading = i.status == .unknown || p.timeControlStatus == .waitingToPlayAtSpecifiedRate
    sink?(["ev": "state", "pos": Int((pos.isFinite ? pos : 0) * 1000), "dur": Int((dur.isFinite ? dur : 0) * 1000), "buf": Int(buf * 1000), "playing": wants, "loading": loading])
    info[MPMediaItemPropertyPlaybackDuration] = dur.isFinite ? dur : 0
    info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = pos.isFinite ? pos : 0
    info[MPNowPlayingInfoPropertyPlaybackRate] = p.rate
    MPNowPlayingInfoCenter.default().nowPlayingInfo = info
  }

  private func external() {
    let air = AVAudioSession.sharedInstance().currentRoute.outputs.first { $0.portType == .airPlay }
    if let air, !nah { sink?(["ev": "route", "name": air.portName]) }
    aus?.cancel()
    let melde = { [weak self] in
      guard let self else { return }
      self.sink?(["ev": "airplay", "on": self.player?.isExternalPlaybackActive == true, "name": air?.portName ?? "AirPlay"])
    }
    if player?.isExternalPlaybackActive == true || air == nil { return melde() }
    // Beim Wechsel des Streams ist das Bild kurz weg, obwohl das Gerät verbunden bleibt
    let w = DispatchWorkItem(block: melde)
    aus = w
    DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: w)
  }

  private func artwork(_ s: String?) {
    cover = s
    guard let s, let url = URL(string: s) else { return }
    URLSession.shared.dataTask(with: url) { [weak self] d, _, _ in
      guard let d, let img = UIImage(data: d) else { return }
      DispatchQueue.main.async {
        guard self?.cover == s else { return }
        self?.info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: img.size) { _ in img }
      }
    }.resume()
  }

  /// Tasten auf dem Sperrbildschirm und an Kopfhörern.
  private func remote(_ on: Bool) {
    let c = MPRemoteCommandCenter.shared()
    let all: [MPRemoteCommand] = [c.playCommand, c.pauseCommand, c.togglePlayPauseCommand, c.skipForwardCommand, c.skipBackwardCommand, c.changePlaybackPositionCommand]
    all.forEach { $0.removeTarget(nil); $0.isEnabled = on }
    guard on else { return }
    c.skipForwardCommand.preferredIntervals = [10]
    c.skipBackwardCommand.preferredIntervals = [10]
    c.playCommand.addTarget { [weak self] _ in self?.play(); return .success }
    c.pauseCommand.addTarget { [weak self] _ in self?.wants = false; self?.player?.pause(); return .success }
    c.togglePlayPauseCommand.addTarget { [weak self] _ in
      guard let self else { return .commandFailed }
      if self.wants { self.wants = false; self.player?.pause() } else { self.play() }
      return .success
    }
    c.skipForwardCommand.addTarget { [weak self] _ in self?.jump(10); return .success }
    c.skipBackwardCommand.addTarget { [weak self] _ in self?.jump(-10); return .success }
    c.changePlaybackPositionCommand.addTarget { [weak self] e in
      guard let e = e as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
      self?.seek(e.positionTime)
      return .success
    }
  }

  private func jump(_ d: Double) {
    guard let p = player else { return }
    seek(max(0, p.currentTime().seconds + d))
  }

  // MARK: AirPlay, Lautstärke

  /// Auch wenn das Gerät schon vorher gewählt war und sich der Ausgang nicht ändert.
  func routePickerViewDidEndPresentingRoutes(_ v: AVRoutePickerView) { external() }

  private func showRoutes() {
    nah = false
    player?.allowsExternalPlayback = true
    kategorie()
    if route.superview == nil { window?.addSubview(route) }
    route.subviews.compactMap { $0 as? UIButton }.first?.sendActions(for: .touchUpInside)
  }

  private func setVolume(_ v: Float) {
    if volumeView.superview == nil { window?.addSubview(volumeView) }
    let slider = volumeView.subviews.compactMap { $0 as? UISlider }.first
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) { slider?.value = v }
  }

  // MARK: Bild in Bild

  func pictureInPictureControllerDidStartPictureInPicture(_ c: AVPictureInPictureController) { sink?(["ev": "pip", "on": true]) }
  func pictureInPictureControllerDidStopPictureInPicture(_ c: AVPictureInPictureController) {
    if video.superview === window { video.removeFromSuperview() }
    sink?(["ev": "pip", "on": false])
  }
  func pictureInPictureController(_ c: AVPictureInPictureController, failedToStartPictureInPictureWithError error: Error) { sink?(["ev": "pip", "on": false]) }
  func pictureInPictureController(_ c: AVPictureInPictureController, restoreUserInterfaceForPictureInPictureStopWithCompletionHandler done: @escaping (Bool) -> Void) {
    sink?(["ev": "restore"])
    // Der Player-Seite kurz Zeit geben, die Bildfläche wieder aufzunehmen
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { done(true) }
  }
}
