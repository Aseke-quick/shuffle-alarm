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

    private fun mix(vararg ids: String) = ids.map { Clip(it, "user:$it", 1_000, 21_000, 0.4f) }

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
        assertEquals(listOf(Fired("a", at("2026-11-11T07:00"), at("2026-11-11T07:00"), null, emptyList())), rang.fired)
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
        assertEquals(listOf(Fired("a", at("2026-11-11T07:00"), at("2026-11-11T07:00"), null, emptyList())), back.fired)
        assertEquals(at("2026-11-14T07:00"), back.soonest)
    }

    @Test
    fun aNewZoneKeepsTheClockTimeOfAlarmsAndTheMomentOfSnoozes() {
        val now = at("2026-11-11T22:00")
        val snooze = Snooze("s", at("2026-11-11T21:55"), now + 60_000, "x", emptyList())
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
        val snooze = Snooze("a", at("2026-11-11T07:00"), now + 300_000, "x", mix("y"))
        val set = AlarmSchedule().withSnooze(snooze).withSnooze(snooze)
        assertEquals(snooze.at, set.soonest)
        assertNull(set.withoutSnooze("a", snooze.scheduledFor).soonest)

        val rang = set.advance(snooze.at, almaty)
        assertEquals(listOf(Fired("a", snooze.scheduledFor, snooze.at, "x", listOf("y"))), rang.fired)
        assertNull(rang.soonest)
    }

    @Test
    fun keepsOnlyTheLastFiredRings() {
        var set = AlarmSchedule().withAlarms(listOf(alarm(days = everyDay)), at("2026-01-01T06:00"), almaty)
        repeat(80) { set = set.advance(set.soonest!!, almaty) }
        assertEquals(AlarmSchedule.MAX_FIRED, set.fired.size)
    }

    private fun ringing(vararg mixes: List<Clip>) = AlarmSchedule(mixes = mapOf("a" to mixes.toList()))
        .withAlarms(listOf(alarm(days = everyDay)), at("2026-11-11T06:00"), almaty)
        .advance(at("2026-11-11T07:00"), almaty)

    @Test
    fun aRingPlaysTheNextMixOfItsAlarm() {
        var set = ringing(mix("x"), mix("y", "z"))
        assertEquals(mix("x"), set.ringing?.mix)
        assertEquals(listOf("x"), set.fired.single().soundIds)
        for (next in listOf("y", "x", "y")) {
            set = set.advance(set.soonest!!, almaty)
            assertEquals(next, set.ringing?.mix?.first()?.soundId)
        }
    }

    @Test
    fun oneRingAtATime() {
        val other = AlarmTime("b", 7, 1, emptySet())
        val seven = AlarmSchedule().withAlarms(listOf(alarm(), other), at("2026-11-11T06:00"), almaty)
            .advance(at("2026-11-11T07:00"), almaty)
        val later = seven.advance(at("2026-11-11T07:01"), almaty)
        assertEquals("a", later.ringing?.alarmId)
        assertEquals(2, later.fired.size)
        // Over at its cap, to the millisecond.
        assertEquals("a", later.advance(at("2026-11-11T07:09:59.999"), almaty).ringing?.alarmId)
        assertNull(later.advance(at("2026-11-11T07:10"), almaty).ringing)
    }

    @Test
    fun aRingFoundLateStillRingsUntilItsCap() {
        val set = AlarmSchedule().withAlarms(listOf(alarm("a"), alarm("b", hour = 8)), at("2026-11-11T06:00"), almaty)
        assertEquals("b", set.advance(at("2026-11-11T08:05"), almaty).ringing?.alarmId)
        assertNull(set.advance(at("2026-11-11T09:00"), almaty).ringing)
    }

    @Test
    fun aRingPlaysByTheClock() {
        val ring = ringing(mix("x", "y")).ringing!!
        val seven = ring.startsAt
        assertEquals(Playing(0, ring.mix[0], 0, 20_000), ring.playing(seven - 5))
        assertEquals(Playing(0, ring.mix[0], 19_999, 1), ring.playing(seven + 19_999))
        assertEquals(Playing(1, ring.mix[1], 0, 20_000), ring.playing(seven + 20_000))
        // After the mix, the tone, until the cap.
        assertEquals("", ring.playing(seven + 40_000)?.clip?.path)
        assertEquals(1L, ring.playing(seven + Ring.CAP - 1)?.left)
        assertNull(ring.playing(seven + Ring.CAP))
    }

    @Test
    fun aRingWithoutAMixPlaysTheTone() {
        val ring = ringing().ringing!!
        val volumes = (0..3).map { ring.playing(ring.startsAt + it * Ring.TONE_LENGTH)!!.clip.volume }
        assertEquals(listOf(0.4f, 0.7f, 1f, 1f), volumes)
    }

    @Test
    fun aRingEndsForTheAppAndWithoutIt() {
        val set = ringing(mix("x"))
        val seven = at("2026-11-11T07:00")
        assertNull(set.withoutRing("a", seven).ringing)
        assertEquals(set, set.withoutRing("a", seven + 1))

        val stopped = set.stopped(seven + 5_000)
        assertNull(stopped.ringing)
        assertEquals(seven + 5_000, stopped.fired.single().stoppedAt)
    }

    @Test
    fun knowsTheOwnSoundsOfTheRingsToCome() {
        val set = ringing(mix("x"), mix("y")).withSnooze(Snooze("a", 1, Long.MAX_VALUE, "x", mix("z")))
            .copy(mixes = mapOf("a" to listOf(mix("y"), listOf(Clip("b", "assets/b.wav", 0, 1, 1f)))))
        assertEquals(setOf("user:x", "user:y", "user:z"), set.ownSounds)
    }
}
