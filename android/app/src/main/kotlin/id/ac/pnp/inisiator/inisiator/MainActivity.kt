package id.ac.pnp.inisiator.inisiator

import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity(), SensorEventListener {
    private val sensors by lazy { getSystemService(SENSOR_SERVICE) as SensorManager }
    private val prefs by lazy { getSharedPreferences("feedback", MODE_PRIVATE) }
    private var feedback: MethodChannel? = null
    private var lastPeak = 0L
    private var peaks = 0
    private var armed = true
    private var cooldown = 0L
    private var active = false

    private fun updateSensor() {
        sensors.unregisterListener(this)
        peaks = 0
        armed = true
        if (active && prefs.getBoolean("shake", true)) {
            sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)?.let {
                sensors.registerListener(this, it, SensorManager.SENSOR_DELAY_GAME)
            }
        }
    }

    override fun onResume() {
        super.onResume()
        active = true
        updateSensor()
    }

    override fun onPause() {
        active = false
        updateSensor()
        super.onPause()
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    override fun onSensorChanged(event: SensorEvent) {
        val now = event.timestamp / 1_000_000
        if (now < cooldown) return
        val (x, y, z) = event.values
        val force = x*x + y*y + z*z
        if (force < 14f * 14f) armed = true
        if (!armed || force < 22f * 22f || now - lastPeak < 100) return
        armed = false
        peaks = if (now - lastPeak > 550) 1 else peaks + 1
        lastPeak = now
        if (peaks >= 3) {
            peaks = 0
            cooldown = now + 3000
            feedback?.invokeMethod("shake", null)
        }
    }

    private var notifChannel: MethodChannel? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        feedback = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "domas/feedback")
        feedback?.setMethodCallHandler { call, result ->
            when (call.method) {
                "enabled" -> result.success(prefs.getBoolean("shake", true))
                "toggle" -> {
                    prefs.edit().putBoolean("shake", call.arguments == true).apply()
                    updateSensor()
                    result.success(null)
                }
                "share" -> {
                    val send = Intent(Intent.ACTION_SEND).apply {
                        type = "text/plain"
                        putExtra(Intent.EXTRA_TEXT, call.arguments as String)
                    }
                    startActivity(Intent.createChooser(send, "Bagikan masukan DOMAS"))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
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
        feedback?.setMethodCallHandler(null)
        feedback = null
        DomasNotificationListener.liveCallback = null
        notifChannel?.setMethodCallHandler(null)
        notifChannel = null
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL_NAME = "domas/notifications"
    }
}
