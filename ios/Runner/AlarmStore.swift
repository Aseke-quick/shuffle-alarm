import ActivityKit
import AlarmKit
import AppIntents
import Flutter
import SwiftUI
import os

private let log = Logger(subsystem: "com.asanali.shuffleAlarm", category: "alarms")

/// Keeps the `AlarmSchedule` on the iPhone, and sets AlarmKit's alarms for it (docs/DECISIONS.md,
/// 5.2). It also runs without the app's screen: iOS starts the app for `StopRingIntent`.
@available(iOS 26.0, *)
@MainActor
final class AlarmStore {
  static let shared = AlarmStore()

  /// Tells the app, if it runs, to take the rings.
  var onFired: (() -> Void)?

  private var schedule: AlarmSchedule
  private var manager: AlarmManager { .shared }

  /// The rings that ring and that this run of the app took.
  private var told: [Fired] = []

  /// The work in progress, one after the other.
  private var work: Task<Void, Never>?

  /// Readable also before the first unlock after a restart, when Stop can already be tapped.
  private static let file = URL.applicationSupportDirectory.appending(path: "alarm_schedule.json")

  private init() {
    if let data = try? Data(contentsOf: Self.file),
      let saved = try? JSONDecoder().decode(AlarmSchedule.self, from: data)
    {
      schedule = saved
    } else {
      // The app gives its alarms again when it opens.
      schedule = AlarmSchedule()
    }
  }

  private func save() {
    do {
      try FileManager.default.createDirectory(
        at: .applicationSupportDirectory, withIntermediateDirectories: true)
      try JSONEncoder().encode(schedule).write(to: Self.file, options: [.atomic, .noFileProtection])
    } catch {
      log.error("Could not save the alarm schedule: \(error)")
    }
  }

  /// Watches AlarmKit from the start of the app on.
  func start() {
    Task {
      for await _ in manager.alarmUpdates { await update() }
    }
    Task {
      for await _ in manager.authorizationUpdates { await update() }
    }
  }

  /// Changes the schedule with `change`, after the rings that are over are taken out of it, and
  /// then sets AlarmKit's alarms for it.
  func update(_ change: @escaping @MainActor (AlarmStore) -> Void = { _ in }) async {
    let before = work
    let task = Task {
      await before?.value
      advance()
      change(self)
      await settle()
      save()
      if !schedule.fired.isEmpty || ringing().contains(where: { !told.contains($0) }) { onFired?() }
    }
    work = task
    await task.value
  }

  /// The rings that are over, and those that ring and that this run of the app has not taken.
  func takeFired() async -> [(fired: Fired, ringing: Bool)] {
    var over: [Fired] = []
    var new: [Fired] = []
    await update { store in
      over = store.schedule.fired
      store.schedule.fired = []
      let ringing = store.ringing()
      new = ringing.filter { !store.told.contains($0) }
      store.told = ringing
    }
    return over.map { ($0, false) } + new.map { ($0, true) }
  }

  /// The rings that ring now.
  func ringing() -> [Fired] {
    let states = states()
    return schedule.rings.compactMap { ring in
      guard ring.isAlerting(in: states), let start = ring.lastStart(until: Self.soon) else {
        return nil
      }
      return Fired(ring, startsAt: start, stoppedAt: nil)
    }
  }

  /// Ends the ring of the AlarmKit alarm `systemId`: the person tapped Stop outside the app.
  func stopped(systemId: UUID) async {
    let now = Date.now
    await update { store in
      // `advance` can have noticed it already.
      guard let ring = store.schedule.rings.first(where: { $0.systemIds.contains(systemId) }),
        let start = ring.lastStart(until: Self.soon), start > ring.since
      else { return }
      store.end(ring, start: start, stoppedAt: now, tell: true)
    }
  }

