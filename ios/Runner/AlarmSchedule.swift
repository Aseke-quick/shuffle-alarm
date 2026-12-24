import Foundation

/// The time of an alarm that is on. `days` has the repeat days, 1 for Monday to 7 for Sunday; a
/// one-time alarm has none.
struct AlarmTime: Codable, Equatable {
  var id: String
  var hour: Int
  var minute: Int
  var days: Set<Int>
}

/// A sound of a mix, and the part of its file that plays, in seconds.
struct RingSound: Codable, Equatable {
  var id: String

  /// An asset path, or `user:<id>` for one of the person's own.
  var path: String
  var from: TimeInterval = 0
  var length: TimeInterval = 29
}

/// The AlarmKit alarm that takes over from the one before it in a ring.
struct Link: Codable, Equatable {
  var id: UUID
  var step: Step

  struct Step: Codable, Equatable {
    var at: Date

    /// Null: silence, which ends the sound of a ring that nobody stopped.
    var sound: RingSound?
  }
}

/// The texts that iOS shows with a ring, in the language of the app.
struct RingTexts: Codable, Equatable {
  var title = "Wakemix"
  var stop = "Stop"
  var snooze = "Snooze"
}

/// An alarm, or the end of a snooze, that is set in AlarmKit.
struct Ring: Codable, Equatable {
  var alarmId: String

  /// Null for a snooze, which has `snooze`.
  var time: AlarmTime?
  var snooze: Snooze?

  /// The mix of its next ring, in play order. None: the default sound of the iPhone.
  var sounds: [RingSound] = []
  var texts = RingTexts()

  /// The AlarmKit alarm that starts the ring with the first sound. AlarmKit repeats it by itself.
  var systemId: UUID?

  /// The alarms that play the rest of the ring that starts at `linksFrom`. AlarmKit cannot repeat
  /// them, so each ring gets new ones.
  var links: [Link] = []
  var linksFrom: Date?

  /// The rings until this moment are over, or were before the alarm was set.
  var since: Date

  struct Snooze: Codable, Equatable {
    var scheduledFor: Date
    var startsAt: Date
    var soundId: String
  }

  /// All its AlarmKit alarms: Stop ends all of them.
  var systemIds: [UUID] { (systemId.map { [$0] } ?? []) + links.map(\.id) }

  /// The sounds of the ring that started at `start`. Without links the first one repeats.
  func soundIds(from start: Date) -> [String] {
    let first = sounds.first.map { [$0.id] } ?? []
    guard let linksFrom, abs(linksFrom.timeIntervalSince(start)) < 1 else { return first }
    return first + links.compactMap(\.step.sound?.id)
  }

  /// The sound that plays at `now` in the ring that started at `start`.
  func soundId(at now: Date, from start: Date) -> String? {
    guard let linksFrom, abs(linksFrom.timeIntervalSince(start)) < 1 else {
      return sounds.first?.id
    }
    return links.last { $0.step.sound != nil && $0.step.at <= now }?.step.sound?.id
      ?? sounds.first?.id
  }

  /// The mix of the ring after a Snooze while the sound with `soundId` played: every sound of this
  /// ring once, on from the next one, and so on until the time cap. The app reads the order back
  /// from the ids, so each round has each sound once, as in `ShuffleBag`.
  func sounds(afterSnoozeOf soundId: String?) -> [RingSound] {
    var round: [RingSound] = []
    for sound in sounds {
      if round.contains(where: { $0.id == sound.id }) { break }
      round.append(sound)
    }
    // The last sound of a ring is cut short at the time cap.
    if round.count > 1, round.count == sounds.count { round.removeLast() }
    if let index = round.firstIndex(where: { $0.id == soundId }) {
      round = Array(round[(index + 1)...] + round[...index])
    }
    let length = round.reduce(0) { $0 + $1.length }
    guard length > 0 else { return round }
    return (0..<Int((AlarmSchedule.cap / length).rounded(.up))).flatMap { _ in round }
  }

  /// What follows its first sound when it starts at `start`: each sound when the one before it
  /// ends, and silence at the time cap.
  func steps(from start: Date) -> [Link.Step] {
    var steps: [Link.Step] = []
    var at: TimeInterval = 0
    for (index, sound) in sounds.enumerated() {
      if index > 0 { steps.append(.init(at: start + at, sound: sound)) }
      at += sound.length
      if at >= AlarmSchedule.cap { break }
    }
    return steps + [.init(at: start + AlarmSchedule.cap, sound: nil)]
  }

  /// Whether it can ring again after a ring.
  var repeats: Bool { !(time?.days.isEmpty ?? true) }

