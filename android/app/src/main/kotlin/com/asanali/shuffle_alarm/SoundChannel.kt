package com.asanali.shuffle_alarm

import android.content.Context
import android.media.MediaPlayer
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** The Android side of `lib/platform/android/android_sound_player.dart`. */
class SoundChannel(context: Context, messenger: BinaryMessenger) {
    private val clips = ClipPlayer(context)
    private val sounds = OwnSounds(context)
    private val handler = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, "wakemix/sound")
    private var player: MediaPlayer? = null
    private var ended: (() -> Unit)? = null

    init {
        channel.setMethodCallHandler(::answer)
        open = this
    }

    private fun answer(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "missingAudio" -> result.success(
                call.arguments<List<String>>()!!.filterNot { sounds.file(it).exists() },
            )
            "addAudio" -> result.success(
                sounds.add(call.argument<String>("path")!!, call.argument<ByteArray>("bytes")!!),
            )
            "play" -> play(call, result)
            "stop" -> {
                stop()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun play(call: MethodCall, result: MethodChannel.Result) {
        stop()
        var answered = false
        val done = {
            if (!answered) {
                answered = true
                result.success(null)
            }
        }
        ended = done
        // An alarm that rings plays its clips itself, and the app only follows.
        if (RingService.whenClipEnds(done)) return
        val clip = Clip(
            "",
            call.argument<String>("path")!!,
            call.argument<Number>("from")!!.toLong(),
            call.argument<Number>("to")!!.toLong(),
            call.argument<Number>("volume")!!.toFloat(),
        )
        if (!clips.canRead(clip.path)) {
            ended = null
            result.error("unreadable", clip.path, null)
            return
        }
        player = clips.prepare(clip, 0).also { it.start() }
        handler.postDelayed(::stop, clip.length)
    }

    /** Ends what the app plays, not a ring. */
    private fun stop() {
        handler.removeCallbacksAndMessages(null)
        player?.release()
        player = null
        ended?.invoke()
        ended = null
    }

    fun close() {
        stop()
        channel.setMethodCallHandler(null)
        if (open === this) open = null
    }

    companion object {
        private var open: SoundChannel? = null

        fun stopPreview() {
            open?.stop()
        }
    }
}
