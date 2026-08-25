package app.waraq.reader

import android.view.WindowManager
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
    }

    private companion object {
        const val SECURE_SCREEN_CHANNEL = "app.waraq.reader/secure_screen"
    }
}
