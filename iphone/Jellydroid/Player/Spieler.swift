import AVFoundation
import AVKit
import MediaPlayer
import SwiftUI
import UIKit

final class VideoView: UIView {
  override class var layerClass: AnyClass { AVPlayerLayer.self }
  var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}

/// Bildfläche. Das Videobild selbst gibt es nur einmal, damit Bild in Bild weiterläuft, wenn die Player-Seite geschlossen wird.
struct Videobild: UIViewRepresentable {
  final class Box: UIView {}
  func makeUIView(context: Context) -> Box {
    let b = Box()
    b.backgroundColor = .black
    spieler.attach(to: b)
    return b
  }
  func updateUIView(_ v: Box, context: Context) {}
  static func dismantleUIView(_ v: Box, coordinator: ()) { spieler.detach(from: v) }
}

let spieler = Spieler()

/// AVPlayer mit AirPlay und Bild in Bild vom System. Oberfläche und Jellyfin-Sitzung liegen in Play.
final class Spieler: NSObject, AVPictureInPictureControllerDelegate, AVRoutePickerViewDelegate {
  enum Ereignis {
    case stand(pos: Double, dur: Double, buf: Double, playing: Bool, loading: Bool)
    case ende, zurueck
    case fehler(String)
    case bildInBild(Bool)
    case airplay(Bool, String)
    /// Ein AirPlay-Gerät ist gewählt, auch wenn es noch kein Bild hat.
    case ausgang(String)
  }

  var melde: ((Ereignis) -> Void)?
  private let video = VideoView()
  private let route = AVRoutePickerView(frame: CGRect(x: -100, y: -100, width: 40, height: 40))
  private let volumeView = MPVolumeView(frame: CGRect(x: -2000, y: -2000, width: 1, height: 1))
  private var player: AVPlayer?
  private var pip: AVPictureInPictureController?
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

  override init() {
    super.init()
    video.backgroundColor = .black
    video.playerLayer.videoGravity = .resizeAspect
    route.prioritizesVideoDevices = true
    route.delegate = self
  }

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

  var lautstaerke: Double { Double(AVAudioSession.sharedInstance().outputVolume) }
  var helligkeit: Double { Double(UIScreen.main.brightness) }

  func pause() {
    wants = false
    player?.pause()
  }

  func tempo(_ v: Double) {
    rate = Float(v)
    player?.defaultRate = rate
    if wants { player?.rate = rate }
  }

  func tonspur(_ n: Int) {
    audioIndex = n
    selectAudio()
  }

  func setzeHelligkeit(_ v: Double) {
    if before == nil { before = UIScreen.main.brightness }
    UIScreen.main.brightness = CGFloat(v)
  }

  func vonSelbst(_ an: Bool) {
    autoPip = an
    pip?.canStartPictureInPictureAutomaticallyFromInline = an
  }

  func startePip() -> Bool {
    guard let p = pip, p.isPictureInPicturePossible else { return false }
    p.startPictureInPicture()
    return true
  }

  /// Sonst schickt iOS den Film zusätzlich selbst an den Fernseher.
  func hierbleiben() {
    nah = true
    player?.allowsExternalPlayback = false
  }

