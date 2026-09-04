package app.waraq.reader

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
import androidx.core.app.NotificationCompat

/**
 * Keeps the process alive while the download queue drains.
 *
 * WHY THIS EXISTS
 * ---------------
 * Downloads are ordinary Futures on the app's Dart isolate. The moment
 * the activity stops, Android treats the process as cached and — from
 * Android 12, and far sooner on MIUI — SIGSTOPs it. Every deadline in the
 * download pipeline then expires while frozen, so the user came back to a
 * wall of "timed out" failures for chapters that had been fetching
 * perfectly well.
 *
 * A foreground service is the documented way to say "this process is
 * doing something the user asked for". It does NOT move the work: the
 * download code is untouched and still runs on the Dart isolate. All this
 * changes is the process's priority, which is precisely the problem.
 *
 * The app already posted an `ongoing: true` progress notification, which
 * LOOKED like this but carried no priority at all — that mismatch is why
 * the failures were surprising rather than expected.
 *
 * Written by hand rather than pulling in a foreground-task package, for
 * the same reason `SECURE_SCREEN_CHANNEL` in [MainActivity] is: it is one
 * service with three commands, and a dependency would own more of the app
 * than the problem justifies.
 */
class DownloadForegroundService : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopForegroundCompat()
            stopSelf()
            return START_NOT_STICKY
        }

        val text = intent?.getStringExtra(EXTRA_TEXT).orEmpty()
        val notification = buildNotification(text)

        // Android 14 requires the type at startForeground time, and it
        // must match the one declared in the manifest.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        // NOT sticky. If Android kills the process there is no Dart
        // isolate left to download anything, so resurrecting a bare
        // service would show a notification for work that is not
        // happening. The queue resumes on next launch instead — rows
        // persist, and DownloadService restarts the worker on construction.
        return START_NOT_STICKY
    }

    private fun stopForegroundCompat() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    private fun buildNotification(text: String): Notification {
        ensureChannel()
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP
            },
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(getString(R.string.download_service_title))
            .setContentText(text)
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setOngoing(true)
            // Silent: the queue updates this every chapter, and a sound or
            // heads-up per chapter would be intolerable on a long download.
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(open)
            .build()
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID,
                getString(R.string.download_service_channel),
                // LOW: visible and persistent, but never makes a sound and
                // never interrupts. It is a status indicator, not an alert.
                NotificationManager.IMPORTANCE_LOW,
            ).apply { setShowBadge(false) },
        )
    }

    companion object {
        private const val CHANNEL_ID = "waraq_downloads_service"
        private const val NOTIFICATION_ID = 4711
        private const val EXTRA_TEXT = "text"
        private const val ACTION_STOP = "app.waraq.reader.STOP_DOWNLOADS"

        /** Starts the service, or updates its notification if already up. */
        fun start(context: Context, text: String) {
            val intent = Intent(context, DownloadForegroundService::class.java)
                .putExtra(EXTRA_TEXT, text)
            // startForegroundService obliges us to call startForeground
            // within a few seconds; onStartCommand does it synchronously.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.startService(
                Intent(context, DownloadForegroundService::class.java)
                    .setAction(ACTION_STOP),
            )
        }
    }
}
