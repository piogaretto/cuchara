package uy.recetas.recetas

import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.os.Build
import android.net.Uri
import android.view.WindowManager
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

// FlutterFragmentActivity: el pedido de permisos de Health Connect lo necesita.
class MainActivity : FlutterFragmentActivity() {
    /** Lo que espera a que la persona elija el archivo. Uno solo a la vez. */
    private var respuesta: MethodChannel.Result? = null
    private var textoAGuardar: String? = null

    // Se registran al crear la actividad, antes de que arranque: así lo pide Android.
    private val elegirDonde =
        registerForActivityResult(ActivityResultContracts.CreateDocument("application/json")) { uri ->
            val texto = textoAGuardar
            textoAGuardar = null
            conArchivo(uri, alCancelar = false) {
                // "wt": si pisa un archivo más largo, que no queden restos. No
                // todas las apps de archivos lo aceptan.
                val salida = runCatching { contentResolver.openOutputStream(it, "wt") }.getOrNull()
                    ?: contentResolver.openOutputStream(it)
                salida!!.use { s -> s.write(texto!!.toByteArray()) }
                true
            }
        }

    private val elegirCual =
        registerForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
            conArchivo(uri, alCancelar = null) {
                contentResolver.openInputStream(it)!!.use { s ->
                    val datos = ByteArrayOutputStream()
                    val tramo = ByteArray(64 * 1024)
                    while (true) {
                        val n = s.read(tramo)
                        if (n < 0) break
                        datos.write(tramo, 0, n)
                        // Una copia pesa mucho menos: esto es una foto o un video.
                        if (datos.size() > MAXIMO_COPIA) break
                    }
                    if (datos.size() > MAXIMO_COPIA) "" else datos.toByteArray().toString(Charsets.UTF_8)
                }
            }
        }

    /** Lee o escribe fuera del hilo de la pantalla: el archivo puede estar en Drive. */
    private fun conArchivo(uri: Uri?, alCancelar: Any?, hacer: (Uri) -> Any) {
        val r = respuesta ?: return
        respuesta = null
        if (uri == null) {
            r.success(alCancelar)
            return
        }
        Thread {
            val hecho = runCatching { hacer(uri) }
            runOnUiThread {
                hecho.fold({ r.success(it) }, { r.error("archivo", it.message, null) })
            }
        }.start()
    }

    /** Abre el selector del sistema y deja a [result] esperando. */
    private fun elegir(result: MethodChannel.Result, abrir: () -> Unit) {
        if (respuesta != null) {
            result.error("ocupado", null, null)
            return
        }
        respuesta = result
        try {
            abrir()
        } catch (e: ActivityNotFoundException) {
            respuesta = null
            textoAGuardar = null
            result.error("sin_selector", e.message, null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        canalDeArchivos(flutterEngine)
        // Lo usan lib/data/apps_telefono.dart y lib/data/pantalla.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cuchara/apps").setMethodCallHandler { call, result ->
            when (call.method) {
                "instaladas" -> result.success((call.arguments as List<*>).filterIsInstance<String>().filter(::instalada))
                "icono" -> result.success(icono(call.arguments as String)?.let(::png))
                "abrir" -> result.success(abrir(packageManager.getLaunchIntentForPackage(call.arguments as String)))
                "abrirHealthConnect" -> result.success(abrir(Intent(ajustesHealthConnect())))
                "pantallaEncendida" -> {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    // Lo usa lib/data/archivos.dart.
    private fun canalDeArchivos(flutterEngine: FlutterEngine) =
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cuchara/archivos").setMethodCallHandler { call, result ->
            when (call.method) {
                "guardar" -> elegir(result) {
                    textoAGuardar = call.argument<String>("texto")
                    elegirDonde.launch(call.argument<String>("nombre")!!)
                }
                // Cualquier tipo: cada app de archivos le pone uno distinto a un .json.
                "abrir" -> elegir(result) { elegirCual.launch(arrayOf("*/*")) }
                else -> result.notImplemented()
            }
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
        const val MAXIMO_COPIA = 30 * 1024 * 1024
    }
}
