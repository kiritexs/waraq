package app.waraq.reader

import android.content.Intent
import android.os.Build
import android.view.WindowManager
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Host activity.
 *
 * Extends [FlutterFragmentActivity] rather than `FlutterActivity` because
 * the biometric prompt behind app lock (`local_auth`) is a Fragment and
 * needs a FragmentActivity to attach to. It is otherwise a drop-in
 * replacement.
 */
class MainActivity : FlutterFragmentActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Secure screen. FLAG_SECURE is the only thing that actually
        // blocks screenshots, screen recording, and the thumbnail Android
        // shows in the app switcher — a Flutter-side overlay can hide the
        // last of those but none of the others. There is no plugin for
        // this worth a dependency, so it is one channel with one method.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SECURE_SCREEN_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setSecure" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    // Window flags must be set on the UI thread.
                    runOnUiThread {
                        if (enabled) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        // Downloads keep the process alive through a foreground service
        // while the queue drains. Same reasoning as the channel above:
        // one service, three commands, not worth a dependency.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DOWNLOAD_SERVICE_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                // `start` doubles as the update: re-issuing it while the
                // service is up just refreshes the notification text.
                "start", "update" -> {
                    val text = call.argument<String>("text").orEmpty()
                    DownloadForegroundService.start(this, text)
                    result.success(null)
                }
                "stop" -> {
                    DownloadForegroundService.stop(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        // A library update the user started: the service keeps the process
        // alive and IS the progress notification; its Cancel action comes
        // back to Dart over the same channel.
        val libraryUpdate = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            LIBRARY_UPDATE_CHANNEL,
        )
        libraryUpdate.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    @Suppress("UNCHECKED_CAST")
                    val args = (call.arguments as? Map<String, Any?>).orEmpty()
                    LibraryUpdateService.start(this, args)
                    result.success(null)
                }
                "stop" -> {
                    LibraryUpdateService.stop(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        LibraryUpdateService.onCancelRequested = {
            // invokeMethod must run on the platform thread.
            runOnUiThread { libraryUpdate.invokeMethod("cancelRequested", null) }
        }

        // Full-screen reading.
        //
        // NOT `SystemChrome.setEnabledSystemUIMode(immersiveSticky)`.
        // That takes Flutter's legacy path: it first calls
        // `disableEdgeToEdge()` — `setDecorFitsSystemWindows(window,
        // true)`, so the window STOPS drawing under the bars — and then
        // applies `View.SYSTEM_UI_FLAG_*`, which Flutter's own source
        // says "the Android system will ignore" when the app targets
        // API 36, as this one does. The result is the worst of both:
        // the bars stay, the window shrinks away from them, and the
        // strip they sit in renders as the window background — a black
        // bar where the status bar used to be.
        //
        // So do what Mihon does, with the API that is not deprecated:
        // keep the decor edge-to-edge and drive the bars through
        // `WindowInsetsControllerCompat`, with the transient-by-swipe
        // behaviour that lets a swipe from an edge peek at them.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            IMMERSIVE_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setImmersive" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    runOnUiThread {
                        // Re-asserted every time: Flutter resets this
                        // whenever it applies a system UI mode of its own.
                        WindowCompat.setDecorFitsSystemWindows(window, false)

                        // THE piece Flutter never sets, and the reason
                        // Mihon can take the whole screen while we could
                        // not. Mihon calls androidx's `enableEdgeToEdge()`,
                        // which opts the window into the display cutout;
                        // Flutter's edge-to-edge is only
                        // `setDecorFitsSystemWindows(false)` and leaves the
                        // cutout mode at DEFAULT.
                        //
                        // Under DEFAULT, Android will not let a window into
                        // the cutout region in portrait — so hiding the
                        // status bar does not hand that strip to the app,
                        // it letterboxes it and paints it with the window
                        // background. That is the black bar: not a failure
                        // to hide the bar, a refusal to give us the space
                        // the bar was using.
                        //
                        // Confirmed by diffing the two live windows on the
                        // same phone: Mihon's reader reports
                        // `layoutInDisplayCutoutMode=always`, ours reported
                        // nothing at all.
                        //
                        // Text still keeps clear of the punch-hole: Flutter
                        // reports `max(systemBars, cutout.safeInset)` as
                        // padding, so `SafeArea` accounts for it even with
                        // the bars gone.
                        // The VERSION GUARD WRAPS THE WHOLE BLOCK, not just
                        // the value. `layoutInDisplayCutoutMode` is API 28,
                        // `minSdk` here is 24, and Kotlin compiles both the
                        // read and the write to direct field access — so on
                        // Android 7.0-8.1 this threw `NoSuchFieldError`. That
                        // is an Error, not a RuntimeException, so Flutter's
                        // MethodChannel handler does not catch it and the
                        // PROCESS DIES: on every chapter opened, and again on
                        // every chapter closed, because the restore path runs
                        // the same assignment with `enabled = false`.
                        //
                        // Devices below API 28 have no cutout to lay out
                        // into, so skipping this entirely is also correct —
                        // `WindowInsetsControllerCompat` below still hides
                        // the bars there.
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                            window.attributes = window.attributes.apply {
                                layoutInDisplayCutoutMode = when {
                                    !enabled ->
                                        WindowManager.LayoutParams
                                            .LAYOUT_IN_DISPLAY_CUTOUT_MODE_DEFAULT
                                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.R ->
                                        WindowManager.LayoutParams
                                            .LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
                                    else ->
                                        WindowManager.LayoutParams
                                            .LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
                                }
                            }
                        }
                        val controller =
                            WindowInsetsControllerCompat(window, window.decorView)
                        controller.systemBarsBehavior =
                            WindowInsetsControllerCompat
                                .BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                        if (enabled) {
                            controller.hide(WindowInsetsCompat.Type.systemBars())
                        } else {
                            controller.show(WindowInsetsCompat.Type.systemBars())
                        }
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        // The forwarder holds this engine's channel; drop it with the engine
        // so a Cancel tapped after it is gone goes nowhere instead of into a
        // detached messenger.
        LibraryUpdateService.onCancelRequested = null
        // The engine runs the update; without it the update is over. Take
        // its notification down (stopService has no background limits).
        stopService(Intent(this, LibraryUpdateService::class.java))
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private companion object {
        const val SECURE_SCREEN_CHANNEL = "app.waraq.reader/secure_screen"
        const val DOWNLOAD_SERVICE_CHANNEL = "app.waraq.reader/download_service"
        const val LIBRARY_UPDATE_CHANNEL = "app.waraq.reader/library_update"
        const val IMMERSIVE_CHANNEL = "app.waraq.reader/immersive"
    }
}
