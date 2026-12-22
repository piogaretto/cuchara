import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/health_connect.dart';
import '../data/salud_samsung.dart';
import '../logic/entrenamientos.dart';
import '../models/diario.dart';
import '../models/perfil.dart';
import 'providers.dart';
import '../l10n/traducir.dart';

/// De dónde salen los entrenamientos. En las pruebas, uno de mentira.
final fuenteEntrenamientosProvider = Provider<FuenteEntrenamientos>(
  (ref) => defaultTargetPlatform == TargetPlatform.android && !kIsWeb
      ? HealthConnectReal()
      : const SinHealthConnect(),
);

/// Samsung Health sin pasar por Health Connect. En las pruebas, uno de mentira.
final saludSamsungProvider = Provider<SaludSamsung>(
  (ref) => defaultTargetPlatform == TargetPlatform.android && !kIsWeb ? const SaludSamsungReal() : const SinSamsung(),
);

final estadoSamsungProvider = FutureProvider<EstadoSamsung>((ref) => ref.watch(saludSamsungProvider).estado());

/// Cómo está Health Connect en el teléfono. Se vuelve a mirar al volver a
/// la app (la persona puede haber sacado el permiso desde los ajustes).
final estadoHealthConnectProvider = FutureProvider<EstadoHealthConnect>(
  (ref) => ref.watch(fuenteEntrenamientosProvider).estado(),
);

/// Si la persona eligió sumar sus entrenamientos de Health Connect.
class HealthConnectActivoNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() => ref.read(repositorioPerfilProvider).cargarHealthConnect();

  Future<void> poner(bool activo) async {
    state = AsyncData(activo);
    await ref.read(repositorioPerfilProvider).guardarHealthConnect(activo);
  }
}

final healthConnectActivoProvider =
    AsyncNotifierProvider<HealthConnectActivoNotifier, bool>(HealthConnectActivoNotifier.new);

/// La hora. Se reemplaza en las pruebas.
final relojProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Los entrenamientos y las calorías quemadas de un día (`aaaa-mm-dd`) según Health Connect. null si
/// no está activado, no hay permiso o no se pudo leer: entonces vale el
/// gasto extra que la persona puso a mano.
final entrenamientosProvider = FutureProvider.family<ResumenEntrenamientos?, String>((ref, fecha) async {
  if (!await ref.watch(healthConnectActivoProvider.future)) return null;
  if (await ref.watch(estadoHealthConnectProvider.future) != EstadoHealthConnect.conPermiso) return null;
  final perfil = await ref.watch(perfilProvider.future);
  if (perfil == null) return null;
  return _leerDia(
    ref.watch(fuenteEntrenamientosProvider),
    ref.watch(saludSamsungProvider),
    await ref.watch(estadoSamsungProvider.future),
    perfil,
    fecha,
    ref.watch(relojProvider)(),
  );
});

Future<ResumenEntrenamientos?> _leerDia(FuenteEntrenamientos fuente, SaludSamsung samsung,
    EstadoSamsung estadoSamsung, Perfil perfil, String fecha, DateTime ahora) async {
  final dia = fechaDeClave(fecha);
  final manana = DateTime(dia.year, dia.month, dia.day + 1);
  try {
    final leido = await fuente.leer(dia, manana);
    final hasta = ahora.isBefore(manana) ? ahora : manana;
    var deSamsung = const <RegistroCalorias>[];
    if (estadoSamsung == EstadoSamsung.conPermiso) {
      try {
        deSamsung = await samsung.leer(dia, hasta);
      } catch (e) {
        // Queda lo de Health Connect.
        debugPrint('Samsung Health: $e');
      }
    }
    return contarEntrenamientos(
      leido.sesiones,
      leido.activas,
      totales: leido.totales,
      resumen: deSamsung,
      reposoPorHora: perfil.reposoPorHora,
      yaContado: perfil.movimientoIncluido,
      hasta: hasta,
    );
  } catch (e) {
    debugPrint('Health Connect: $e'.tr);
    return null;
  }
}

/// El perfil de un día: con Health Connect, el gasto extra es lo que se
/// quemó de más ese día; sin él, el promedio que se puso a mano.
final perfilDelDiaProvider = FutureProvider.family<Perfil?, String>((ref, fecha) async {
  final perfil = await ref.watch(perfilProvider.future);
  if (perfil == null) return null;
  final entrenado = await ref.watch(entrenamientosProvider(fecha).future);
  return entrenado == null ? perfil : perfil.conGastoExtra(entrenado.extra);
});

/// El perfil de hoy (ver [perfilDelDiaProvider]).
final perfilHoyProvider = FutureProvider<Perfil?>(
  (ref) => ref.watch(perfilDelDiaProvider(claveFecha(ref.watch(hoyProvider))).future),
);

/// Mira si hoy hay calorías nuevas en Health Connect, que no avisa: hay que
/// preguntar. Solo si cambió algo se rehacen la meta y las recetas.
Future<void> revisarHoy(WidgetRef ref) async {
  if (ref.read(healthConnectActivoProvider).value != true) return;
  if (ref.read(estadoHealthConnectProvider).value != EstadoHealthConnect.conPermiso) return;
  final perfil = ref.read(perfilProvider).value;
  final fecha = claveFecha(ref.read(hoyProvider));
  final deHoy = entrenamientosProvider(fecha);
  if (perfil == null || ref.read(deHoy).isLoading) return;
  final nuevo = await _leerDia(
    ref.read(fuenteEntrenamientosProvider),
    ref.read(saludSamsungProvider),
    ref.read(estadoSamsungProvider).value ?? EstadoSamsung.noDisponible,
    perfil,
    fecha,
    ref.read(relojProvider)(),
  );
  if (nuevo == null || !ref.context.mounted) return;
  if (nuevo.cambioDesde(ref.read(deHoy).value)) ref.invalidate(deHoy);
}

/// Vuelve a leer Health Connect (al volver a la app o al tocar Actualizar).
/// Sin Health Connect activado no hay nada que releer.
void refrescarEntrenamientos(WidgetRef ref) {
  ref.invalidate(estadoHealthConnectProvider);
  ref.invalidate(estadoSamsungProvider);
  if (ref.read(healthConnectActivoProvider).value != true) return;
  ref.invalidate(entrenamientosProvider);
}
