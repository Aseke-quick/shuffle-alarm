package com.asanali.shuffle_alarm

import java.time.LocalDateTime
import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** The rules of `test/core/next_ring_test.dart`, and what the phone keeps on its own. */
class AlarmScheduleTest {
    private val almaty = ZoneId.of("Asia/Almaty")
    private val berlin = ZoneId.of("Europe/Berlin")
    private val newYork = ZoneId.of("America/New_York")

    private fun at(time: String, zone: ZoneId = almaty) =
        LocalDateTime.parse(time).atZone(zone).toInstant().toEpochMilli()

    private fun next(now: String, days: Set<Int> = emptySet(), hour: Int = 7, minute: Int = 0) =
        nextRing(hour, minute, days, at(now), almaty)

    private fun alarm(id: String = "a", hour: Int = 7, days: Set<Int> = emptySet()) =
        AlarmTime(id, hour, 0, days)

    private val everyDay = (1..7).toSet()

    @Test
    fun ringsTodayOrTomorrow() {
        assertEquals(at("2026-11-11T07:00"), next("2026-11-11T06:59:59.999"))
        assertEquals(at("2026-11-12T07:00"), next("2026-11-11T07:00"))
        assertEquals(at("2026-11-12T07:00"), next("2026-11-11T07:30"))
        assertEquals(at("2026-11-12T00:00"), next("2026-11-11T23:59", hour = 0))
    }

    @Test
    fun ringsAcrossTheEndOfAMonthAndAYear() {
        assertEquals(at("2027-01-01T07:00"), next("2026-12-31T08:00"))
        assertEquals(at("2028-02-29T07:00"), next("2028-02-28T08:00"))
    }

    @Test
    fun ringsOnItsRepeatDays() {
        val days = setOf(1, 3, 5)
        // 2026-11-11 is a Wednesday.
        assertEquals(at("2026-11-11T07:00"), next("2026-11-11T06:00", days))
        assertEquals(at("2026-11-13T07:00"), next("2026-11-11T08:00", days))
        assertEquals(at("2026-11-16T07:00"), next("2026-11-13T08:00", days))
        assertEquals(at("2026-11-18T07:00"), next("2026-11-11T07:00", setOf(3)))
    }

    @Test
    fun keepsItsClockTimeWhenTheClockChanges() {
        // Skipped: Berlin jumps from 02:00 to 03:00 on 2027-03-28, New York on 2027-03-14.
        assertEquals(
            at("2027-03-28T03:30", berlin),
            nextRing(2, 30, emptySet(), at("2027-03-27T12:00", berlin), berlin),
        )
        assertEquals(
            at("2027-03-14T03:30", newYork),
            nextRing(2, 30, emptySet(), at("2027-03-13T12:00", newYork), newYork),
        )
        // Shown twice on 2026-10-25: the first time only (00:30 UTC).
        val first = java.time.Instant.parse("2026-10-25T00:30:00Z").toEpochMilli()
        assertEquals(first, nextRing(2, 30, emptySet(), at("2026-10-24T12:00", berlin), berlin))
        assertEquals(at("2026-10-26T02:30", berlin), nextRing(2, 30, emptySet(), first, berlin))
        // The night is an hour shorter, the clock time the same.
        assertEquals(
            at("2027-03-28T07:00", berlin),
            nextRing(7, 0, everyDay, at("2027-03-27T07:00", berlin), berlin),
        )
    }

    @Test
    fun aRepeatingAlarmGoesOnAfterItsRing() {
        val set = AlarmSchedule().withAlarms(listOf(alarm(days = everyDay)), at("2026-11-11T06:00"), almaty)
        assertEquals(at("2026-11-11T07:00"), set.soonest)

        val rang = set.advance(at("2026-11-11T07:00:00.040"), almaty)
        assertEquals(listOf(Fired("a", at("2026-11-11T07:00"), null)), rang.fired)
        assertEquals(at("2026-11-12T07:00"), rang.soonest)
        // Each ring once.
        assertEquals(rang, rang.advance(at("2026-11-11T07:00:01"), almaty))
    }

