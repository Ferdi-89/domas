package id.ac.pnp.inisiator.inisiator

import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private var notifChannel: MethodChannel? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NAME,
        )
        notifChannel = channel

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "isNotificationAccessEnabled" -> {
                    result.success(DomasNotificationListener.isAccessEnabled(this))
                }
                "openNotificationAccessSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "openAppDetailsSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                            data = Uri.fromParts("package", packageName, null)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "drainPendingNotifications" -> {
                    result.success(DomasNotificationListener.drainPending(this))
                }
                else -> result.notImplemented()
            }
        }

        DomasNotificationListener.liveCallback = { payload ->
            mainHandler.post {
                notifChannel?.invokeMethod("onNotification", payload)
            }
        }
    }

    override fun onDestroy() {
        DomasNotificationListener.liveCallback = null
        notifChannel?.setMethodCallHandler(null)
        notifChannel = null
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL_NAME = "domas/notifications"
    }
}
