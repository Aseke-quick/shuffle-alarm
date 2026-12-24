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
      alarmId: "a", time: AlarmTime(id: "a", hour: 7, minute: 0, days: days), title: "",
      systemIds: [UUID()], since: at(20, 0))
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
    ring.sound = RingSound(id: "one", path: "one.wav")
    var schedule = AlarmSchedule(
      wanted: [ring.time!], rings: [ring],
      mixes: [
        "a": [
          [RingSound(id: "one", path: "one.wav")],
          [
            RingSound(id: "song", path: "user:song"), RingSound(id: "mp3", path: "x.mp3"),
            RingSound(id: "two", path: "two.caf"),
          ],
        ]
      ])
    schedule.finish(ring, start: at(24, 7), stoppedAt: nil, now: at(24, 7, 1), tell: false)

    XCTAssertEqual(schedule.wanted.count, 1)
    XCTAssertEqual(schedule.rings.first?.since, at(24, 7, 1))
    XCTAssertTrue(schedule.fired.isEmpty)
    XCTAssertEqual(schedule.nextSound(of: "a")?.id, "two")
  }

  func testAClipOfTheLibraryRingsFromItsCaf() {
    let clip = RingSound(id: "ignition", path: "assets/library/electronic/ignition.mp3")

    XCTAssertEqual(
      AlarmSchedule.playable(in: [clip]),
      RingSound(id: "ignition", path: "assets/library/electronic/ios/ignition.caf"))
  }
}
