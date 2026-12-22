package uy.recetas.recetas

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.SystemClock
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Los pasos en vivo, del sensor del teléfono. Lo usa lib/data/sensor_pasos.dart.
 *
 * Se escuchan dos sensores: el contador (exacto, pero puede tardar hasta 10
 * segundos) y el detector (avisa cada paso en menos de 2). Cómo se juntan
 * está en lib/logic/podometro.dart.
 */
class SensorPasos(private val activity: Activity, messenger: BinaryMessenger) :
    EventChannel.StreamHandler, SensorEventListener {
    private val sensores = activity.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private var salida: EventChannel.EventSink? = null
    private var esperandoPermiso: MethodChannel.Result? = null

    init {
        MethodChannel(messenger, "cuchara/pasos").setMethodCallHandler { call, result ->
            when (call.method) {
                "disponible" -> result.success(sensores.getDefaultSensor(Sensor.TYPE_STEP_COUNTER) != null)
                "permiso" -> result.success(tienePermiso())
                "pedirPermiso" -> pedirPermiso(result)
                else -> result.notImplemented()
            }
        }
        EventChannel(messenger, "cuchara/pasos_en_vivo").setStreamHandler(this)
    }

    /** Antes de Android 10 el sensor no pide permiso. */
    private fun tienePermiso(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
            activity.checkSelfPermission(Manifest.permission.ACTIVITY_RECOGNITION) == PackageManager.PERMISSION_GRANTED

    private fun pedirPermiso(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q || tienePermiso()) {
            result.success(true)
            return
        }
        esperandoPermiso?.success(false)
        esperandoPermiso = result
        activity.requestPermissions(arrayOf(Manifest.permission.ACTIVITY_RECOGNITION), PEDIDO)
    }

    /** MainActivity lo llama cuando se cierra un pedido de permiso. */
    fun alResponderPermiso(codigo: Int) {
        if (codigo != PEDIDO) return
        esperandoPermiso?.success(tienePermiso())
        esperandoPermiso = null
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        salida = events
        for (tipo in intArrayOf(Sensor.TYPE_STEP_COUNTER, Sensor.TYPE_STEP_DETECTOR)) {
            val sensor = sensores.getDefaultSensor(tipo) ?: continue
            // Último 0: sin juntar avisos, que lleguen apenas ocurren.
            sensores.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI, 0)
        }
    }

    override fun onCancel(arguments: Any?) = parar()

    fun parar() {
        sensores.unregisterListener(this)
        salida = null
    }

    override fun onSensorChanged(event: SensorEvent) {
        salida?.success(
            mapOf(
                "nanos" to event.timestamp,
                "contador" to
                    if (event.sensor.type == Sensor.TYPE_STEP_COUNTER) event.values[0].toLong() else null,
                "encendido" to System.currentTimeMillis() - SystemClock.elapsedRealtime(),
            ),
        )
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) = Unit

    private companion object {
        const val PEDIDO = 4071
    }
}
