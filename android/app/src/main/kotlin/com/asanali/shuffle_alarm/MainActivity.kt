package com.asanali.shuffle_alarm

import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var alarms: AlarmChannel? = null
    private var sounds: SoundChannel? = null
    private var permissions: PermissionChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        open = this
        overLock(AlarmStore(this).ringing().first != null)
        super.onCreate(savedInstanceState)
    }

    override fun onDestroy() {
        if (open === this) open = null
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        alarms = AlarmChannel(applicationContext, messenger)
        sounds = SoundChannel(applicationContext, messenger)
        permissions = PermissionChannel(this, messenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        alarms?.close()
        sounds?.close()
        permissions?.close()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    /**
     * Shows the app over the lock screen, turns the screen on and keeps it on, while an alarm
     * rings. Not at other times: the rest of the app needs the phone unlocked.
     */
    private fun overLock(ringing: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(ringing)
            setTurnScreenOn(ringing)
        } else {
            @Suppress("DEPRECATION")
            flag(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
                ringing,
            )
        }
        flag(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON, ringing)
    }

    private fun flag(flags: Int, on: Boolean) = if (on) window.addFlags(flags) else window.clearFlags(flags)

    companion object {
        private var open: MainActivity? = null

        fun showOverLock(ringing: Boolean) {
            open?.overLock(ringing)
        }
    }
}
