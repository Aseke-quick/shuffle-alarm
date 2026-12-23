package com.asanali.shuffle_alarm

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.time.ZoneId

/** The Android side of `lib/platform/android/android_alarm_scheduler.dart`. */
class AlarmChannel(context: Context, messenger: BinaryMessenger) {
    private val store = AlarmStore(context.applicationContext)
    private val channel = MethodChannel(messenger, "wakemix/alarms")

    init {
        channel.setMethodCallHandler { call, result -> result.success(answer(call)) }
        open = this
    }

    private fun answer(call: MethodCall): Any? {
        when (call.method) {
            "takeFired" -> {
                var fired = emptyList<Fired>()
                store.update {
                    fired = it.fired
                    it.copy(fired = emptyList())
                }
                return fired.map {
                    mapOf(
                        "id" to it.alarmId,
                        "scheduledFor" to it.scheduledFor,
                        "snoozedUntil" to it.snoozedUntil,
                    )
                }
            }
            "setAlarms" -> {
                val times = call.arguments<List<Map<String, Any>>>()!!.map {
                    AlarmTime(
                        it["id"] as String,
                        it["hour"] as Int,
                        it["minute"] as Int,
                        (it["days"] as List<*>).map { day -> day as Int }.toSet(),
                    )
                }
                store.update {
                    it.withAlarms(times, System.currentTimeMillis(), ZoneId.systemDefault())
                }
            }
            "snooze" -> store.update { it.withSnooze(Snooze(call.id, call.scheduledFor, call.long("at"))) }
            "cancelSnooze" -> store.update { it.withoutSnooze(call.id, call.scheduledFor) }
            else -> throw IllegalArgumentException(call.method)
        }
        return null
    }

    private val MethodCall.id get() = argument<String>("id")!!
    private val MethodCall.scheduledFor get() = long("scheduledFor")
    private fun MethodCall.long(name: String) = argument<Number>(name)!!.toLong()

    fun close() {
        channel.setMethodCallHandler(null)
        if (open === this) open = null
    }

    companion object {
        private var open: AlarmChannel? = null

        /** Tells the app, if it runs, to take the rings that fired. */
        fun tellFired() {
            open?.channel?.invokeMethod("fired", null)
        }
    }
}