  /// Ends the ring that the app ended itself, and wrote in its log.
  func endRing(alarmId: String, scheduledFor: Date) async {
    await update { store in
      let states = store.states()
      for ring in store.schedule.rings where ring.alarmId == alarmId && ring.isAlerting(in: states) {
        guard let start = ring.lastStart(until: Self.soon),
          abs((ring.snooze?.scheduledFor ?? start).timeIntervalSince(scheduledFor)) < 1
        else { continue }
        store.end(ring, start: start, stoppedAt: nil, tell: false)
      }
    }
  }

  /// Changes what the app wants to ring.
  func edit(_ change: @escaping @MainActor (inout AlarmSchedule) -> Void) async {
    await update { change(&$0.schedule) }
  }

  func cancelSnooze(alarmId: String, scheduledFor: Date) async {
    await update { store in
      let ends = store.schedule.rings.filter {
        guard $0.alarmId == alarmId, let snooze = $0.snooze else { return false }
        return abs(snooze.scheduledFor.timeIntervalSince(scheduledFor)) < 1
      }
      for ring in ends { store.cancel(ring.systemIds) }
      store.schedule.rings.removeAll(where: ends.contains)
    }
  }

  /// A moment ahead, as an alarm can alert just before its time.
  private static var soon: Date { .now.addingTimeInterval(30) }

  /// What AlarmKit's alarms do. None when it cannot say.
  private func states() -> [UUID: Alarm.State] {
    do {
      return Dictionary(uniqueKeysWithValues: try manager.alarms.map { ($0.id, $0.state) })
    } catch {
      log.error("Could not read AlarmKit's alarms: \(error)")
      return [:]
    }
  }

  /// Takes out the rings that are over: after their cap, and those that ended without
  /// `StopRingIntent`, such as while the iPhone was off.
  private func advance() {
    let now = Date.now
    let states = states()
    for ring in schedule.rings {
      if ring.isAlerting(in: states) {
        let start = ring.lastStart(until: Self.soon)
        if let start, now.timeIntervalSince(start) < AlarmSchedule.cap { continue }
        end(ring, start: start ?? now, stoppedAt: nil, tell: true)
      } else if let start = ring.lastStart(until: now), start > ring.since {
        let late = now.timeIntervalSince(start)
        // AlarmKit may be about to ring it, or its Stop is on the way.
        if late < 5, ring.systemIds.contains(where: { states[$0] != nil }) { continue }
        end(ring, start: start, stoppedAt: late < AlarmSchedule.cap ? now : nil, tell: true)
      }
    }
  }

  private func end(_ ring: Ring, start: Date, stoppedAt: Date?, tell: Bool) {
    log.info("Ring over, \(Date.now.timeIntervalSince(start)) s after its start")
    if ring.repeats {
      let states = states()
      for id in ring.systemIds where states[id] == .alerting { try? manager.stop(id: id) }
    } else {
      cancel(ring.systemIds)
    }
    schedule.finish(ring, start: start, stoppedAt: stoppedAt, now: .now, tell: tell)
  }

  private func cancel(_ ids: [UUID]) {
    let states = states()
    for id in ids {
      guard let state = states[id] else { continue }
      do {
        if state == .alerting { try manager.stop(id: id) }
        if self.states()[id] != nil { try manager.cancel(id: id) }
      } catch {
        log.error("Could not cancel an alarm: \(error)")
      }
    }
  }

