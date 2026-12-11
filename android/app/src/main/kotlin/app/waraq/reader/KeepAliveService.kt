package app.waraq.reader

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

/**
 * Keeps the process alive while the Dart side does work the user asked for.
 *
 * WHY THIS EXISTS
 * ---------------
 * Downloads and library updates are ordinary Futures on the app's Dart
 * isolate. The moment the activity stops, Android treats the process as
 * cached and — from Android 12, and far sooner on MIUI — SIGSTOPs it.
 * Every deadline in the work then expires while frozen, so the user came
 * back to a wall of "timed out" failures for work that had been going
 * perfectly well.
 *
 * A foreground service is the documented way to say "this process is doing
 * something the user asked for". It does NOT move the work: the Dart code
 * is untouched and still runs on the app's isolate. All this changes is
 * the process's priority, which is precisely the problem.
 *
 * Shared by [DownloadForegroundService] and [LibraryUpdateService]: each
 * says what its notification looks like; the lifecycle — the start/stop
 * commands, the Android 14 service type, not being sticky — is the same
 * and lives here once.
 *
 * Written by hand rather than pulling in a foreground-task package: two
 * small services do not justify a dependency that would own the app's
 * lifecycle.
 */
abstract class KeepAliveService : Service() {

    /** The notification id this service runs under. */
    protected abstract val notificationId: Int

    /** The intent action that stops this service. */
    protected abstract val stopAction: String

    /**
     * The notification for [intent]'s extras. Called for every start
     * command, so a repeated start updates the notification in place.
     */
    protected abstract fun buildNotification(intent: Intent?): Notification

    /**
     * A command other than start/stop (e.g. a notification action).
     * Return true when handled — the notification is then left as it is.
     */
    protected open fun onCommand(intent: Intent?): Boolean = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == stopAction) {
            stopForegroundCompat()
            stopSelf()
            return START_NOT_STICKY
        }
        if (onCommand(intent)) return START_NOT_STICKY

        val notification = buildNotification(intent)
        // Android 14 requires the type at startForeground time, and it must
        // match the one declared in the manifest.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                notificationId,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
            )
        } else {
            startForeground(notificationId, notification)
        }

        // NOT sticky. If Android kills the process there is no Dart isolate
        // left to do the work, so resurrecting a bare service would show a
        // notification for work that is not happening. Downloads resume on
        // the next launch (their rows persist); an update is simply re-run.
        return START_NOT_STICKY
    }

    /**
     * Swiped away from recents. The Dart engine — and with it the work —
     * goes with the activity, so a service left running would show a
     * frozen notification for work that is not happening.
     */
    override fun onTaskRemoved(rootIntent: Intent?) {
        stopForegroundCompat()
        stopSelf()
        super.onTaskRemoved(rootIntent)
    }

    /**
     * Android 15+: dataSync services share a daily time budget. When it
     * runs out the service must stop within seconds or the app crashes.
     * The Dart work carries on as best it can without the priority boost.
     */
    override fun onTimeout(startId: Int, fgsType: Int) {
        stopForegroundCompat()
        stopSelf()
    }

    protected fun stopForegroundCompat() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    /** Tapping the notification brings the app back. */
    protected fun openAppIntent(): PendingIntent = PendingIntent.getActivity(
        this,
        0,
        Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP
        },
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    /**
     * Creates [id] at LOW importance — visible and persistent, never a
     * sound, never a heads-up: a status indicator, not an alert. A channel
     * that already exists (the Dart side may have made it, with the app's
     * own language) is left exactly as it is.
     */
    protected fun ensureChannel(id: String, name: String) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(id) != null) return
        manager.createNotificationChannel(
            NotificationChannel(id, name, NotificationManager.IMPORTANCE_LOW)
                .apply { setShowBadge(false) },
        )
    }
}
