package uy.recetas.recetas

import android.app.Activity
import com.samsung.android.sdk.health.data.HealthDataService
import com.samsung.android.sdk.health.data.error.HealthDataException
import com.samsung.android.sdk.health.data.error.ResolvablePlatformException
import com.samsung.android.sdk.health.data.permission.AccessType
import com.samsung.android.sdk.health.data.permission.Permission
import com.samsung.android.sdk.health.data.request.DataType
import com.samsung.android.sdk.health.data.request.DataTypes
import com.samsung.android.sdk.health.data.request.LocalTimeFilter
import com.samsung.android.sdk.health.data.request.LocalTimeGroup
import com.samsung.android.sdk.health.data.request.LocalTimeGroupUnit
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.time.Instant
import java.time.LocalDateTime
import java.time.ZoneId
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

/** Las kcal activas del día directo de Samsung Health. Lo usa lib/data/salud_samsung.dart. */
fun conectarSamsung(activity: Activity, messenger: BinaryMessenger) {
    val salud = SaludSamsung(activity)
    MethodChannel(messenger, "cuchara/samsung").setMethodCallHandler(salud::atender)
}

private class SaludSamsung(private val activity: Activity) {
    private val alcance = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val permisos = setOf(Permission.of(DataTypes.ACTIVITY_SUMMARY, AccessType.READ))
    private val datos by lazy { HealthDataService.getStore(activity.applicationContext) }

    fun atender(call: MethodCall, result: MethodChannel.Result) {
        alcance.launch {
            try {
                when (call.method) {
                    "permiso" -> result.success(datos.getGrantedPermissions(permisos).containsAll(permisos))
                    "pedirPermiso" -> result.success(datos.requestPermissions(permisos, activity).containsAll(permisos))
                    "activas" -> result.success(activas(hora(call, "desde"), hora(call, "hasta")))
                    else -> result.notImplemented()
                }
            } catch (e: HealthDataException) {
                // Falta instalarla, actualizarla o aceptar sus términos: Samsung
                // muestra cómo seguir, solo si la persona lo está pidiendo.
                if (call.method == "pedirPermiso" && e is ResolvablePlatformException && e.hasResolution) {
                    e.resolve(activity)
                }
                result.error("${e.errorCode}", e.errorMessage, null)
            } catch (e: Exception) {
                result.error("otro", e.toString(), null)
            }
        }
    }

    /** Por hora, para poder separar lo que cae en un entrenamiento de otra app. */
    private suspend fun activas(desde: LocalDateTime, hasta: LocalDateTime): List<Map<String, Any>> {
        val pedido =
            DataType.ActivitySummaryType.TOTAL_ACTIVE_CALORIES_BURNED.requestBuilder
                .setLocalTimeFilterWithGroup(
                    LocalTimeFilter.of(desde, hasta),
                    LocalTimeGroup.of(LocalTimeGroupUnit.HOURLY, 1),
                ).build()
        return datos.aggregateData(pedido).dataList.mapNotNull { d ->
            d.value?.let { kcal ->
                mapOf(
                    "inicio" to d.startTime.toEpochMilli(),
                    "fin" to d.endTime.toEpochMilli(),
                    "kcal" to kcal.toDouble(),
                )
            }
        }
    }

    private fun hora(call: MethodCall, nombre: String): LocalDateTime =
        LocalDateTime.ofInstant(Instant.ofEpochMilli(call.argument<Number>(nombre)!!.toLong()), ZoneId.systemDefault())
}
