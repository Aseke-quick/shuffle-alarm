import AlarmKit
import Flutter
import UIKit

/// The iOS side of `lib/platform/ios/`: the alarms, and their permission. Before iOS 26 there is
/// no AlarmKit, so it sets nothing and says that a newer system is needed.
@MainActor
final class AlarmChannel {
  private let alarms: FlutterMethodChannel
  private let permissions: FlutterMethodChannel

  init(messenger: FlutterBinaryMessenger) {
    alarms = FlutterMethodChannel(name: "wakemix/alarms", binaryMessenger: messenger)
    permissions = FlutterMethodChannel(name: "wakemix/permissions", binaryMessenger: messenger)
    alarms.setMethodCallHandler { call, result in
      guard #available(iOS 26.0, *) else {
        result(call.method == "takeFired" ? [] : call.method == "isRinging" ? false : nil)
        return
      }
      Task { @MainActor in result(await Self.answer(call)) }
    }
    permissions.setMethodCallHandler { call, result in
      guard #available(iOS 26.0, *) else {
        result(call.method == "missing" ? ["newerSystem"] : nil)
        return
      }
      Task { @MainActor in result(await Self.answerPermission(call)) }
    }
    if #available(iOS 26.0, *) {
      let alarms = alarms
      AlarmStore.shared.onFired = { alarms.invokeMethod("fired", arguments: nil) }
    }
  }

  @available(iOS 26.0, *)
  private static func answer(_ call: FlutterMethodCall) async -> Any? {
    let store = AlarmStore.shared
    let arguments = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "takeFired":
      return await store.takeFired().map { fired, ringing in
        [
          "id": fired.alarmId,
          "scheduledFor": fired.scheduledFor.milliseconds,
          "startsAt": fired.startsAt.milliseconds,
          "snoozedSoundId": fired.snoozedSoundId as Any? ?? NSNull(),
          "soundIds": fired.soundIds,
          "stoppedAt": fired.stoppedAt?.milliseconds as Any? ?? NSNull(),
          "snoozedAt": fired.snoozedAt?.milliseconds as Any? ?? NSNull(),
          "ringing": ringing,
        ] as [String: Any]
      }
    case "isRinging":
      return !store.ringing().isEmpty
    case "setAlarms":
      let wanted = (call.arguments as? [[String: Any]] ?? []).compactMap { alarm -> AlarmTime? in
        guard let id = alarm["id"] as? String, let hour = alarm["hour"] as? Int,
          let minute = alarm["minute"] as? Int, let days = alarm["days"] as? [Int]
        else { return nil }
        return AlarmTime(id: id, hour: hour, minute: minute, days: Set(days))
      }
      await store.edit { $0.wanted = wanted }
    case "setMixes":
      let mixes = (arguments["mixes"] as? [String: [[Any]]] ?? [:])
        .mapValues { $0.map(sounds) }
      await prepare(Array(mixes.values.joined().joined()))
      await store.edit {
        $0.mixes = mixes
        $0.texts.title = arguments["title"] as? String ?? $0.texts.title
        $0.texts.stop = arguments["stop"] as? String ?? $0.texts.stop
        $0.texts.snooze = arguments["snooze"] as? String ?? $0.texts.snooze
      }
      let used = store.sounds
      await Task.detached { OwnSounds.keepOnly(used) }.value
    case "snooze":
      guard let id = arguments["id"] as? String, let scheduledFor = date(arguments["scheduledFor"]),
        let startsAt = date(arguments["at"]), let soundId = arguments["soundId"] as? String
      else { return FlutterError(code: "arguments", message: nil, details: nil) }
      let mix = sounds(arguments["mix"] as? [Any] ?? [])
      await prepare(mix)
      let ring = Ring(
        alarmId: id,
        snooze: .init(scheduledFor: scheduledFor, startsAt: startsAt, soundId: soundId),
        sounds: mix, since: .now)
      await store.edit { $0.rings.append(ring) }
    case "endRing", "cancelSnooze":
      guard let id = arguments["id"] as? String, let scheduledFor = date(arguments["scheduledFor"])
      else { return FlutterError(code: "arguments", message: nil, details: nil) }
      if call.method == "endRing" {
        await store.endRing(alarmId: id, scheduledFor: scheduledFor)
      } else {
        await store.cancelSnooze(alarmId: id, scheduledFor: scheduledFor)
      }
    default:
      return FlutterMethodNotImplemented
    }
    return nil
  }

  @available(iOS 26.0, *)
  private static func answerPermission(_ call: FlutterMethodCall) async -> Any? {
    let manager = AlarmManager.shared
    switch call.method {
    case "missing":
      return manager.authorizationState == .authorized ? [] : ["alarms"]
    case "request":
      if manager.authorizationState == .denied {
        // iOS asks only once.
        if let url = URL(string: UIApplication.openSettingsURLString) {
          await UIApplication.shared.open(url)
        }
        return nil
      }
      do {
        _ = try await manager.requestAuthorization()
      } catch {
        return FlutterError(code: "request", message: "\(error)", details: nil)
      }
      await AlarmStore.shared.update()
      return nil
    default:
      return FlutterMethodNotImplemented
    }
  }

  /// Away from the main thread: a song takes a moment.
  private static func prepare(_ sounds: [RingSound]) async {
    await Task.detached { OwnSounds.prepare(sounds) }.value
  }

  /// The sounds of a mix. Each clip is a list: the sound id, its path, where its part of the file
  /// starts and ends in milliseconds, and its volume, which AlarmKit cannot set.
  private static func sounds(_ mix: [Any]) -> [RingSound] {
    mix.compactMap { clip in
      guard let clip = clip as? [Any], clip.count > 3, let id = clip[0] as? String,
        let path = clip[1] as? String, let from = clip[2] as? Double, let to = clip[3] as? Double
      else { return nil }
      return RingSound(id: id, path: path, from: from / 1000, length: (to - from) / 1000)
    }
  }

  private static func date(_ milliseconds: Any?) -> Date? {
    (milliseconds as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue / 1000) }
  }
}

extension Date {
  fileprivate var milliseconds: Int { Int((timeIntervalSince1970 * 1000).rounded()) }
}
