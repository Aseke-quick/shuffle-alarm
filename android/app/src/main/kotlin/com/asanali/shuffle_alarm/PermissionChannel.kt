package com.asanali.shuffle_alarm

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** What an alarm needs to be allowed to do, and where the person allows it. */
class PermissionChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "wakemix/permissions")

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "missing" -> result.success(missing())
                "request" -> {
                    request(call.arguments as String)
                    result.success(null)
                }
                "battery" -> {
                    open(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun close() = channel.setMethodCallHandler(null)

    private fun missing(): List<String> = buildList {
        val notifications = activity.getSystemService(NotificationManager::class.java)
        if (!notifications.areNotificationsEnabled()) add("notifications")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            !activity.getSystemService(AlarmManager::class.java).canScheduleExactAlarms()
        ) {
            add("exactAlarms")
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE &&
            !notifications.canUseFullScreenIntent()
        ) {
            add("fullScreen")
        }
    }

    private fun request(name: String) {
        val app = Uri.parse("package:${activity.packageName}")
        when (name) {
            "notifications" -> requestNotifications()
            "exactAlarms" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                open(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, app))
            }
            "fullScreen" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                open(Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, app))
            }
        }
    }

    /**
     * Android's own question, where it can still ask it, and otherwise the app's notification
     * settings. Android stops asking after two refusals, without saying so.
     */
    private fun requestNotifications() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            val prefs = activity.getSharedPreferences("wakemix_permissions", Context.MODE_PRIVATE)
            val asked = prefs.getBoolean("asked", false)
            if (!asked ||
                activity.shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS)
            ) {
                prefs.edit().putBoolean("asked", true).apply()
                activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
                return
            }
        }
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
        } else {
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.parse("package:${activity.packageName}"),
            )
        }
        open(intent)
    }

    /** A phone without the settings page, as some makers have, opens nothing. */
    private fun open(intent: Intent) {
        runCatching { activity.startActivity(intent) }
    }
}