  /// [audio] ist die wievielte Tonspur der Datei, [subs] zeigt die Untertitelspur des Streams.
  func open(_ url: URL, start: Double, playing: Bool, title: String, line: String, image: String?, audio: Int, subs: Bool = false) {
    kategorie()
    try? AVAudioSession.sharedInstance().setActive(true)
    audioIndex = audio
    nativeSubs = subs
    wants = playing
    let p = player ?? make(), item = AVPlayerItem(url: url)
    item.canUseNetworkResourcesForLiveStreamingWhilePaused = true
    watchItem(item)
    p.replaceCurrentItem(with: item)
    if start > 0 { item.seek(to: CMTime(seconds: start, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: CMTime(seconds: 1, preferredTimescale: 600), completionHandler: nil) }
    if wants { p.playImmediately(atRate: rate) } else { p.pause() }
    UIApplication.shared.isIdleTimerDisabled = true
    info = [MPMediaItemPropertyTitle: title, MPMediaItemPropertyArtist: line]
    artwork(image)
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
    p.defaultRate = rate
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
          if i.status == .failed { self.melde?(.fehler(i.error?.localizedDescription ?? "Unbekannter Fehler")) }
          if i.status == .readyToPlay { self.selectAudio(); self.selectSubs() }
        }
      },
    ]
    if let o = endNote { NotificationCenter.default.removeObserver(o) }
    endNote = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
      self?.wants = false
      self?.melde?(.ende)
    }
  }
  private var endNote: NSObjectProtocol?

  func play() {
    wants = true
    player?.playImmediately(atRate: rate)
  }

  func seek(_ s: Double) {
    // Ein paar Zehntel Spielraum, sonst lädt HLS beim Spulen unnötig lange
    let t = CMTime(seconds: s, preferredTimescale: 600), d = CMTime(seconds: 0.3, preferredTimescale: 600)
    player?.seek(to: t, toleranceBefore: d, toleranceAfter: d) { [weak self] _ in self?.state() }
  }

  func close() {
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

  // MARK: Spuren

  private func selectAudio() {
    guard audioIndex >= 0, let item = player?.currentItem else { return }
    let n = audioIndex
    item.asset.loadMediaSelectionGroup(for: .audible) { group, _ in
      guard let g = group, n < g.options.count else { return }
      DispatchQueue.main.async { item.select(g.options[n], in: g) }
    }
  }

  /// Untertitel zeichnet sonst die Player-Seite. Nur bei AirPlay muss sie der Player selbst zeigen.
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
    melde?(.stand(pos: pos.isFinite ? pos : 0, dur: dur.isFinite ? dur : 0, buf: buf, playing: wants, loading: loading))
    info[MPMediaItemPropertyPlaybackDuration] = dur.isFinite ? dur : 0
    info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = pos.isFinite ? pos : 0
    info[MPNowPlayingInfoPropertyPlaybackRate] = p.rate
    MPNowPlayingInfoCenter.default().nowPlayingInfo = info
  }

  private func external() {
    let air = AVAudioSession.sharedInstance().currentRoute.outputs.first { $0.portType == .airPlay }
    if let air, !nah { melde?(.ausgang(air.portName)) }
    aus?.cancel()
    let sage = { [weak self] in
      guard let self else { return }
      self.melde?(.airplay(self.player?.isExternalPlaybackActive == true, air?.portName ?? "AirPlay"))
    }
    if player?.isExternalPlaybackActive == true || air == nil { return sage() }
    // Beim Wechsel des Streams ist das Bild kurz weg, obwohl das Gerät verbunden bleibt
    let w = DispatchWorkItem(block: sage)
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

  func waehleAusgang() {
    nah = false
    player?.allowsExternalPlayback = true
    kategorie()
    if route.superview == nil { window?.addSubview(route) }
    route.subviews.compactMap { $0 as? UIButton }.first?.sendActions(for: .touchUpInside)
  }

  func setzeLautstaerke(_ v: Double) {
    if volumeView.superview == nil { window?.addSubview(volumeView) }
    let slider = volumeView.subviews.compactMap { $0 as? UISlider }.first
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) { slider?.value = Float(v) }
  }

  // MARK: Bild in Bild

  func pictureInPictureControllerDidStartPictureInPicture(_ c: AVPictureInPictureController) { melde?(.bildInBild(true)) }
  func pictureInPictureControllerDidStopPictureInPicture(_ c: AVPictureInPictureController) {
    if video.superview === window { video.removeFromSuperview() }
    melde?(.bildInBild(false))
  }
  func pictureInPictureController(_ c: AVPictureInPictureController, failedToStartPictureInPictureWithError error: Error) { melde?(.bildInBild(false)) }
  func pictureInPictureController(_ c: AVPictureInPictureController, restoreUserInterfaceForPictureInPictureStopWithCompletionHandler done: @escaping (Bool) -> Void) {
    melde?(.zurueck)
    // Der Player-Seite kurz Zeit geben, die Bildfläche wieder aufzunehmen
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { done(true) }
  }
}
