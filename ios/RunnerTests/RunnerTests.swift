import XCTest

@testable import Runner

/// The rules of `AlarmSchedule.swift`, which run while the app is closed.
final class AlarmScheduleTests: XCTestCase {
  private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    return calendar
  }()

  /// 2026-12-24 is a Thursday.
  private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    calendar.date(
      from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
  }

  private func ring(days: Set<Int> = []) -> Ring {
    Ring(
      alarmId: "a", time: AlarmTime(id: "a", hour: 7, minute: 0, days: days),
      systemId: UUID(), since: at(20, 0))
  }

  func testLastStartOfAOneTimeAlarmIsTodayOrYesterday() {
    XCTAssertEqual(ring().lastStart(until: at(24, 7), calendar: calendar), at(24, 7))
    XCTAssertEqual(ring().lastStart(until: at(24, 6, 59), calendar: calendar), at(23, 7))
  }

  func testLastStartKeepsToTheRepeatDays() {
    // Monday and Sunday.
    let ring = ring(days: [1, 7])
    XCTAssertEqual(ring.lastStart(until: at(24, 12), calendar: calendar), at(21, 7))
    XCTAssertEqual(ring.lastStart(until: at(21, 6), calendar: calendar), at(20, 7))
    // The same day a week ago.
    XCTAssertEqual(
      self.ring(days: [4]).lastStart(until: at(24, 6), calendar: calendar), at(17, 7))
  }

  func testAOneTimeAlarmIsGoneAfterItsRing() {
    let ring = ring()
    var schedule = AlarmSchedule(wanted: [ring.time!], rings: [ring])
    schedule.finish(ring, start: at(24, 7), stoppedAt: at(24, 7, 1), now: at(24, 7, 1), tell: true)

    XCTAssertTrue(schedule.wanted.isEmpty)
    XCTAssertTrue(schedule.rings.isEmpty)
    XCTAssertEqual(schedule.fired.map(\.stoppedAt), [at(24, 7, 1)])
  }

  func testARepeatingAlarmStaysAndGetsItsNextMix() {
    var ring = ring(days: [4])
    ring.sounds = [RingSound(id: "one", path: "one.wav")]
    ring.links = [Link(id: UUID(), step: .init(at: at(24, 7, 1), sound: nil))]
    ring.linksFrom = at(24, 7)
    var schedule = AlarmSchedule(
      wanted: [ring.time!], rings: [ring],
      mixes: [
        "a": [
          [RingSound(id: "one", path: "one.wav")],
          [RingSound(id: "two", path: "two.wav")],
        ]
      ])
    schedule.finish(ring, start: at(24, 7), stoppedAt: nil, now: at(24, 7, 1), tell: false)

    XCTAssertEqual(schedule.wanted.count, 1)
    XCTAssertEqual(schedule.rings.first?.since, at(24, 7, 1))
    XCTAssertTrue(schedule.fired.isEmpty)
    XCTAssertEqual(schedule.mixes["a"]?.first?.map(\.id), ["two"])
    XCTAssertEqual(schedule.rings.first?.systemIds, [ring.systemId!])
  }

  func testNextStartKeepsToTheRepeatDays() {
    XCTAssertEqual(ring().nextStart(after: at(24, 6), calendar: calendar), at(24, 7))
    XCTAssertEqual(ring().nextStart(after: at(24, 7), calendar: calendar), at(25, 7))
    let ring = ring(days: [1, 7])
    XCTAssertEqual(ring.nextStart(after: at(24, 12), calendar: calendar), at(27, 7))
    XCTAssertEqual(ring.nextStart(after: at(27, 7), calendar: calendar), at(28, 7))
    XCTAssertEqual(
      self.ring(days: [4]).nextStart(after: at(24, 8), calendar: calendar), at(31, 7))
  }

  func testEachSoundFollowsTheOneBeforeItUntilTheSilenceAtTheCap() {
    var ring = ring()
    ring.sounds = [
      RingSound(id: "one", path: "one.wav", length: 24),
      RingSound(id: "voice", path: "user:voice", length: 5.5),
      RingSound(id: "two", path: "two.wav", length: 29),
    ]
    let start = at(24, 7)

    XCTAssertEqual(
      ring.steps(from: start),
      [
        .init(at: start + 24, sound: ring.sounds[1]),
        .init(at: start + 29.5, sound: ring.sounds[2]),
        .init(at: start + 600, sound: nil),
      ])
  }

  func testNoSoundStartsAfterTheCap() {
    var ring = ring()
    ring.sounds = (0..<30).map { RingSound(id: "\($0)", path: "a.wav", length: 25) }
    let steps = ring.steps(from: at(24, 7))

    XCTAssertEqual(steps.count, 24)
    XCTAssertEqual(steps.last, .init(at: at(24, 7, 10), sound: nil))
    XCTAssertEqual(steps.filter { $0.sound == nil }.count, 1)
  }

  func testTheLogGetsTheSoundsOfTheRingThatHasLinks() {
    var ring = ring()
    ring.sounds = [RingSound(id: "one", path: "one.wav"), RingSound(id: "two", path: "two.wav")]
    ring.links = ring.steps(from: at(24, 7)).map { Link(id: UUID(), step: $0) }
    ring.linksFrom = at(24, 7)

    XCTAssertEqual(
      Fired(ring, startsAt: at(24, 7), stoppedAt: nil).soundIds, ["one", "two"])
    // The next morning has no links before the app or Stop sets them.
    XCTAssertEqual(Fired(ring, startsAt: at(25, 7), stoppedAt: nil).soundIds, ["one"])
  }

  func testTheRingAfterSnoozeGoesOnWithTheNextSound() {
    var ring = ring()
    let sounds = ["one", "two", "three"].map { RingSound(id: $0, path: "a.wav", length: 20) }
    // The rounds of a ring, the last sound cut at the time cap.
    ring.sounds = (0..<10).flatMap { _ in sounds }
    let start = at(24, 7)
    XCTAssertEqual(ring.soundId(at: start + 25, from: start), "one")
    ring.links = ring.steps(from: start).map { Link(id: UUID(), step: $0) }
    ring.linksFrom = start
    XCTAssertEqual(ring.soundId(at: start + 5, from: start), "one")
    XCTAssertEqual(ring.soundId(at: start + 25, from: start), "two")

    let after = ring.sounds(afterSnoozeOf: "two")
    XCTAssertEqual(after.prefix(4).map(\.id), ["three", "one", "two", "three"])
    XCTAssertEqual(after.reduce(0) { $0 + $1.length }, 600)
  }

  func testASnoozeOutsideTheAppReachesTheApp() {
    let ring = ring()
    var schedule = AlarmSchedule(wanted: [ring.time!], rings: [ring])
    schedule.finish(
      ring, start: at(24, 7), stoppedAt: nil, snoozedAt: at(24, 7, 1), now: at(24, 7, 1),
      tell: true)

    XCTAssertEqual(schedule.fired.first?.snoozedAt, at(24, 7, 1))
    XCTAssertNil(schedule.fired.first?.stoppedAt)
  }

  func testAClipOfTheLibraryRingsFromItsCaf() {
    XCTAssertEqual(
      AlarmSchedule.onIPhone("assets/library/electronic/ignition.mp3"),
      "assets/library/electronic/ios/ignition.caf")
    XCTAssertEqual(
      AlarmSchedule.onIPhone("assets/library/lo-fi/wav/a.wav"), "assets/library/lo-fi/wav/a.wav")
  }
}

