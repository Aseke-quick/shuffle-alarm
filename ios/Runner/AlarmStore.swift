import ActivityKit
import AlarmKit
import AppIntents
import Flutter
import SwiftUI
import os

private let log = Logger(subsystem: "com.asanali.shuffleAlarm", category: "alarms")

/// Keeps the `AlarmSchedule` on the iPhone, and sets AlarmKit's alarms for it (docs/DECISIONS.md,
/// 5.2 and 5.3): one that starts each ring, and a chain of them for its other sounds. It also runs
/// without the app's screen: iOS starts the app for `StopRingIntent`.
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

  /// The work in progress, one after the other, and how much of it there is.
  private var work: Task<Void, Never>?
  private var working = 0

  /// The rings that should ring but do not, and since when this knows it: AlarmKit is about to ring
  /// them, or a tap ended them, and which one, Stop or Snooze, comes a moment later.
  private var quiet: [UUID: Date] = [:]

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
    // The chains stand at fixed moments, so another time zone or clock needs new ones.
    for change in [
      UIApplication.willEnterForegroundNotification,
      UIApplication.significantTimeChangeNotification, .NSSystemTimeZoneDidChange,
    ] {
      Task {
        for await _ in NotificationCenter.default.notifications(named: change).map({ _ in }) {
          await update()
        }
      }
    }
  }

  /// Changes the schedule with `change`, after the rings that are over are taken out of it, and
  /// then sets AlarmKit's alarms for it.
  func update(_ change: @escaping @MainActor (AlarmStore) -> Void = { _ in }) async {
    let before = work
    working += 1
    let task = Task {
      await before?.value
      advance()
      change(self)
      await settle()
      save()
      working -= 1
      if !schedule.fired.isEmpty || ringing().contains(where: { !told.contains($0) }) { onFired?() }
    }
    work = task
    await task.value
  }

  /// The rings that are over, and those that ring and that this run of the app has not taken.
  func takeFired() async -> [(fired: Fired, ringing: Bool)] {
    // Not while it is open what a ring does: the app would take it for one that nobody ended.
    await update()
    while !quiet.isEmpty { try? await Task.sleep(for: .seconds(0.1)) }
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
      store.stopOthers()
    }
    // iOS can suspend the app after this, and the next ring needs its chain.
    while working > 0 { await work?.value }
  }

  /// Snoozes the ring of the AlarmKit alarm `systemId`: the person tapped Snooze outside the app.
  func snoozed(systemId: UUID) async {
    // To the millisecond, as the app keeps it.
    let now = Date(timeIntervalSince1970: (Date.now.timeIntervalSince1970 * 1000).rounded() / 1000)
    await update { store in
      guard let ring = store.schedule.rings.first(where: { $0.systemIds.contains(systemId) }),
        let start = ring.lastStart(until: Self.soon), start > ring.since
      else { return }
      let soundId = ring.soundId(at: now, from: start)
      let back = Ring(
        alarmId: ring.alarmId,
        snooze: .init(
          scheduledFor: ring.snooze?.scheduledFor ?? start,
          startsAt: now + AlarmSchedule.snooze, soundId: soundId ?? ""),
        sounds: ring.sounds(afterSnoozeOf: soundId), since: now)
      store.end(ring, start: start, stoppedAt: nil, snoozedAt: now, tell: true)
      store.schedule.rings.append(back)
      store.stopOthers()
    }
    while working > 0 { await work?.value }
  }

  /// One Stop ends every ring that rings: the chain of another alarm would sound again after it.
  private func stopOthers() {
    let states = states()
    for ring in schedule.rings where ring.isAlerting(in: states) {
      end(ring, start: ring.lastStart(until: Self.soon) ?? .now, stoppedAt: .now, tell: true)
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
        // At its time cap nobody was awake, and another alarm must go on.
        if Date.now.timeIntervalSince(start) < AlarmSchedule.cap - 1 { store.stopOthers() }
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
        ring.systemId.map { quiet[$0] = nil }
        let start = ring.lastStart(until: Self.soon)
        if let start, now.timeIntervalSince(start) < AlarmSchedule.cap { continue }
        end(ring, start: start ?? now, stoppedAt: nil, tell: true)
      } else if let start = ring.lastStart(until: now), start > ring.since {
        let late = now.timeIntervalSince(start)
        // AlarmKit may be about to ring it, or its Stop or Snooze is on the way.
        let since = ring.systemId.flatMap { quiet[$0] } ?? now
        let isSet = ring.systemIds.contains { states[$0] != nil }
        if let id = ring.systemId, late < AlarmSchedule.cap,
          now.timeIntervalSince(since) < (isSet ? 10 : 5)
        {
          if quiet[id] == nil {
            quiet[id] = now
            Task {
              while quiet[id] != nil {
                try? await Task.sleep(for: .seconds(5.1))
                await update()
              }
            }
          }
          continue
        }
        end(ring, start: start, stoppedAt: late < AlarmSchedule.cap ? since : nil, tell: true)
      }
    }
  }

  private func end(
    _ ring: Ring, start: Date, stoppedAt: Date?, snoozedAt: Date? = nil, tell: Bool
  ) {
    ring.systemId.map { quiet[$0] = nil }
    log.info("Ring over, \(Date.now.timeIntervalSince(start)) s after its start")
    if ring.repeats {
      if let id = ring.systemId, states()[id] == .alerting { try? manager.stop(id: id) }
      cancel(ring.links.map(\.id))
    } else {
      cancel(ring.systemIds)
    }
    schedule.finish(
      ring, start: start, stoppedAt: stoppedAt, snoozedAt: snoozedAt, now: .now, tell: tell)
  }

  private func cancel(_ ids: [UUID]) {
    let states = states()
    for id in ids {
      guard let state = states[id] else { continue }
      do {
        if state == .alerting {
          try manager.stop(id: id)
          if self.states()[id] == nil { continue }
        }
        try manager.cancel(id: id)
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
      guard let time = ring.time, !schedule.wanted.contains(time), !isBusy(ring, states)
      else { continue }
      cancel(ring.systemIds)
      schedule.rings.removeAll { $0.systemId == ring.systemId }
    }
    let known = Set(schedule.rings.flatMap(\.systemIds))
    cancel(states.keys.filter { !known.contains($0) })

    for time in schedule.wanted where !schedule.rings.contains(where: { $0.time == time }) {
      schedule.rings.append(
        Ring(alarmId: time.id, time: time, since: .now))
    }
    await setStarts(states)
    // Not set, so nothing rings; the next update tries again.
    schedule.rings.removeAll { $0.systemId == nil && $0.time != nil }
    save()
    await setLinks()
  }

  /// Sets the alarm that starts each ring.
  private func setStarts(_ states: [UUID: Alarm.State]) async {
    for index in schedule.rings.indices {
      var ring = schedule.rings[index]
      if isBusy(ring, states) { continue }
      let old = ring
      let isSet = old.systemId.map { states[$0] != nil } ?? false
      ring.texts = schedule.texts
      if ring.time != nil { ring.sounds = schedule.mixes[ring.alarmId]?.first ?? [] }
      if isSet {
        // Too close to its time to set it again.
        if ring.nextStart(after: .now) != ring.nextStart(after: .now + 5) { continue }
        if ring.texts == old.texts, ring.sounds.first == old.sounds.first {
          schedule.rings[index] = ring
          continue
        }
      }
      do {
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
        ring.systemId = try await set(
          when, texts: ring.texts, sound: Self.alertSound(ring.sounds.first))
        ring.links = []
        ring.linksFrom = nil
        schedule.rings[index] = ring
        cancel(old.systemIds)
      } catch {
        log.error("Could not set an alarm: \(error)")
      }
    }
  }

  /// Sets the chains, soonest ring first. While an alarm rings they wait for its end, so that Stop
  /// and Snooze do not wait for them.
  private func setLinks() async {
    let starts = schedule.rings.indices
      .compactMap { index in
        schedule.rings[index].nextStart(after: .now).map { (index: index, start: $0) }
      }
      .sorted { $0.start < $1.start }
    for (index, start) in starts {
      // The next work sets the rest.
      if working > 1 || !ringing().isEmpty { return }
      let ring = schedule.rings[index]
      let steps = ring.steps(from: start)
      let states = states()
      if ring.systemId == nil || isBusy(ring, states) || start < .now + 5
        || (ring.linksFrom == start && ring.links.map(\.step) == steps
          && ring.links.allSatisfy { states[$0.id] != nil })
      { continue }
      let began = Date.now
      cancel(ring.links.map(\.id))
      schedule.rings[index].links = []
      schedule.rings[index].linksFrom = start
      for step in steps {
        do {
          let id = try await set(
            .fixed(step.at), texts: ring.texts,
            sound: step.sound == nil ? .named("silence.caf") : Self.alertSound(step.sound))
          schedule.rings[index].links.append(Link(id: id, step: step))
        } catch {
          log.error("Could not set a sound of a ring: \(error)")
        }
      }
      save()
      log.info(
        "Set \(self.schedule.rings[index].links.count) of \(steps.count) links in \(Date.now.timeIntervalSince(began)) s")
    }
  }

  /// Whether it rings, or just went quiet and waits for its Stop or Snooze.
  private func isBusy(_ ring: Ring, _ states: [UUID: Alarm.State]) -> Bool {
    ring.isAlerting(in: states) || ring.systemId.map { quiet[$0] != nil } ?? false
  }

  private func set(
    _ when: Alarm.Schedule, texts: RingTexts, sound: AlertConfiguration.AlertSound
  ) async throws -> UUID {
    let id = UUID()
    let title: LocalizedStringResource = "\(texts.title)"
    let snooze = AlarmButton(
      text: "\(texts.snooze)", textColor: .white, systemImageName: "moon.zzz.fill")
    let alert: AlarmPresentation.Alert
    if #available(iOS 26.1, *) {
      alert = .init(title: title, secondaryButton: snooze, secondaryButtonBehavior: .custom)
    } else {
      alert = .init(
        title: title,
        stopButton: AlarmButton(
          text: "\(texts.stop)", textColor: .white, systemImageName: "stop.fill"),
        secondaryButton: snooze, secondaryButtonBehavior: .custom)
    }
    _ = try await manager.schedule(
      id: id,
      configuration: .alarm(
        schedule: when,
        attributes: AlarmAttributes(
          presentation: AlarmPresentation(alert: alert), metadata: RingMetadata(),
          tintColor: Color(red: 1, green: 0.51, blue: 0.4)),
        stopIntent: StopRingIntent(systemId: id),
        secondaryIntent: SnoozeRingIntent(systemId: id), sound: sound))
    return id
  }

  private static let weekdays: [Locale.Weekday] = [
    .monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday,
  ]

  /// The file of a sound: a Flutter asset in the app's bundle, or the person's own in
  /// `Library/Sounds`. The default sound without one.
  private static func alertSound(_ sound: RingSound?) -> AlertConfiguration.AlertSound {
    guard let sound, !sound.path.isEmpty else { return .default }
    if OwnSounds.isOwn(sound.path) {
      let name = OwnSounds.alarmFile(sound)
      return OwnSounds.length(of: name) == nil ? .default : .named(name)
    }
    let path = FlutterDartProject.lookupKey(forAsset: AlarmSchedule.onIPhone(sound.path))
    guard FileManager.default.fileExists(atPath: Bundle.main.bundleURL.appending(path: path).path)
    else {
      log.error("No sound at \(path)")
      return .default
    }
    return .named(path)
  }

  /// Every sound that rings, now or later.
  var sounds: [RingSound] { schedule.sounds }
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

/// Runs when Snooze is tapped on the alarm that iOS shows, also when the app is closed: it ends the
/// ring, and sets the one that comes back.
@available(iOS 26.0, *)
struct SnoozeRingIntent: LiveActivityIntent {
  static let title: LocalizedStringResource = "Snooze"
  static let isDiscoverable = false

  @Parameter(title: "Alarm") var systemId: String

  init() {}

  init(systemId: UUID) { self.systemId = systemId.uuidString }

  func perform() async throws -> some IntentResult {
    if let id = UUID(uuidString: systemId) { await AlarmStore.shared.snoozed(systemId: id) }
    return .result()
  }
}
