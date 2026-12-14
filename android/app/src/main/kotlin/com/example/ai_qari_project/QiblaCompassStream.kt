package com.example.ai_qari_project

import android.app.Activity
import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.Surface
import io.flutter.plugin.common.EventChannel
import kotlin.math.acos

class QiblaCompassStream(private val activity: Activity) : EventChannel.StreamHandler, SensorEventListener {
    private val manager = activity.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val sensor = manager.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
    private val matrix = FloatArray(9)
    private val adjusted = FloatArray(9)
    private val orientation = FloatArray(3)
    private var sink: EventChannel.EventSink? = null
    private var active = true
    private var registered = false
    private var accuracy = SensorManager.SENSOR_STATUS_UNRELIABLE
    private var lastTimestamp = 0L

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        stop()
        sink = events
        accuracy = SensorManager.SENSOR_STATUS_UNRELIABLE
        lastTimestamp = 0L
        start()
    }

    override fun onCancel(arguments: Any?) {
        stop()
        sink = null
    }

    fun resume() { active = true; start() }
    fun pause() { active = false; stop() }

    private fun start() {
        if (!active || registered || sink == null) return
        if (sensor == null) {
            sink?.error("NO_COMPASS", "This device has no north-referenced rotation sensor.", null)
            return
        }
        registered = manager.registerListener(this, sensor, SensorManager.SENSOR_DELAY_GAME)
        if (!registered) sink?.error("NO_COMPASS", "The compass sensor could not be started.", null)
    }

    private fun stop() {
        manager.unregisterListener(this)
        registered = false
    }

    override fun onAccuracyChanged(sensor: Sensor?, value: Int) { accuracy = value }

    @Suppress("DEPRECATION")
    override fun onSensorChanged(event: SensorEvent) {
        if (event.timestamp - lastTimestamp < 16000000L) return
        lastTimestamp = event.timestamp
        SensorManager.getRotationMatrixFromVector(matrix, event.values.copyOfRange(0, minOf(4, event.values.size)))
        val axes = when (activity.windowManager.defaultDisplay.rotation) {
            Surface.ROTATION_90 -> SensorManager.AXIS_Y to SensorManager.AXIS_MINUS_X
            Surface.ROTATION_180 -> SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Y
            Surface.ROTATION_270 -> SensorManager.AXIS_MINUS_Y to SensorManager.AXIS_X
            else -> SensorManager.AXIS_X to SensorManager.AXIS_Y
        }
        SensorManager.remapCoordinateSystem(matrix, axes.first, axes.second, adjusted)
        SensorManager.getOrientation(adjusted, orientation)
        // Screen-top azimuth is undefined when the phone is vertical.
        val tilt = Math.toDegrees(acos(adjusted[8].toDouble().coerceIn(-1.0, 1.0)))
        val heading = (Math.toDegrees(orientation[0].toDouble()) + 360.0) % 360.0
        val error = event.values.getOrNull(4)?.takeIf { it.isFinite() && it >= 0f }
        sink?.success(mapOf(
            "heading" to heading,
            "tilt" to tilt,
            "accuracy" to accuracy,
            "headingError" to error?.let { Math.toDegrees(it.toDouble()) },
            "timestamp" to event.timestamp / 1000L
        ))
    }
}
