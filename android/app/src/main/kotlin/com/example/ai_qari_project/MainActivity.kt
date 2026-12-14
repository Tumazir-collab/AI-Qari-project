package com.example.ai_qari_project

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.EventChannel
import android.hardware.GeomagneticField
import android.content.Context
import android.media.AudioAttributes
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings

class MainActivity : AudioServiceActivity() {
    private var qiblaCompass: QiblaCompassStream? = null
    private var qiblaChannel: EventChannel? = null
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        qiblaCompass = QiblaCompassStream(this)
        qiblaChannel = EventChannel(flutterEngine.dartExecutor.binaryMessenger, "ai_qari/qibla_compass")
        qiblaChannel?.setStreamHandler(qiblaCompass)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ai_qari/explore")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hapticsAvailable" -> result.success(runCatching { counterVibrator()?.hasVibrator() == true }.getOrDefault(false))
                    "hapticPulse" -> result.success(pulseCounter(call.argument<Boolean>("complete") == true))
                    "declination" -> {
                        val lat = call.argument<Double>("latitude")
                        val lon = call.argument<Double>("longitude")
                        if (lat == null || lon == null || !lat.isFinite() || !lon.isFinite() || lat !in -90.0..90.0 || lon !in -180.0..180.0) {
                            result.error("INVALID_LOCATION", "Invalid coordinates", null)
                        } else {
                            result.success(GeomagneticField(lat.toFloat(), lon.toFloat(), 0f, System.currentTimeMillis()).declination.toDouble())
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun counterVibrator(): Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
    } else {
        getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
    }

    @Suppress("DEPRECATION")
    private fun pulseCounter(complete: Boolean): Boolean {
        return try {
            val vibrator = counterVibrator() ?: return false
            if (!vibrator.hasVibrator() || Settings.System.getInt(contentResolver, Settings.System.HAPTIC_FEEDBACK_ENABLED, 1) == 0) return false
            val duration = if (complete) 60L else 26L
            val audio = AudioAttributes.Builder()
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                .build()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                vibrator.vibrate(
                    VibrationEffect.createOneShot(duration, VibrationEffect.DEFAULT_AMPLITUDE),
                    VibrationAttributes.Builder().setUsage(VibrationAttributes.USAGE_TOUCH).build()
                )
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(VibrationEffect.createOneShot(duration, VibrationEffect.DEFAULT_AMPLITUDE), audio)
            } else {
                vibrator.vibrate(duration, audio)
            }
            true
        } catch (_: RuntimeException) {
            false
        }
    }

    override fun onResume() {
        super.onResume()
        qiblaCompass?.resume()
    }

    override fun onPause() {
        qiblaCompass?.pause()
        super.onPause()
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        qiblaCompass?.onCancel(null)
        qiblaChannel?.setStreamHandler(null)
        qiblaCompass = null
        qiblaChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
