package uy.recetas.recetas

import android.app.Activity
import io.flutter.plugin.common.BinaryMessenger

/**
 * Sin el SDK de Samsung Health (ver android/app/build.gradle.kts) no hay canal,
 * y lib/data/salud_samsung.dart entiende que no se puede leer directo.
 */
@Suppress("UNUSED_PARAMETER")
fun conectarSamsung(activity: Activity, messenger: BinaryMessenger) = Unit
