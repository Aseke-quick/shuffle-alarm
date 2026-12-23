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
        if (next.fired.isNotEmpty()) AlarmChannel.tellFired()
        return next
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
            JSONObject().put("id", it.alarmId).put("scheduledFor", it.scheduledFor).put("at", it.at)
        }))
        .put("fired", JSONArray(schedule.fired.map {
            JSONObject()
                .put("id", it.alarmId)
                .put("scheduledFor", it.scheduledFor)
                .putOpt("snoozedUntil", it.snoozedUntil)
        }))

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
            Snooze(it.getString("id"), it.getLong("scheduledFor"), it.getLong("at"))
        },
        fired = json.getJSONArray("fired").objects().map {
            Fired(it.getString("id"), it.getLong("scheduledFor"), it.longOrNull("snoozedUntil"))
        },
    )

    private fun JSONArray.objects() = (0 until length()).map(::getJSONObject)

    private fun JSONObject.longOrNull(key: String) = if (has(key)) getLong(key) else null

    companion object {
        const val TAG = "WakemixAlarm"
        private const val KEY = "schedule"
    }
}
