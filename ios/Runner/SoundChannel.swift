import AVFoundation
import Flutter

/// The iOS side of `lib/platform/native_sound_player.dart`. While an alarm rings, AlarmKit plays
/// the ring, and this only waits for the end of each clip.
@MainActor
final class SoundChannel {
  private let channel: FlutterMethodChannel
  private var player: AVAudioPlayer?
  private var timer: Timer?
  private var ended: FlutterResult?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "wakemix/sound", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      MainActor.assumeIsolated { self?.answer(call, result) }
    }
  }

  private func answer(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "missingAudio":
      result((call.arguments as? [String] ?? []).filter { !OwnSounds.has($0) })
    case "addAudio":
      guard let path = arguments["path"] as? String,
        let bytes = arguments["bytes"] as? FlutterStandardTypedData
      else { return result(FlutterError(code: "arguments", message: nil, details: nil)) }
      Task {
        let length = await Task.detached { OwnSounds.add(path: path, data: bytes.data) }.value
        result(length.map { Int(($0 * 1000).rounded()) })
      }
    case "play":
      play(arguments, result)
    case "stop":
      stop()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func play(_ arguments: [String: Any], _ result: @escaping FlutterResult) {
    stop()
    guard let path = arguments["path"] as? String, let from = arguments["from"] as? Double,
      let to = arguments["to"] as? Double, let volume = arguments["volume"] as? Double
    else { return result(FlutterError(code: "arguments", message: nil, details: nil)) }
    if !Self.isRinging {
      do {
        let player = try AVAudioPlayer(contentsOf: Self.file(path))
        // Heard on silent too: the person tapped Play.
        try AVAudioSession.sharedInstance().setCategory(.playback)
        try AVAudioSession.sharedInstance().setActive(true)
        player.volume = Float(volume)
        player.currentTime = from / 1000
        player.play()
        self.player = player
      } catch {
        return result(FlutterError(code: "unreadable", message: "\(error)", details: nil))
      }
    }
    ended = result
    timer = Timer.scheduledTimer(withTimeInterval: (to - from) / 1000, repeats: false) {
      [weak self] _ in MainActor.assumeIsolated { self?.stop() }
    }
  }

  /// Ends what the app plays, not a ring.
  private func stop() {
    timer?.invalidate()
    timer = nil
    if let player {
      player.stop()
      self.player = nil
      try? AVAudioSession.sharedInstance().setActive(
        false, options: .notifyOthersOnDeactivation)
    }
    ended?(nil)
    ended = nil
  }

  private static var isRinging: Bool {
    guard #available(iOS 26.0, *) else { return false }
    return !AlarmStore.shared.ringing().isEmpty
  }

  private static func file(_ path: String) -> URL {
    if OwnSounds.isOwn(path) { return OwnSounds.original(path) }
    let asset = FlutterDartProject.lookupKey(forAsset: AlarmSchedule.onIPhone(path))
    return Bundle.main.bundleURL.appendingPathComponent(asset)
  }
}
