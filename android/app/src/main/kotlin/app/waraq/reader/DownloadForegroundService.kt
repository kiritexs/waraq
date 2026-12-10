package app.waraq.reader

import android.app.Notification
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat

/**
 * Keeps the process alive while the download queue drains. See
 * [KeepAliveService] for why; this only says what the notification shows.
 *
 * The app already posted an `ongoing: true` progress notification, which
 * LOOKED like this but carried no priority at all — that mismatch is why
 * the timeouts it fixes were surprising rather than expected.
 */
class DownloadForegroundService : KeepAliveService() {

    override val notificationId = NOTIFICATION_ID
    override val stopAction = ACTION_STOP

    override fun buildNotification(intent: Intent?): Notification {
        ensureChannel(CHANNEL_ID, getString(R.string.download_service_channel))
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(getString(R.string.download_service_title))
            .setContentText(intent?.getStringExtra(EXTRA_TEXT).orEmpty())
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setOngoing(true)
            // Silent: the queue updates this every chapter, and a sound or
            // heads-up per chapter would be intolerable on a long download.
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(openAppIntent())
            .build()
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
