package app.waraq.reader

import android.app.Notification
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat

/**
 * Keeps the process alive while a library update the user started runs
 * (see [KeepAliveService] for why), and is that update's progress
 * notification: a progress bar, the novels being checked, and a Cancel
 * action — what Mihon's library-update notification offers.
 *
 * Every string comes from Dart, in the language the user picked in the
 * app, so this notification reads the same as the ones Dart posts.
 *
 * It runs on the library-progress channel the Dart side uses for the
 * background update's progress, so the user mutes one channel for both —
 * but under its OWN id: the background job's WorkManager service posts
 * under the progress id before Dart can check the lease, and sharing it
 * would let that replace (then remove) this notification and its Cancel.
 */
class LibraryUpdateService : KeepAliveService() {

    override val notificationId = NOTIFICATION_ID
    override val stopAction = ACTION_STOP

    override fun onCommand(intent: Intent?): Boolean {
        if (intent?.action != ACTION_CANCEL) return false
        // The update runs in Dart; tell it. The notification stays until
        // the update has actually stopped and Dart stops the service.
        val forward = onCancelRequested
        if (forward != null) {
            forward()
        } else {
            // No engine to tell: the update died with it. Take the
            // notification down rather than leave a dead Cancel button.
            stopForegroundCompat()
            stopSelf()
        }
        return true
    }

    override fun buildNotification(intent: Intent?): Notification {
        val channelName = intent?.getStringExtra(EXTRA_CHANNEL_NAME).orEmpty()
        ensureChannel(CHANNEL_ID, channelName.ifEmpty { "Library updates" })
        val done = intent?.getIntExtra(EXTRA_DONE, 0) ?: 0
        val total = intent?.getIntExtra(EXTRA_TOTAL, 0) ?: 0
        val text = intent?.getStringExtra(EXTRA_TEXT).orEmpty()
        val cancel = PendingIntent.getService(
            this,
            1,
            Intent(this, LibraryUpdateService::class.java).setAction(ACTION_CANCEL),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(intent?.getStringExtra(EXTRA_TITLE).orEmpty())
            .setContentText(text)
            // Several sources run at once: one title per line.
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setSmallIcon(android.R.drawable.stat_notify_sync)
            // Indeterminate until the update knows how many novels it has.
            .setProgress(total, done, total == 0)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(openAppIntent())
            .addAction(
                android.R.drawable.ic_menu_close_clear_cancel,
                intent?.getStringExtra(EXTRA_CANCEL_LABEL).orEmpty(),
                cancel,
            )
            .build()
    }

    companion object {
        /** `NotificationChannels.progress` on the Dart side. */
        private const val CHANNEL_ID = "library_progress"

        /** `NotificationIds.libraryUpdateService` on the Dart side. */
        private const val NOTIFICATION_ID = -104

        private const val ACTION_STOP = "app.waraq.reader.STOP_LIBRARY_UPDATE"
        private const val ACTION_CANCEL = "app.waraq.reader.CANCEL_LIBRARY_UPDATE"
        private const val EXTRA_TITLE = "title"
        private const val EXTRA_TEXT = "text"
        private const val EXTRA_DONE = "done"
        private const val EXTRA_TOTAL = "total"
        private const val EXTRA_CANCEL_LABEL = "cancelLabel"
        private const val EXTRA_CHANNEL_NAME = "channelName"

        /**
         * Set by [MainActivity] to forward Cancel to Dart. Null when no
         * engine is attached — then there is no update to cancel either.
         */
        @Volatile
        var onCancelRequested: (() -> Unit)? = null

        /** Starts the service, or updates its notification if already up. */
        fun start(context: Context, args: Map<String, Any?>) {
            val intent = Intent(context, LibraryUpdateService::class.java)
                .putExtra(EXTRA_TITLE, args[EXTRA_TITLE] as? String)
                .putExtra(EXTRA_TEXT, args[EXTRA_TEXT] as? String)
                .putExtra(EXTRA_DONE, (args[EXTRA_DONE] as? Number)?.toInt() ?: 0)
                .putExtra(EXTRA_TOTAL, (args[EXTRA_TOTAL] as? Number)?.toInt() ?: 0)
                .putExtra(EXTRA_CANCEL_LABEL, args[EXTRA_CANCEL_LABEL] as? String)
                .putExtra(EXTRA_CHANNEL_NAME, args[EXTRA_CHANNEL_NAME] as? String)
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
                Intent(context, LibraryUpdateService::class.java)
                    .setAction(ACTION_STOP),
            )
        }
    }
}
