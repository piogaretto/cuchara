package uy.recetas.recetas

import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.os.Build
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

// FlutterFragmentActivity: el pedido de permisos de Health Connect lo necesita.
class MainActivity : FlutterFragmentActivity() {
    private var sensorPasos: SensorPasos? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        sensorPasos = SensorPasos(this, flutterEngine.dartExecutor.binaryMessenger)
        // Lo usa lib/data/apps_telefono.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cuchara/apps").setMethodCallHandler { call, result ->
            when (call.method) {
                "instaladas" -> result.success((call.arguments as List<*>).filterIsInstance<String>().filter(::instalada))
                "icono" -> result.success(icono(call.arguments as String)?.let(::png))
                "abrir" -> result.success(abrir(packageManager.getLaunchIntentForPackage(call.arguments as String)))
                "abrirHealthConnect" -> result.success(abrir(Intent(ajustesHealthConnect())))
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        sensorPasos?.parar()
        sensorPasos = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        sensorPasos?.alResponderPermiso(requestCode)
    }

    private fun instalada(paquete: String): Boolean =
        try {
            packageManager.getPackageInfo(paquete, 0)
            true
        } catch (e: PackageManager.NameNotFoundException) {
            false
        }

    private fun icono(paquete: String): Drawable? =
        try {
            packageManager.getApplicationIcon(paquete)
        } catch (e: PackageManager.NameNotFoundException) {
            // Desde Android 14 Health Connect no es una app aparte: el icono es
            // el de la pantalla de ajustes que lo abre.
            if (paquete == HEALTH_CONNECT) {
                packageManager.resolveActivity(Intent(ajustesHealthConnect()), 0)?.loadIcon(packageManager)
            } else {
                null
            }
        }

    private fun png(icono: Drawable): ByteArray {
        val bitmap = Bitmap.createBitmap(LADO_ICONO, LADO_ICONO, Bitmap.Config.ARGB_8888)
        icono.setBounds(0, 0, LADO_ICONO, LADO_ICONO)
        icono.draw(Canvas(bitmap))
        return ByteArrayOutputStream().use {
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)
            it.toByteArray()
        }
    }

    /** Desde Android 14, Health Connect es parte del sistema y se abre distinto. */
    private fun ajustesHealthConnect(): String =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            "android.health.connect.action.HEALTH_HOME_SETTINGS"
        } else {
            "androidx.health.ACTION_HEALTH_CONNECT_SETTINGS"
        }

    private fun abrir(intent: Intent?): Boolean {
        if (intent == null) return false
        return try {
            startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            false
        } catch (e: SecurityException) {
            false
        }
    }

    private companion object {
        const val HEALTH_CONNECT = "com.google.android.apps.healthdata"
        const val LADO_ICONO = 144
    }
}
