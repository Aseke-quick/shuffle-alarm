import Foundation

/// The time of an alarm that is on. `days` has the repeat days, 1 for Monday to 7 for Sunday; a
/// one-time alarm has none.
struct AlarmTime: Codable, Equatable {
  var id: String
  var hour: Int
  var minute: Int
  var days: Set<Int>
}

/// A sound of the library, by its asset path.
struct RingSound: Codable, Equatable {
  var id: String
  var path: String
}

/// An alarm, or the end of a snooze, that is set in AlarmKit.
struct Ring: Codable, Equatable {
  var alarmId: String

  /// Null for a snooze, which has `snooze`.
  var time: AlarmTime?
  var snooze: Snooze?

  /// Null: the default sound of the iPhone.
  var sound: RingSound?
  var title: String

  /// The AlarmKit alarms that ring it. One now, and a chain of them from task 5.3 on: Stop ends
  /// all of them.
  var systemIds: [UUID]

  /// The rings until this moment are over, or were before the alarm was set.
  var since: Date

  struct Snooze: Codable, Equatable {
    var scheduledFor: Date
    var startsAt: Date
    var soundId: String
  }

  /// Whether it can ring again after a ring.
  var repeats: Bool { !(time?.days.isEmpty ?? true) }

  /// When it last rang by the clock, at `end` or before; null if that is more than a week ago.
  func lastStart(until end: Date, calendar: Calendar = .current) -> Date? {
    if let snooze { return snooze.startsAt <= end ? snooze.startsAt : nil }
    guard let time else { return nil }
    let today = calendar.dateComponents([.year, .month, .day], from: end)
    for back in 0...7 {
      let start = calendar.date(
        from: DateComponents(
          year: today.year, month: today.month, day: today.day! - back,
          hour: time.hour, minute: time.minute))
      guard let start, start <= end else { continue }
      // Sunday is 1 in a Calendar.
      let weekday = (calendar.component(.weekday, from: start) + 5) % 7 + 1
      if time.days.isEmpty || time.days.contains(weekday) { return start }
    }
    return nil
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

  init(_ ring: Ring, startsAt: Date, stoppedAt: Date?) {
    alarmId = ring.alarmId
    scheduledFor = ring.snooze?.scheduledFor ?? startsAt
    self.startsAt = startsAt
    snoozedSoundId = ring.snooze?.soundId
    soundIds = ring.sound.map { [$0.id] } ?? []
    self.stoppedAt = stoppedAt
  }
}

/// What the app wants to ring, and what is set for it. It holds no names.
struct AlarmSchedule: Codable {
  /// A ring goes quiet after this, the same as `defaultRingCap` in Dart.
  static let cap: TimeInterval = 10 * 60

  /// AlarmKit plays only these, and no MP3.
  static let playable: Set<String> = ["caf", "wav", "aif", "aiff"]

  var wanted: [AlarmTime] = []
  var rings: [Ring] = []
  var fired: [Fired] = []

  /// The next mixes of each alarm, by its id: the sounds in play order.
  var mixes: [String: [[RingSound]]] = [:]
  var title = "Wakemix"
  var stop = "Stop"

  /// The sound of the next ring of an alarm: the first of its mix that AlarmKit can play. The
  /// person's own sounds follow in task 5.3.
  func nextSound(of alarmId: String) -> RingSound? {
    mixes[alarmId]?.first.flatMap(Self.playable(in:))
  }

  static func playable(in mix: [RingSound]) -> RingSound? {
    mix.lazy.map(onIPhone).first {
      playable.contains(($0.path as NSString).pathExtension.lowercased())
    }
  }

  /// The library names its clips as .mp3. The iPhone has each one as a .caf instead, in the folder
  /// `ios` next to it (pubspec.yaml).
  private static func onIPhone(_ sound: RingSound) -> RingSound {
    let path = sound.path as NSString
    guard sound.path.hasPrefix("assets/library/"), path.pathExtension == "mp3" else { return sound }
    let name = (path.lastPathComponent as NSString).deletingPathExtension
    return RingSound(id: sound.id, path: "\(path.deletingLastPathComponent)/ios/\(name).caf")
  }

  /// Takes note that `ring`, which started at `start`, is over. The app hears of it if `tell`.
  mutating func finish(_ ring: Ring, start: Date, stoppedAt: Date?, now: Date, tell: Bool) {
    guard let index = rings.firstIndex(where: { $0.systemIds == ring.systemIds }) else { return }
    if tell {
      fired = Array((fired + [Fired(ring, startsAt: start, stoppedAt: stoppedAt)]).suffix(50))
    }
    if ring.repeats {
      rings[index].since = max(now, start)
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
