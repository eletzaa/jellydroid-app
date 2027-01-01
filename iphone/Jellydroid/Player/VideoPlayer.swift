import AVFoundation
import AVKit
import MediaPlayer
import SwiftUI
import UIKit

final class VideoView: UIView {
  override class var layerClass: AnyClass { AVPlayerLayer.self }
  var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}

/// Video surface. There is only one video layer, so picture in picture continues when the player page closes.
struct VideoSurface: UIViewRepresentable {
  final class Box: UIView {}
  func makeUIView(context: Context) -> Box {
    let b = Box()
    b.backgroundColor = .black
    videoPlayer.attach(to: b)
    return b
  }
  func updateUIView(_ v: Box, context: Context) {}
  static func dismantleUIView(_ v: Box, coordinator: ()) { videoPlayer.detach(from: v) }
}

let videoPlayer = VideoPlayer()

/// AVPlayer with the system's AirPlay and picture in picture. Interface and Jellyfin session live in Play.
final class VideoPlayer: NSObject, AVPictureInPictureControllerDelegate, AVRoutePickerViewDelegate {
  enum PlayerEvent {
    case progressUpdate(pos: Double, dur: Double, buf: Double, playing: Bool, loading: Bool)
    case playbackEnded, goBack
    case failureText(String)
    case pictureInPicture(Bool)
    case airplay(Bool, String)
    /// An AirPlay device is selected, even if it shows no picture yet.
    case audioOutput(String)
  }

  var notifyListener: ((PlayerEvent) -> Void)?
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
  private var usesOwnOutput = false
  private var offTask: DispatchWorkItem?

  override init() {
    super.init()
    video.backgroundColor = .black
    video.playerLayer.videoGravity = .resizeAspect
    route.prioritizesVideoDevices = true
    route.delegate = self
  }

  // MARK: Video surface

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

  /// Picture in picture needs the layer to stay in the window, behind the interface.
  private func park() {
    guard player != nil, pip?.isPictureInPictureActive == true, let w = window else { return }
    video.frame = CGRect(x: 0, y: 0, width: 160, height: 90)
    w.insertSubview(video, at: 0)
  }

  // MARK: Commands

  var outputVolumeLevel: Double { Double(AVAudioSession.sharedInstance().outputVolume) }
  var screenBrightness: Double { Double(UIScreen.main.brightness) }

  func pause() {
    wants = false
    player?.pause()
  }

  func tempo(_ v: Double) {
    rate = Float(v)
    player?.defaultRate = rate
    if wants { player?.rate = rate }
  }

  func selectAudioTrack(_ n: Int) {
    audioIndex = n
    selectAudio()
  }

  func setBrightness(_ v: Double) {
    if before == nil { before = UIScreen.main.brightness }
    UIScreen.main.brightness = CGFloat(v)
  }

  func setAutomatic(_ enabled: Bool) {
    autoPip = enabled
    pip?.canStartPictureInPictureAutomaticallyFromInline = enabled
  }

  func beginPip() -> Bool {
    guard let p = pip, p.isPictureInPicturePossible else { return false }
    p.startPictureInPicture()
    return true
  }

  /// Otherwise iOS also sends the film to the TV on its own.
  func stayHere() {
    usesOwnOutput = true
    player?.allowsExternalPlayback = false
  }

  /// [audio] is the index of the audio track in the file, [subs] shows the subtitle track of the stream.
  func open(_ url: URL, start: Double, playing: Bool, title: String, line: String, image: String?, audio: Int, subs: Bool = false) {
    applyCategory()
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

  /// With longFormVideo iOS remembers the AirPlay device, otherwise the normal output of the iPhone applies.
  private func applyCategory() {
    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, policy: usesOwnOutput ? .default : .longFormVideo)
  }

