package com.quickremote.quick_remote_app

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log
import io.flutter.plugin.common.MethodChannel

/**
 * Keeps the app's process, and with it the Flutter engine and the
 * connection to the PC or the Bluetooth keyboard, running while the phone is
 * locked or the app is in the background: a `connectedDevice` foreground
 * service with a partial wake lock (the Wi-Fi lock is MainActivity's, see
 * WifiLowLatency). Started and stopped from Dart over [CHANNEL]
 * (lib/services/background_session.dart) while a remote screen or the
 * Bluetooth connect screen is open.
 *
 * It replaced flutter_background, which required the battery optimization
 * exemption (REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, which Google Play allows
 * only for a few kinds of apps): a foreground service is enough for a
 * session the user keeps open.
 */
class SessionService : Service() {
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val title = intent?.getStringExtra(EXTRA_TITLE) ?: "QuickRemote"
        val text = intent?.getStringExtra(EXTRA_TEXT) ?: ""
        try {
            val notification = notification(title, text)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE)
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (e: Exception) {
            // Android 12+ refuses a foreground service started from the
            // background (ForegroundServiceStartNotAllowedException), 14+ one
            // whose type's prerequisites are missing.
            Log.w(TAG, "Foreground service refused: ${e.message}")
            starting = false
            stopSelf()
            return START_NOT_STICKY
        }
        starting = false
        if (stopWanted) {
            stopWanted = false
            stopSelf()
            return START_NOT_STICKY
        }
        acquireWakeLock()
        // A killed process does not come back to an open remote: not sticky.
        return START_NOT_STICKY
    }

    // The app swiped away from the recent apps: the session ends with it.
    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
        stopSelf()
    }

    // stopService/stopSelf: the notification goes with the service.
    override fun onDestroy() {
        releaseWakeLock()
        super.onDestroy()
    }

    private fun notification(title: String, text: String): Notification {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // Low: shown without a sound, as the session is the user's own.
            val channel = NotificationChannel(CHANNEL_ID, title, NotificationManager.IMPORTANCE_LOW)
            channel.setShowBadge(false)
            manager.createNotificationChannel(channel)
        }
        val open = packageManager.getLaunchIntentForPackage(packageName)
        val content = open?.let {
            PendingIntent.getActivity(this, 0, it, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setContentTitle(title)
            .setContentText(text)
            .setSmallIcon(R.drawable.ic_presenting)
            .setContentIntent(content)
            .setOngoing(true)
            .setShowWhen(false)
            .build()
    }

    @SuppressLint("WakelockTimeout")
    private fun acquireWakeLock() {
        if (wakeLock?.isHeld == true) return
        val power = getSystemService(Context.POWER_SERVICE) as PowerManager
        // Held for the session the user keeps open; released when it ends.
        wakeLock = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "QuickRemote:session").apply {
            setReferenceCounted(false)
            acquire()
        }
    }

    private fun releaseWakeLock() {
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
    }

    companion object {
        const val CHANNEL = "com.quickremote.quick_remote_app/session"
        private const val TAG = "SessionService"
        private const val CHANNEL_ID = "session"
        private const val NOTIFICATION_ID = 41
        private const val EXTRA_TITLE = "title"
        private const val EXTRA_TEXT = "text"

        // Main thread only, as are the channel's calls and the service's.
        /** startForegroundService was called, startForeground not yet. */
        private var starting = false

        /** The channel of the running engine. */
        private var attached: MethodChannel? = null

        /** The session ended while [starting]. */
        private var stopWanted = false

        /** Answers Dart's `start` (title, text) and `stop`. */
        fun attach(context: Context, channel: MethodChannel) {
            val app = context.applicationContext
            // A new engine starts without a session; one of an engine that
            // is gone would have nobody to end it.
            stop(app)
            attached = channel
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> result.success(
                        start(app, call.argument<String>("title") ?: "QuickRemote", call.argument<String>("text") ?: ""),
                    )
                    "stop" -> {
                        stop(app)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        /**
         * The engine of [channel] goes away, and with it the Dart side that
         * would end its session. Nothing when a newer engine has attached
         * meanwhile: the session is that one's.
         */
        fun detach(context: Context, channel: MethodChannel?) {
            if (channel == null || attached !== channel) return
            attached = null
            stop(context.applicationContext)
        }

        private fun start(context: Context, title: String, text: String): Boolean = try {
            val intent = Intent(context, SessionService::class.java)
                .putExtra(EXTRA_TITLE, title)
                .putExtra(EXTRA_TEXT, text)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
                starting = true
            } else {
                context.startService(intent)
            }
            stopWanted = false
            true
        } catch (e: Exception) {
            Log.w(TAG, "Session not started: ${e.message}")
            false
        }

        /**
         * Ends the session. Android kills an app whose service is stopped
         * between startForegroundService and startForeground, so in between
         * the service stops by itself once it is through.
         */
        private fun stop(context: Context) {
            if (starting) {
                stopWanted = true
                return
            }
            context.stopService(Intent(context, SessionService::class.java))
        }
    }
}
