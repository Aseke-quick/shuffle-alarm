package com.asanali.shuffle_alarm

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.UserManager
import android.util.Log

/**
 * Plays the ring that rings ([AlarmStore.ringing]), with or without the app: one clip after the
 * other by the clock, until the store has no ring any more, such as after Stop or its time cap.
 * Its notification opens the ringing screen, also over the lock screen.
 */
class RingService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val clips by lazy { ClipPlayer(this) }
    private lateinit var texts: Texts
    private var ring: Ring? = null
    private var playing: Playing? = null
    private var player: MediaPlayer? = null

    /** The next clip, ready ahead so that it starts without a gap, by its index. */
    private var next: Pair<Int, MediaPlayer>? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var focus: AudioFocusRequest? = null

    /** The first unlock after a restart: from then on the ringing screen can open. */
    private val unlocked = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (ring != null) show()
        }
    }

    override fun onBind(intent: Intent?) = null

    override fun onCreate() {
        super.onCreate()
        registerReceiver(unlocked, IntentFilter(Intent.ACTION_USER_UNLOCKED))
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        starting = false
        val (ringing, texts) = AlarmStore(this).ringing()
        this.texts = texts
        // Android wants the notification also from a service that has nothing to do.
        show()
        if (intent?.action == STOP) {
            AlarmStore(this).update { it.stopped(System.currentTimeMillis()) }
            stopSelf()
            return START_NOT_STICKY
        }
        if (ringing == null) {
            clipEnded()
            stopSelf()
            return START_NOT_STICKY
        }
        if (ringing != ring) {
            ring = ringing
            playing = null
            next?.second?.release()
            next = null
            instance = this
            SoundChannel.stopPreview()
            stayAwake()
            Log.i(AlarmStore.TAG, "Rings ${System.currentTimeMillis() - ringing.startsAt} ms after its time")
            play()
        }
        // Killed by Android, it starts again, and the store says where the ring is.
        return START_STICKY
    }

    private fun play() {
        handler.removeCallbacksAndMessages(null)
        val now = System.currentTimeMillis()
        val at = ring?.playing(now)
        if (at == null) {
            // The time cap: the ring leaves the store, which ends this service.
            AlarmStore(this).update()
            return
        }
        val ready = next?.takeIf { it.first == at.index && at.offset < LATE }?.second
        if (ready == null) next?.second?.release()
        next = null
        val started = try {
            (ready ?: clips.prepare(at.clip, at.offset)).also { it.start() }
        } catch (e: RuntimeException) {
            Log.e(AlarmStore.TAG, "Could not start a clip", e)
            null
        }
        player?.release()
        player = started
        // The app may wait for the first clip already, which starts only now.
        val first = playing == null
        playing = at
        Log.i(AlarmStore.TAG, "Clip ${at.index}: ${at.clip.path.ifEmpty { "tone" }} at ${at.clip.volume}")
        if (!first) clipEnded()
        handler.postDelayed(::prepareNext, maxOf(0, at.left - AHEAD))
        handler.postDelayed(::play, at.left)
    }

    private fun prepareNext() {
        val at = playing ?: return
        val following = ring?.playing(System.currentTimeMillis() + AHEAD)?.takeIf { it.index > at.index } ?: return
        next = try {
            following.index to clips.prepare(following.clip, 0)
        } catch (e: RuntimeException) {
            Log.e(AlarmStore.TAG, "Could not prepare a clip", e)
            null
        }
    }

    private fun stayAwake() {
        val power = getSystemService(PowerManager::class.java)
        wakeLock?.release()
        wakeLock = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "wakemix:ring").apply {
            setReferenceCounted(false)
            acquire(Ring.CAP + 10_000)
        }
        // Music of other apps pauses, and goes on after the ring.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && focus == null) {
            focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(ClipPlayer.ATTRIBUTES)
                .build()
                .also { getSystemService(AudioManager::class.java).requestAudioFocus(it) }
        }
    }

    private fun show() {
        val notifications = getSystemService(NotificationManager::class.java)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(CHANNEL, texts.channel, NotificationManager.IMPORTANCE_HIGH)
            // The ring makes the sound.
            channel.setSound(null, null)
            channel.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            notifications.createNotificationChannel(channel)
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this).setPriority(Notification.PRIORITY_MAX)
        }
        val open = PendingIntent.getActivity(
            this,
            1,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE,
        )
        builder.setSmallIcon(R.drawable.ic_alarm)
            .setContentTitle(texts.title)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setContentIntent(open)
        if (getSystemService(UserManager::class.java).isUserUnlocked) {
            // Stop is only on the ringing screen, which knows "Hold to stop".
            builder.setFullScreenIntent(open, true)
        } else {
            // The app cannot open before the first unlock after a restart.
            val stop = PendingIntent.getService(
                this,
                2,
                Intent(this, RingService::class.java).setAction(STOP),
                PendingIntent.FLAG_IMMUTABLE,
            )
            @Suppress("DEPRECATION")
            builder.addAction(Notification.Action.Builder(0, texts.stop, stop).build())
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // Android otherwise shows it, and so the ringing screen, up to 10 s later.
            builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIFICATION, builder.build(), ServiceInfo.FOREGROUND_SERVICE_TYPE_SYSTEM_EXEMPTED)
        } else {
            startForeground(NOTIFICATION, builder.build())
        }
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        ring = null
        if (instance === this) instance = null
        player?.release()
        next?.second?.release()
        wakeLock?.release()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focus?.let { getSystemService(AudioManager::class.java).abandonAudioFocusRequest(it) }
        }
        unregisterReceiver(unlocked)
        clipEnded()
        Log.i(AlarmStore.TAG, "The ring is over")
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL = "alarms"
        private const val NOTIFICATION = 1
        private const val STOP = "com.asanali.shuffle_alarm.STOP"

        /** How long before its start a clip gets ready. */
        private const val AHEAD = 2_000L

        /** A clip that starts later than this seeks to where the clock is. */
        private const val LATE = 500L

        private var instance: RingService? = null

        /** Android was asked to start the service, and has not yet. */
        private var starting = false
        private val waiting = mutableListOf<() -> Unit>()

        /**
         * Calls [done] when the clip that rings ends, or the ring. Returns false when nothing
         * rings.
         */
        fun whenClipEnds(done: () -> Unit): Boolean {
            if (instance == null && !starting) return false
            waiting += done
            return true
        }

        private fun clipEnded() {
            val done = waiting.toList()
            waiting.clear()
            done.forEach { it() }
        }

        /** Runs while [ring] is not null. Returns false when Android does not let it start now. */
        fun follow(context: Context, ring: Ring?): Boolean {
            val service = Intent(context, RingService::class.java)
            if (ring == null) {
                // One that is still starting finds no ring, and stops itself: Android ends an app
                // whose service stops before it shows its notification.
                instance?.stopSelf()
                return true
            }
            if (instance?.ring == ring) return true
            return try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(service)
                } else {
                    context.startService(service)
                }
                starting = true
                true
            } catch (e: IllegalStateException) {
                Log.w(AlarmStore.TAG, "The ring cannot start from here: $e")
                false
            }
        }
    }
}
