package com.asanali.shuffle_alarm

import java.time.Instant
import java.time.ZoneId

/**
 * The first moment after [after] at which the clock of [zone] shows [hour]:[minute] on one of
 * [days] (1 is Monday), or on any day if there are none. The rules of `lib/core/next_ring.dart`:
 * a time the clock skips rings as much later, and a time shown twice rings the first time.
 */
fun nextRing(hour: Int, minute: Int, days: Set<Int>, after: Long, zone: ZoneId): Long {
    val today = Instant.ofEpochMilli(after).atZone(zone).toLocalDate()
    for (ahead in 0L..7L) {
        val date = today.plusDays(ahead)
        if (days.isNotEmpty() && date.dayOfWeek.value !in days) continue
        val ring = date.atTime(hour, minute).atZone(zone).toInstant().toEpochMilli()
        if (ring > after) return ring
    }
    // Only when a zone skips the whole day a week from now.
    return nextRing(hour, minute, days, after + 7 * 24 * 60 * 60 * 1000L, zone)
}

/** When an alarm that is on rings. No [days]: once. */
data class AlarmTime(val id: String, val hour: Int, val minute: Int, val days: Set<Int>)

/** An alarm with its next ring, and its last one if it rang. */
data class SetAlarm(val time: AlarmTime, val ringAt: Long, val lastRing: Long? = null)

/** A ring that comes back at [at] after Snooze. The alarm was set for [scheduledFor]. */
data class Snooze(val alarmId: String, val scheduledFor: Long, val at: Long)

/** A ring that came due, and that Dart has not heard of yet. */
data class Fired(val alarmId: String, val scheduledFor: Long, val snoozedUntil: Long?)

/**
 * What the phone keeps to ring without the app: pure, so that it can be tested. All times are
 * milliseconds since the epoch.
 */
data class AlarmSchedule(
    val alarms: List<SetAlarm> = emptyList(),
    val snoozes: List<Snooze> = emptyList(),
    val fired: List<Fired> = emptyList(),
) {
    /** The next moment something rings, or null. */
    val soonest: Long?
        get() = (alarms.map { it.ringAt } + snoozes.map { it.at }).minOrNull()

    /**
     * [times] instead of the alarms so far. One that did not change keeps its ring, also a ring
     * that has passed and did not fire: [advance] finds it.
     */
    fun withAlarms(times: List<AlarmTime>, now: Long, zone: ZoneId): AlarmSchedule {
        val before = alarms.associateBy { it.time }
        return copy(
            alarms = times.map {
                before[it] ?: SetAlarm(it, nextRing(it.hour, it.minute, it.days, now, zone))
            },
        )
    }

    fun withSnooze(snooze: Snooze) =
        withoutSnooze(snooze.alarmId, snooze.scheduledFor).let { it.copy(snoozes = it.snoozes + snooze) }

    fun withoutSnooze(alarmId: String, scheduledFor: Long) = copy(
        snoozes = snoozes.filterNot { it.alarmId == alarmId && it.scheduledFor == scheduledFor },
    )

    /**
     * The schedule at [now] in [zone]: each ring whose time has come is in [fired], a repeating
     * alarm goes on to its next ring, a one-time alarm is gone. The other alarms keep their
     * clock time, also after a change of the time or the zone.
     */
    fun advance(now: Long, zone: ZoneId): AlarmSchedule {
        val due = alarms.filter { it.ringAt <= now }.map { Fired(it.time.id, it.ringAt, null) } +
            snoozes.filter { it.at <= now }.map { Fired(it.alarmId, it.scheduledFor, it.at) }
        return AlarmSchedule(
            alarms = alarms.mapNotNull { alarm ->
                val rang = alarm.ringAt <= now
                if (rang && alarm.time.days.isEmpty()) return@mapNotNull null
                val lastRing = if (rang) alarm.ringAt else alarm.lastRing
                // A clock corrected by seconds just after a ring must not ring it again.
                val after = if (lastRing != null && lastRing - now in 0..CLOCK_CORRECTION) lastRing else now
                val time = alarm.time
                SetAlarm(time, nextRing(time.hour, time.minute, time.days, after, zone), lastRing)
            },
            snoozes = snoozes.filter { it.at > now },
            fired = (fired + due.sortedBy { it.snoozedUntil ?: it.scheduledFor }).takeLast(MAX_FIRED),
        )
    }

    companion object {
        /** How many rings wait for the app to open. */
        const val MAX_FIRED = 50

        /** A clock set back further than this was set by hand. */
        private const val CLOCK_CORRECTION = 10 * 60 * 1000L
    }
}