/// The copies of the person's own sounds, which `OwnSounds.swift` keeps.
final class OwnSoundsTests: XCTestCase {
  /// A WAV of silence, 16-bit mono at 8 kHz.
  private func wav(seconds: Int) -> Data {
    func bytes(_ value: Int, _ count: Int) -> [UInt8] {
      (0..<count).map { UInt8(value >> (8 * $0) & 255) }
    }
    let size = seconds * 16000
    var wav = Data("RIFF".utf8)
    wav += bytes(36 + size, 4)
    wav += Data("WAVEfmt ".utf8)
    for (value, count) in [(16, 4), (1, 2), (1, 2), (8000, 4), (16000, 4), (2, 2), (16, 2)] {
      wav += bytes(value, count)
    }
    wav += Data("data".utf8)
    wav += bytes(size, 4)
    return wav + Data(count: size)
  }

  func testCutsASongForAlarmKitAndDeletesItWithTheSong() throws {
    let song = RingSound(id: "test", path: "user:test", from: 10, length: 30)
    XCTAssertEqual(try XCTUnwrap(OwnSounds.add(path: song.path, data: wav(seconds: 60))), 60)
    XCTAssertNil(OwnSounds.add(path: "user:junk", data: Data("junk".utf8)))
    OwnSounds.prepare([song])

    let file = OwnSounds.alarmFile(song)
    let length = try XCTUnwrap(OwnSounds.length(of: file))
    XCTAssertLessThan(length, 30)
    XCTAssertGreaterThan(length, 29.5)

    OwnSounds.keepOnly([])
    XCTAssertNil(OwnSounds.length(of: file))
    XCTAssertFalse(OwnSounds.has(song.path))
  }

  func testAShortVoiceMessageStaysWhole() throws {
    let voice = RingSound(id: "voice", path: "user:voice", length: 4)
    _ = OwnSounds.add(path: voice.path, data: wav(seconds: 4))
    OwnSounds.prepare([voice])

    XCTAssertEqual(try XCTUnwrap(OwnSounds.length(of: OwnSounds.alarmFile(voice))), 4)
    OwnSounds.keepOnly([])
  }
}
