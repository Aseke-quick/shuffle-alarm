package com.asanali.shuffle_alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

/**
 * Wakes up when a ring comes due, and when Android forgets or shifts the alarm clock: after a
 * restart, an update of the app, or a change of the time, the zone or the permission.
 */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val fired = AlarmStore(context).update().fired
        Log.i(AlarmStore.TAG, "${intent.action}: ${fired.size} rings wait for the app")
    }

    companion object {
        const val RING = "com.asanali.shuffle_alarm.RING"
    }
}