  private func make() -> AVPlayer {
    let p = AVPlayer()
    p.allowsExternalPlayback = !usesOwnOutput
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
          if i.status == .failed { self.notifyListener?(.failureText(i.error?.localizedDescription ?? "Unbekannter Fehler")) }
          if i.status == .readyToPlay { self.selectAudio(); self.selectSubs() }
        }
      },
    ]
    if let o = endNote { NotificationCenter.default.removeObserver(o) }
    endNote = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
      self?.wants = false
      self?.notifyListener?(.playbackEnded)
    }
  }
  private var endNote: NSObjectProtocol?

  func play() {
    wants = true
    player?.playImmediately(atRate: rate)
  }

  func seek(_ s: Double) {
    // A few tenths of tolerance, otherwise HLS loads needlessly long when seeking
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

  // MARK: Tracks

  private func selectAudio() {
    guard audioIndex >= 0, let item = player?.currentItem else { return }
    let n = audioIndex
    item.asset.loadMediaSelectionGroup(for: .audible) { group, _ in
      guard let g = group, n < g.options.count else { return }
      DispatchQueue.main.async { item.select(g.options[n], in: g) }
    }
  }

  /// Normally the player page draws subtitles. Only with AirPlay the player has to show them itself.
  private func selectSubs() {
    guard let item = player?.currentItem else { return }
    let on = nativeSubs
    item.asset.loadMediaSelectionGroup(for: .legible) { group, _ in
      guard let g = group else { return }
      DispatchQueue.main.async { item.select(on ? g.options.first : nil, in: g) }
    }
  }

  // MARK: State

  private func status() {
    guard let p = player else { return }
    // Pause from outside (headphones, AirPlay device, picture in picture)
    if p.timeControlStatus == .paused, wants, p.currentItem?.status == .readyToPlay { wants = false }
    if p.timeControlStatus == .playing { wants = true }
    state()
  }

  private func state() {
    guard let p = player, let i = p.currentItem else { return }
    let pos = p.currentTime().seconds, dur = i.duration.seconds
    let buf = i.loadedTimeRanges.map { $0.timeRangeValue.end.seconds }.max() ?? 0
    let loading = i.status == .unknown || p.timeControlStatus == .waitingToPlayAtSpecifiedRate
    notifyListener?(.progressUpdate(pos: pos.isFinite ? pos : 0, dur: dur.isFinite ? dur : 0, buf: buf, playing: wants, loading: loading))
    info[MPMediaItemPropertyPlaybackDuration] = dur.isFinite ? dur : 0
    info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = pos.isFinite ? pos : 0
    info[MPNowPlayingInfoPropertyPlaybackRate] = p.rate
    MPNowPlayingInfoCenter.default().nowPlayingInfo = info
  }

  private func external() {
    let air = AVAudioSession.sharedInstance().currentRoute.outputs.first { $0.portType == .airPlay }
    if let air, !usesOwnOutput { notifyListener?(.audioOutput(air.portName)) }
    offTask?.cancel()
    let announce = { [weak self] in
      guard let self else { return }
      self.notifyListener?(.airplay(self.player?.isExternalPlaybackActive == true, air?.portName ?? "AirPlay"))
    }
    if player?.isExternalPlaybackActive == true || air == nil { return announce() }
    // While the stream changes the picture is briefly gone although the device stays connected
    let w = DispatchWorkItem(block: announce)
    offTask = w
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

  /// Controls on the lock screen and on headphones.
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

  // MARK: AirPlay, volume

  /// Also when the device was selected before and the output does not change.
  func routePickerViewDidEndPresentingRoutes(_ v: AVRoutePickerView) { external() }

  func pickAudioOutput() {
    usesOwnOutput = false
    player?.allowsExternalPlayback = true
    applyCategory()
    if route.superview == nil { window?.addSubview(route) }
    route.subviews.compactMap { $0 as? UIButton }.first?.sendActions(for: .touchUpInside)
  }

  func setOutputVolume(_ v: Double) {
    if volumeView.superview == nil { window?.addSubview(volumeView) }
    let slider = volumeView.subviews.compactMap { $0 as? UISlider }.first
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) { slider?.value = Float(v) }
  }

  // MARK: Picture in picture

  func pictureInPictureControllerDidStartPictureInPicture(_ c: AVPictureInPictureController) { notifyListener?(.pictureInPicture(true)) }
  func pictureInPictureControllerDidStopPictureInPicture(_ c: AVPictureInPictureController) {
    if video.superview === window { video.removeFromSuperview() }
    notifyListener?(.pictureInPicture(false))
  }
  func pictureInPictureController(_ c: AVPictureInPictureController, failedToStartPictureInPictureWithError error: Error) { notifyListener?(.pictureInPicture(false)) }
  func pictureInPictureController(_ c: AVPictureInPictureController, restoreUserInterfaceForPictureInPictureStopWithCompletionHandler done: @escaping (Bool) -> Void) {
    notifyListener?(.goBack)
    // Give the player page a moment to take the video surface back
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { done(true) }
  }
}