  /// Sets AlarmKit's alarms as the schedule says. Without the permission it sets none: AlarmKit
  /// would ask for it, and only a tap on the permission screen may ask.
  private func settle() async {
    guard manager.authorizationState == .authorized else { return }
    let states = states()
    for ring in schedule.rings {
      guard let time = ring.time, !schedule.wanted.contains(time), !ring.isAlerting(in: states)
      else { continue }
      cancel(ring.systemIds)
      schedule.rings.removeAll { $0.systemIds == ring.systemIds }
    }
    let known = Set(schedule.rings.flatMap(\.systemIds))
    cancel(states.keys.filter { !known.contains($0) })

    for time in schedule.wanted where !schedule.rings.contains(where: { $0.time == time }) {
      schedule.rings.append(
        Ring(alarmId: time.id, time: time, title: "", systemIds: [], since: .now))
    }
    for index in schedule.rings.indices {
      var ring = schedule.rings[index]
      if ring.isAlerting(in: states) { continue }
      let isSet = ring.systemIds.contains { states[$0] != nil }
      let old = ring
      ring.title = schedule.title
      if ring.time != nil { ring.sound = schedule.nextSound(of: ring.alarmId) }
      if isSet {
        if ring == old { continue }
        // Too close to its time to set it again.
        let next = ring.lastStart(until: .now.addingTimeInterval(5))
        if let next, next > .now { continue }
      }
      do {
        let id = try await set(ring)
        ring.systemIds = [id]
        schedule.rings[index] = ring
        cancel(old.systemIds)
      } catch {
        log.error("Could not set an alarm: \(error)")
      }
    }
    // Not set, so nothing rings; the next update tries again.
    schedule.rings.removeAll { $0.systemIds.isEmpty && $0.time != nil }
  }

  private func set(_ ring: Ring) async throws -> UUID {
    let id = UUID()
    let title: LocalizedStringResource = "\(ring.title)"
    let alert: AlarmPresentation.Alert
    if #available(iOS 26.1, *) {
      alert = .init(title: title)
    } else {
      alert = .init(
        title: title,
        stopButton: AlarmButton(
          text: "\(schedule.stop)", textColor: .white, systemImageName: "stop.fill"))
    }
    let when: Alarm.Schedule
    if let snooze = ring.snooze {
      when = .fixed(snooze.startsAt)
    } else {
      // By the clock of the iPhone, so it follows a change of the time zone.
      let time = ring.time!
      let days = time.days.sorted().map { Self.weekdays[$0 - 1] }
      when = .relative(
        .init(
          time: .init(hour: time.hour, minute: time.minute),
          repeats: days.isEmpty ? .never : .weekly(days)))
    }
    _ = try await manager.schedule(
      id: id,
      configuration: .alarm(
        schedule: when,
        attributes: AlarmAttributes(
          presentation: AlarmPresentation(alert: alert), metadata: RingMetadata(),
          tintColor: Color(red: 1, green: 0.51, blue: 0.4)),
        stopIntent: StopRingIntent(systemId: id), sound: Self.alertSound(ring.sound)))
    log.info("Set an alarm, sound \(ring.sound?.id ?? "default")")
    return id
  }

  private static let weekdays: [Locale.Weekday] = [
    .monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday,
  ]

  /// The sound by its path in the app's bundle, where Flutter's assets are.
  private static func alertSound(_ sound: RingSound?) -> AlertConfiguration.AlertSound {
    guard let sound else { return .default }
    let path = FlutterDartProject.lookupKey(forAsset: sound.path)
    guard FileManager.default.fileExists(atPath: Bundle.main.bundleURL.appending(path: path).path)
    else {
      log.error("No sound at \(path)")
      return .default
    }
    return .named(path)
  }
}

@available(iOS 26.0, *)
extension Ring {
  fileprivate func isAlerting(in states: [UUID: Alarm.State]) -> Bool {
    systemIds.contains { states[$0] == .alerting }
  }
}

@available(iOS 26.0, *)
struct RingMetadata: AlarmMetadata {}

/// Runs when Stop is tapped on the alarm that iOS shows, also when the app is closed: it ends the
/// whole ring, and notes the time for the log.
@available(iOS 26.0, *)
struct StopRingIntent: LiveActivityIntent {
  static let title: LocalizedStringResource = "Stop"
  static let isDiscoverable = false

  @Parameter(title: "Alarm") var systemId: String

  init() {}

  init(systemId: UUID) { self.systemId = systemId.uuidString }

  func perform() async throws -> some IntentResult {
    if let id = UUID(uuidString: systemId) { await AlarmStore.shared.stopped(systemId: id) }
    return .result()
  }
}
