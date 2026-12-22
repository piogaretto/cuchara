package uy.recetas.recetas

import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity: el pedido de permisos de Health Connect lo necesita.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Lo usa lib/data/apps_telefono.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cuchara/apps").setMethodCallHandler { call, result ->
            when (call.method) {
                "instaladas" -> result.success((call.arguments as List<*>).filterIsInstance<String>().filter(::instalada))
                "abrir" -> result.success(abrir(packageManager.getLaunchIntentForPackage(call.arguments as String)))
                "abrirHealthConnect" -> result.success(abrir(Intent(ajustesHealthConnect())))
                else -> result.notImplemented()
            }
        }
    }

    private fun instalada(paquete: String): Boolean =
        try {
            packageManager.getPackageInfo(paquete, 0)
            true
        } catch (e: PackageManager.NameNotFoundException) {
            false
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
}