  /// When it last rang by the clock, at `end` or before; null if that is more than a week ago.
  func lastStart(until end: Date, calendar: Calendar = .current) -> Date? {
    if let snooze { return snooze.startsAt <= end ? snooze.startsAt : nil }
    return (0...7).lazy.compactMap { start(-$0, daysFrom: end, calendar) }.first { $0 <= end }
  }

  /// When it rings next by the clock, after `now`; null for a snooze that is over.
  func nextStart(after now: Date, calendar: Calendar = .current) -> Date? {
    if let snooze { return snooze.startsAt > now ? snooze.startsAt : nil }
    return (0...7).lazy.compactMap { start($0, daysFrom: now, calendar) }.first { $0 > now }
  }

  /// Its start on the day that is `days` after the day of `date`, if it rings on that day.
  private func start(_ days: Int, daysFrom date: Date, _ calendar: Calendar) -> Date? {
    guard let time else { return nil }
    let day = calendar.dateComponents([.year, .month, .day], from: date)
    let start = calendar.date(
      from: DateComponents(
        year: day.year, month: day.month, day: day.day! + days,
        hour: time.hour, minute: time.minute))
    guard let start else { return nil }
    // Sunday is 1 in a Calendar.
    let weekday = (calendar.component(.weekday, from: start) + 5) % 7 + 1
    return time.days.isEmpty || time.days.contains(weekday) ? start : nil
  }
}

/// A ring that is over, which waits until the app takes it.
struct Fired: Codable, Equatable {
  var alarmId: String
  var scheduledFor: Date
  var startsAt: Date
  var snoozedSoundId: String?
  var soundIds: [String]

  /// Null: nobody stopped it.
  var stoppedAt: Date?

  /// When Snooze was tapped outside the app. The next ring is set already.
  var snoozedAt: Date?

  init(_ ring: Ring, startsAt: Date, stoppedAt: Date?, snoozedAt: Date? = nil) {
    alarmId = ring.alarmId
    scheduledFor = ring.snooze?.scheduledFor ?? startsAt
    self.startsAt = startsAt
    snoozedSoundId = ring.snooze?.soundId
    soundIds = ring.soundIds(from: startsAt)
    self.stoppedAt = stoppedAt
    self.snoozedAt = snoozedAt
  }
}

/// What the app wants to ring, and what is set for it. It holds no names.
struct AlarmSchedule: Codable {
  /// A ring goes quiet after this, the same as `defaultRingCap` in Dart.
  static let cap: TimeInterval = 10 * 60

  /// How long Snooze silences an alarm, the same as `defaultSnooze` in Dart.
  static let snooze: TimeInterval = 5 * 60

  var wanted: [AlarmTime] = []
  var rings: [Ring] = []
  var fired: [Fired] = []

  /// The next mixes of each alarm, by its id: the sounds in play order.
  var mixes: [String: [[RingSound]]] = [:]
  var texts = RingTexts()

  /// The library names its clips as .mp3. The iPhone has each one as a .caf instead, in the folder
  /// `ios` next to it (pubspec.yaml).
  static func onIPhone(_ asset: String) -> String {
    let path = asset as NSString
    guard asset.hasPrefix("assets/library/"), path.pathExtension == "mp3" else { return asset }
    let name = (path.lastPathComponent as NSString).deletingPathExtension
    return "\(path.deletingLastPathComponent)/ios/\(name).caf"
  }

  /// Every sound that rings, now or later.
  var sounds: [RingSound] {
    mixes.values.joined().joined()
      + rings.flatMap { $0.sounds + $0.links.compactMap(\.step.sound) }
  }

  /// Takes note that `ring`, which started at `start`, is over. The app hears of it if `tell`.
  mutating func finish(
    _ ring: Ring, start: Date, stoppedAt: Date?, snoozedAt: Date? = nil, now: Date, tell: Bool
  ) {
    guard let index = rings.firstIndex(where: { $0.systemId == ring.systemId }) else { return }
    if tell {
      let over = Fired(ring, startsAt: start, stoppedAt: stoppedAt, snoozedAt: snoozedAt)
      fired = Array((fired + [over]).suffix(50))
    }
    if ring.repeats {
      rings[index].since = max(now, start)
      rings[index].links = []
      rings[index].linksFrom = nil
      // The next morning gets the next mix, also when nobody opens the app.
      if let mixes = mixes[ring.alarmId], mixes.count > 1 {
        self.mixes[ring.alarmId] = Array(mixes.dropFirst())
      }
    } else {
      rings.remove(at: index)
      // A one-time alarm must not ring tomorrow.
      if let time = ring.time { wanted.removeAll { $0 == time } }
    }
  }
}
