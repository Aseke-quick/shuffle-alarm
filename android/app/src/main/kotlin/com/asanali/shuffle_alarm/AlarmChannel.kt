package com.asanali.shuffle_alarm

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.time.ZoneId

/** The Android side of `lib/platform/android/android_alarm_scheduler.dart`. */
class AlarmChannel(private val context: Context, messenger: BinaryMessenger) {
    /** The ring that rings and that the app knows of. */
    private var told: Fired? = null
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
                val ringing = store.update {
                    fired = it.fired
                    it.copy(fired = emptyList())
                }.ringing
                // The app was closed while it rang: it hears of the ring again, once.
                val again = ringing?.let(::Fired)?.takeUnless { ring -> ring == told || fired.any { it.isOf(ringing) } }
                told = ringing?.let(::Fired)
                return (fired + listOfNotNull(again)).map {
                    mapOf(
                        "id" to it.alarmId,
                        "scheduledFor" to it.scheduledFor,
                        "startsAt" to it.startsAt,
                        "snoozedSoundId" to it.snoozedSoundId,
                        "soundIds" to it.soundIds,
                        "stoppedAt" to it.stoppedAt,
                        "ringing" to it.isOf(ringing),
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
            "setMixes" -> {
                val mixes = call.argument<Map<String, List<List<*>>>>("mixes")!!.mapValues { (_, mixes) ->
                    mixes.map(::mix)
                }
                val texts = Texts(call.text("channel"), call.text("title"), call.text("stop"))
                val schedule = store.update { it.copy(mixes = mixes, texts = texts) }
                OwnSounds(context).keepOnly(schedule.ownSounds)
            }
            "snooze" -> store.update {
                it.withSnooze(
                    Snooze(
                        call.id,
                        call.scheduledFor,
                        call.long("at"),
                        call.text("soundId"),
                        mix(call.argument<List<*>>("mix")!!),
                    ),
                )
            }
            "endRing" -> store.update { it.withoutRing(call.id, call.scheduledFor) }
            "cancelSnooze" -> store.update { it.withoutSnooze(call.id, call.scheduledFor) }
            else -> throw IllegalArgumentException(call.method)
        }
        return null
    }

    private fun mix(clips: List<*>) = clips.map {
        val (soundId, path, from, to, volume) = it as List<*>
        Clip(
            soundId as String,
            path as String,
            (from as Number).toLong(),
            (to as Number).toLong(),
            (volume as Number).toFloat(),
        )
    }

    private val MethodCall.id get() = text("id")
    private fun MethodCall.text(name: String) = argument<String>(name)!!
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
