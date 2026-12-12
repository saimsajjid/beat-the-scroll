package com.cui.beat_the_scroll

import android.Manifest
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val MAPS_CHANNEL = "com.cui.beat_the_scroll/maps"
        private const val NOTIF_CHANNEL = "com.cui.beat_the_scroll/focus_notifications"
        private const val STATUS_CHANNEL_ID = "focus_status_channel"
        private const val ALERT_CHANNEL_ID = "focus_alert_channel"
        private const val FOCUS_NOTIF_ID = 202601
        private const val NOTIF_PERMISSION_REQ = 1001
    }

    private val handler = Handler(Looper.getMainLooper())
    private var completionRunnable: Runnable? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ensureNotificationChannels()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MAPS_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "openDirections") {
                    val lat = call.argument<Double>("lat")
                    val lon = call.argument<Double>("lon")
                    val label = call.argument<String>("label") ?: "Study Spot"
                    if (lat == null || lon == null) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    result.success(launchDirections(lat, lon, label))
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NOTIF_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestPermission" -> {
                        requestNotificationPermission()
                        result.success(true)
                    }
                    "isScreenLockedOrOff" -> {
                        result.success(isScreenLockedOrOff())
                    }
                    "showRunningLocked" -> {
                        val subject = call.argument<String>("subjectTag") ?: "Study"
                        val remainingSeconds = call.argument<Int>("remainingSeconds") ?: 0
                        val durationMinutes = call.argument<Int>("durationMinutes") ?: 25
                        showRunningLockedNotification(subject, remainingSeconds, durationMinutes)
                        result.success(true)
                    }
                    "showPausedAppSwitch" -> {
                        val subject = call.argument<String>("subjectTag") ?: "Study"
                        val remainingClock = call.argument<String>("remainingClock") ?: ""
                        showPausedNotification(subject, remainingClock)
                        result.success(true)
                    }
                    "cancelAll" -> {
                        cancelNotifications()
                        result.success(true)
                    }
                    "setKeepScreenOn" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        runOnUiThread {
                            if (enabled) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            }
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun requestNotificationPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                requestPermissions(
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    NOTIF_PERMISSION_REQ
                )
            }
        }
    }

    private fun isScreenLockedOrOff(): Boolean {
        val power = getSystemService(Context.POWER_SERVICE) as? PowerManager
        val keyguard = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        val screenOff = power != null && !power.isInteractive
        val locked = keyguard != null && keyguard.isKeyguardLocked
        return screenOff || locked
    }

    private fun ensureNotificationChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                ?: return
            val statusChannel = NotificationChannel(
                STATUS_CHANNEL_ID,
                "Focus Session Status",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Live status when screen is locked or timer is paused"
                setShowBadge(false)
            }
            val alertChannel = NotificationChannel(
                ALERT_CHANNEL_ID,
                "Focus Session Alerts",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Alerts when a focus session finishes or auto-pauses"
            }
            nm.createNotificationChannel(statusChannel)
            nm.createNotificationChannel(alertChannel)
        }
    }

    private fun appLaunchPendingIntent(): PendingIntent {
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getActivity(this, 0, launchIntent, flags)
    }

    private fun buildNotification(
        channelId: String,
        title: String,
        body: String,
        ongoing: Boolean,
        countdownTargetMs: Long? = null
    ): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        builder
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title)
            .setContentText(body)
            .setOngoing(ongoing)
            .setAutoCancel(!ongoing)
            .setOnlyAlertOnce(ongoing)
            .setContentIntent(appLaunchPendingIntent())

        if (countdownTargetMs != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            builder
                .setWhen(countdownTargetMs)
                .setShowWhen(true)
                .setUsesChronometer(true)
                .setChronometerCountDown(true)
        }

        return builder.build()
    }

    private fun hasNotificationPermission(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            return checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        }
        return true
    }

    private fun showRunningLockedNotification(
        subject: String,
        remainingSeconds: Int,
        durationMinutes: Int
    ) {
        if (!hasNotificationPermission()) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        val targetMs = System.currentTimeMillis() + (remainingSeconds.coerceAtLeast(1) * 1000L)

        val notif = buildNotification(
            channelId = STATUS_CHANNEL_ID,
            title = "Focusing · $subject",
            body = "Screen locked · Timer running",
            ongoing = true,
            countdownTargetMs = targetMs
        )
        nm.notify(FOCUS_NOTIF_ID, notif)

        cancelCompletionCallback()
        if (remainingSeconds > 0) {
            val runnable = Runnable {
                if (!hasNotificationPermission()) return@Runnable
                val doneNotif = buildNotification(
                    channelId = ALERT_CHANNEL_ID,
                    title = "Session Complete · $subject",
                    body = "$durationMinutes min finished. Tap to claim your XP.",
                    ongoing = false
                )
                nm.notify(FOCUS_NOTIF_ID, doneNotif)
            }
            completionRunnable = runnable
            handler.postDelayed(runnable, remainingSeconds * 1000L)
        }
    }

    private fun showPausedNotification(subject: String, remainingClock: String) {
        cancelCompletionCallback()
        if (!hasNotificationPermission()) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        val remainingPart = if (remainingClock.isNotEmpty()) "$remainingClock left · " else ""
        val notif = buildNotification(
            channelId = ALERT_CHANNEL_ID,
            title = "Focus paused (switched apps)",
            body = "$subject · ${remainingPart}Tap to return",
            ongoing = false
        )
        nm.notify(FOCUS_NOTIF_ID, notif)
    }

    private fun cancelCompletionCallback() {
        completionRunnable?.let { handler.removeCallbacks(it) }
        completionRunnable = null
    }

    private fun cancelNotifications() {
        cancelCompletionCallback()
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        nm.cancel(FOCUS_NOTIF_ID)
    }

    override fun onDestroy() {
        cancelCompletionCallback()
        super.onDestroy()
    }

    private fun launchDirections(lat: Double, lon: Double, label: String): Boolean {
        val candidates = listOf(
            Uri.parse("https://www.google.com/maps/dir/?api=1&destination=$lat,$lon"),
            Uri.parse("geo:$lat,$lon?q=$lat,$lon(${Uri.encode(label)})")
        )
        for (uri in candidates) {
            val intent = Intent(Intent.ACTION_VIEW, uri).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (intent.resolveActivity(packageManager) != null) {
                try {
                    startActivity(intent)
                    return true
                } catch (_: ActivityNotFoundException) {
                    // Try next candidate
                }
            }
        }
        return false
    }
}
