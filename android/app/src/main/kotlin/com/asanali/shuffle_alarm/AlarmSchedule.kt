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

/**
 * A clip of a ring: the part [from] to [to] of the audio at [path], at [volume] from 0 to 1. An
 * empty path is the tone.
 */
data class Clip(val soundId: String, val path: String, val from: Long, val to: Long, val volume: Float) {
    val length get() = to - from
}

/** A ring that comes back at [at] after Snooze, on the sound with [soundId], and plays [mix]. */
data class Snooze(
    val alarmId: String,
    val scheduledFor: Long,
    val at: Long,
    val soundId: String,
    val mix: List<Clip>,
)

/** The clip that a ring plays now: from [offset] into it, for [left] more. */
data class Playing(val index: Int, val clip: Clip, val offset: Long, val left: Long)

/** A ring that rings: of the alarm set for [scheduledFor], from [startsAt] on. */
data class Ring(
    val alarmId: String,
    val scheduledFor: Long,
    val startsAt: Long,
    val snoozedSoundId: String?,
    val mix: List<Clip>,
) {
    fun isOver(now: Long) = now >= startsAt + CAP

    /**
     * What plays at [now], by the clock, as `ringPosition` in Dart. Null when the ring is over. A
     * ring without a mix, or past its end, plays the tone, louder with each clip.
     */
    fun playing(now: Long): Playing? {
        if (isOver(now)) return null
        val elapsed = maxOf(0, now - startsAt)
        var start = 0L
        mix.forEachIndexed { index, clip ->
            if (elapsed < start + clip.length) {
                return Playing(index, clip, elapsed - start, start + clip.length - elapsed)
            }
            start += clip.length
        }
        val tones = ((elapsed - start) / TONE_LENGTH).toInt()
        val offset = (elapsed - start) % TONE_LENGTH
        val index = mix.size + tones
        val volume = TONE_VOLUMES.getOrElse(index) { 1f }
        val left = minOf(TONE_LENGTH - offset, CAP - elapsed)
        return Playing(index, Clip("", "", 0, TONE_LENGTH, volume), offset, left)
    }

    companion object {
        /** `defaultRingCap`. */
        const val CAP = 10 * 60 * 1000L
        const val TONE_LENGTH = 29_000L
        private val TONE_VOLUMES = listOf(0.4f, 0.7f, 1f)
    }
}

/** A ring that came due, and that Dart has not heard of yet. */
data class Fired(
    val alarmId: String,
    val scheduledFor: Long,
    val startsAt: Long,
    val snoozedSoundId: String?,
    val soundIds: List<String>,
    /** When it was stopped without the app, or null. */
    val stoppedAt: Long? = null,
) {
    constructor(ring: Ring) :
        this(ring.alarmId, ring.scheduledFor, ring.startsAt, ring.snoozedSoundId, ring.mix.map { it.soundId })

    fun isOf(ring: Ring?) =
        ring != null && ring.alarmId == alarmId && ring.scheduledFor == scheduledFor && ring.startsAt == startsAt
}

/** The texts of the notification of a ring, in the language of the app. */
data class Texts(val channel: String = "Alarms", val title: String = "Your alarm is ringing", val stop: String = "Stop")

/**
 * What the phone keeps to ring without the app: pure, so that it can be tested. All times are
 * milliseconds since the epoch.
 */
data class AlarmSchedule(
    val alarms: List<SetAlarm> = emptyList(),
    val snoozes: List<Snooze> = emptyList(),
    val fired: List<Fired> = emptyList(),
    /** The ring that rings now: one at a time. */
    val ringing: Ring? = null,
    /** The next mixes of each alarm, by its id. The alarm plays them in turn. */
    val mixes: Map<String, List<List<Clip>>> = emptyMap(),
    val texts: Texts = Texts(),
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

    /** Without the ring that rings, if it is of the alarm [alarmId] set for [scheduledFor]. */
    fun withoutRing(alarmId: String, scheduledFor: Long) =
        if (ringing?.alarmId == alarmId && ringing.scheduledFor == scheduledFor) copy(ringing = null) else this

    /** The ring that rings was stopped at [now] without the app, which hears of it later. */
    fun stopped(now: Long) = copy(
        ringing = null,
        fired = fired.map { if (it.isOf(ringing)) it.copy(stoppedAt = now) else it },
    )

    /** The user's own sounds that a ring to come plays: their files must stay. */
    val ownSounds: Set<String>
        get() = (mixes.values.flatten() + snoozes.map { it.mix } + listOfNotNull(ringing?.mix))
            .flatten().map { it.path }.filter { it.startsWith("user:") }.toSet()

    /**
     * The schedule at [now] in [zone]: each ring whose time has come is in [fired], and the first
     * one that is not over rings, unless another one does. A repeating alarm goes on to its next
     * ring, a one-time alarm is gone. The other alarms keep their clock time, also after a change
     * of the time or the zone.
     */
    fun advance(now: Long, zone: ZoneId): AlarmSchedule {
        val due = (
            alarms.filter { it.ringAt <= now }.map {
                Ring(it.time.id, it.ringAt, it.ringAt, null, mixes[it.time.id]?.firstOrNull().orEmpty())
            } + snoozes.filter { it.at <= now }.map {
                Ring(it.alarmId, it.scheduledFor, it.at, it.soundId, it.mix)
            }
            ).sortedBy { it.startsAt }
        val played = due.filter { it.snoozedSoundId == null }.map { it.alarmId }.toSet()
        return copy(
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
            fired = (fired + due.map(::Fired)).takeLast(MAX_FIRED),
            ringing = (listOfNotNull(ringing) + due).firstOrNull { !it.isOver(now) },
            mixes = mixes.mapValues { (id, mixes) ->
                if (id in played) mixes.drop(1) + mixes.take(1) else mixes
            },
        )
    }

    companion object {
        /** How many rings wait for the app to open. */
        const val MAX_FIRED = 50

        /** A clock set back further than this was set by hand. */
        private const val CLOCK_CORRECTION = 10 * 60 * 1000L
    }
}