    @Test
    fun aOneTimeAlarmRingsOnce() {
        val rang = AlarmSchedule().withAlarms(listOf(alarm()), at("2026-11-11T06:00"), almaty)
            .advance(at("2026-11-11T07:00"), almaty)
        assertEquals(1, rang.fired.size)
        assertNull(rang.soonest)
    }

    @Test
    fun alarmsAtTheSameTimeAllFire() {
        val rang = AlarmSchedule()
            .withAlarms(listOf(alarm("a"), alarm("b"), alarm("c", hour = 8)), at("2026-11-11T06:00"), almaty)
            .advance(at("2026-11-11T07:00"), almaty)
        assertEquals(listOf("a", "b"), rang.fired.map { it.alarmId })
        assertEquals(at("2026-11-11T08:00"), rang.soonest)
    }

    @Test
    fun aRingThatPassedWhileThePhoneWasOffStaysKnown() {
        val back = AlarmSchedule().withAlarms(listOf(alarm(days = everyDay)), at("2026-11-11T06:00"), almaty)
            .advance(at("2026-11-13T09:00"), almaty)
        assertEquals(listOf(Fired("a", at("2026-11-11T07:00"), null)), back.fired)
        assertEquals(at("2026-11-14T07:00"), back.soonest)
    }

    @Test
    fun aNewZoneKeepsTheClockTimeOfAlarmsAndTheMomentOfSnoozes() {
        val now = at("2026-11-11T22:00")
        val snooze = Snooze("s", at("2026-11-11T21:55"), now + 60_000)
        val set = AlarmSchedule().withAlarms(listOf(alarm()), now, almaty).withSnooze(snooze)

        val moved = set.advance(now, berlin)
        assertEquals(listOf(at("2026-11-12T07:00", berlin)), moved.alarms.map { it.ringAt })
        assertEquals(listOf(snooze), moved.snoozes)
        assertEquals(emptyList<Fired>(), moved.fired)
    }

    @Test
    fun aSmallCorrectionOfTheClockDoesNotRingTwice() {
        val rang = AlarmSchedule().withAlarms(listOf(alarm(days = everyDay)), at("2026-11-11T06:00"), almaty)
            .advance(at("2026-11-11T07:00"), almaty)
        assertEquals(at("2026-11-12T07:00"), rang.advance(at("2026-11-11T06:59:58"), almaty).soonest)
        // Set back by hand: the time comes again.
        assertEquals(at("2026-11-11T07:00"), rang.advance(at("2026-11-11T05:00"), almaty).soonest)
    }

    @Test
    fun newAlarmsReplaceTheOldOnesAndUnchangedOnesKeepTheirRing() {
        val set = AlarmSchedule()
            .withAlarms(listOf(alarm("a"), alarm("b"), alarm("c")), at("2026-11-11T06:00"), almaty)
        // The app opens after 7:00 and the phone never fired, such as after a force stop.
        val opened = set.withAlarms(listOf(alarm("a"), alarm("b", hour = 9)), at("2026-11-11T07:05"), almaty)
        assertEquals(
            listOf("a" to at("2026-11-11T07:00"), "b" to at("2026-11-11T09:00")),
            opened.alarms.map { it.time.id to it.ringAt },
        )
    }

    @Test
    fun aSnoozeFiresOnceAndCanBeCancelled() {
        val now = at("2026-11-11T07:01")
        val snooze = Snooze("a", at("2026-11-11T07:00"), now + 300_000)
        val set = AlarmSchedule().withSnooze(snooze).withSnooze(snooze)
        assertEquals(snooze.at, set.soonest)
        assertNull(set.withoutSnooze("a", snooze.scheduledFor).soonest)

        val rang = set.advance(snooze.at, almaty)
        assertEquals(listOf(Fired("a", snooze.scheduledFor, snooze.at)), rang.fired)
        assertNull(rang.soonest)
    }

    @Test
    fun keepsOnlyTheLastFiredRings() {
        var set = AlarmSchedule().withAlarms(listOf(alarm(days = everyDay)), at("2026-01-01T06:00"), almaty)
        repeat(80) { set = set.advance(set.soonest!!, almaty) }
        assertEquals(AlarmSchedule.MAX_FIRED, set.fired.size)
    }
}
