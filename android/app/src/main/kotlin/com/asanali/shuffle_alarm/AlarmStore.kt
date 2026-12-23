package com.asanali.shuffle_alarm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.util.Log
import java.time.ZoneId
import org.json.JSONArray
import org.json.JSONObject

/**
 * Keeps the [AlarmSchedule] on the phone, and sets Android's alarm clock for its soonest ring.
 * Call it on the main thread only: the app and [AlarmReceiver] share it.
 *
 * The file is in device-protected storage, so that alarms also ring after a restart and before
 * the first unlock. It holds ids and times only, no names.
 */
class AlarmStore(private val context: Context) {
    private val prefs: SharedPreferences =
        context.createDeviceProtectedStorageContext().getSharedPreferences("alarm_schedule", 0)

    /**
     * Changes the schedule with [change], after the rings that have come are taken out of it, and
     * always sets the alarm clock again: Android forgets it after a restart or a force stop. If
     * the app runs, it hears of the rings that wait for it.
     */
    fun update(change: (AlarmSchedule) -> AlarmSchedule = { it }): AlarmSchedule {
        val next = change(load().advance(System.currentTimeMillis(), ZoneId.systemDefault()))
        // The clock first: if the app is killed in between, the next ring is still set.
        arm(next.soonest)
        prefs.edit().putString(KEY, toJson(next).toString()).commit()
        if (!RingService.follow(context, next.ringing)) {
            // Android lets an app start its service from an alarm clock, always.
            val soon = System.currentTimeMillis() + 1000
            arm(minOf(soon, next.soonest ?: soon))
        }
        MainActivity.showOverLock(next.ringing != null)
        if (next.fired.isNotEmpty()) AlarmChannel.tellFired()
        return next
    }

    /** The ring that rings now, if any, and the texts of its notification. */
    fun ringing(): Pair<Ring?, Texts> = load().let { schedule ->
        schedule.ringing?.takeUnless { it.isOver(System.currentTimeMillis()) } to schedule.texts
    }

    private fun arm(at: Long?) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val ring = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, AlarmReceiver::class.java).setAction(AlarmReceiver.RING),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        if (at == null) {
            alarms.cancel(ring)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
            val open = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_IMMUTABLE,
            )
            alarms.setAlarmClock(AlarmManager.AlarmClockInfo(at, open), ring)
        } else {
            // Android 12 only, where a person can take the permission away: late beats never.
            Log.w(TAG, "No exact alarms allowed, so the ring may come late")
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, ring)
        }
        Log.i(TAG, "Next ring in ${(at - System.currentTimeMillis()) / 1000} s")
    }

    private fun load(): AlarmSchedule {
        val text = prefs.getString(KEY, null) ?: return AlarmSchedule()
        return try {
            fromJson(JSONObject(text))
        } catch (e: org.json.JSONException) {
            // The app gives its alarms again when it opens.
            Log.e(TAG, "Could not read the alarm schedule", e)
            AlarmSchedule()
        }
    }

    private fun toJson(schedule: AlarmSchedule) = JSONObject()
        .put("alarms", JSONArray(schedule.alarms.map {
            JSONObject()
                .put("id", it.time.id)
                .put("hour", it.time.hour)
                .put("minute", it.time.minute)
                .put("days", JSONArray(it.time.days.toList()))
                .put("ringAt", it.ringAt)
                .putOpt("lastRing", it.lastRing)
        }))
        .put("snoozes", JSONArray(schedule.snoozes.map {
            JSONObject()
                .put("id", it.alarmId)
                .put("scheduledFor", it.scheduledFor)
                .put("at", it.at)
                .put("soundId", it.soundId)
                .put("mix", toJson(it.mix))
        }))
        .put("fired", JSONArray(schedule.fired.map {
            JSONObject()
                .put("id", it.alarmId)
                .put("scheduledFor", it.scheduledFor)
                .put("startsAt", it.startsAt)
                .putOpt("snoozedSoundId", it.snoozedSoundId)
                .put("soundIds", JSONArray(it.soundIds))
                .putOpt("stoppedAt", it.stoppedAt)
        }))
        .putOpt("ringing", schedule.ringing?.let {
            JSONObject()
                .put("id", it.alarmId)
                .put("scheduledFor", it.scheduledFor)
                .put("startsAt", it.startsAt)
                .putOpt("snoozedSoundId", it.snoozedSoundId)
                .put("mix", toJson(it.mix))
        })
        .put("mixes", JSONObject(schedule.mixes.mapValues { (_, mixes) ->
            JSONArray(mixes.map(::toJson))
        }))
        .put("texts", JSONArray(listOf(schedule.texts.channel, schedule.texts.title, schedule.texts.stop)))

    private fun toJson(mix: List<Clip>) = JSONArray(
        mix.map { JSONArray(listOf(it.soundId, it.path, it.from, it.to, it.volume.toDouble())) },
    )

    private fun fromJson(json: JSONObject) = AlarmSchedule(
        alarms = json.getJSONArray("alarms").objects().map {
            val days = it.getJSONArray("days")
            SetAlarm(
                AlarmTime(
                    it.getString("id"),
                    it.getInt("hour"),
                    it.getInt("minute"),
                    (0 until days.length()).map(days::getInt).toSet(),
                ),
                it.getLong("ringAt"),
                it.longOrNull("lastRing"),
            )
        },
        snoozes = json.getJSONArray("snoozes").objects().map {
            Snooze(
                it.getString("id"),
                it.getLong("scheduledFor"),
                it.getLong("at"),
                it.getString("soundId"),
                mix(it.getJSONArray("mix")),
            )
        },
        fired = json.getJSONArray("fired").objects().map {
            val ids = it.getJSONArray("soundIds")
            Fired(
                it.getString("id"),
                it.getLong("scheduledFor"),
                it.getLong("startsAt"),
                it.stringOrNull("snoozedSoundId"),
                (0 until ids.length()).map(ids::getString),
                it.longOrNull("stoppedAt"),
            )
        },
        ringing = json.optJSONObject("ringing")?.let {
            Ring(
                it.getString("id"),
                it.getLong("scheduledFor"),
                it.getLong("startsAt"),
                it.stringOrNull("snoozedSoundId"),
                mix(it.getJSONArray("mix")),
            )
        },
        mixes = json.getJSONObject("mixes").let { mixes ->
            mixes.keys().asSequence().associateWith { id ->
                val list = mixes.getJSONArray(id)
                (0 until list.length()).map { mix(list.getJSONArray(it)) }
            }
        },
        texts = json.getJSONArray("texts").let { Texts(it.getString(0), it.getString(1), it.getString(2)) },
    )

    private fun mix(json: JSONArray) = (0 until json.length()).map(json::getJSONArray).map {
        Clip(it.getString(0), it.getString(1), it.getLong(2), it.getLong(3), it.getDouble(4).toFloat())
    }

    private fun JSONObject.stringOrNull(key: String) = if (has(key)) getString(key) else null

    private fun JSONArray.objects() = (0 until length()).map(::getJSONObject)

    private fun JSONObject.longOrNull(key: String) = if (has(key)) getLong(key) else null

    companion object {
        const val TAG = "WakemixAlarm"
        private const val KEY = "schedule"
    }
}
