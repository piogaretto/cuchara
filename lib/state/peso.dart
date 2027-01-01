import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/health_connect.dart';
import '../logic/gasto_real.dart';
import '../logic/peso.dart';
import '../models/diario.dart';
import '../models/perfil.dart';
import '../models/peso.dart';
import 'entrenamientos.dart';
import 'gasto_real.dart';
import 'providers.dart';
import '../l10n/traducir.dart';

/// Las pesadas que la persona anotó en Cuchara.
class PesosManualesNotifier extends AsyncNotifier<List<RegistroPeso>> {
  @override
  Future<List<RegistroPeso>> build() => ref.read(repositorioPerfilProvider).cargarPesos();

  /// Anota [kg] en [fecha]; si ese día ya había una, la reemplaza.
  Future<void> anotar(DateTime fecha, double kg) async {
    final dia = soloFecha(fecha);
    final nuevos = [
      for (final r in state.value ?? const <RegistroPeso>[])
        if (r.fecha != dia) r,
      RegistroPeso(fecha: dia, kg: (kg * 10).round() / 10),
    ]..sort((a, b) => a.fecha.compareTo(b.fecha));
    state = AsyncData(nuevos);
    await ref.read(repositorioPerfilProvider).guardarPesos(nuevos);
  }

  Future<void> borrar(DateTime fecha) async {
    final nuevos = [for (final r in state.value ?? const <RegistroPeso>[]) if (r.fecha != soloFecha(fecha)) r];
    state = AsyncData(nuevos);
    await ref.read(repositorioPerfilProvider).guardarPesos(nuevos);
  }
}

final pesosManualesProvider =
    AsyncNotifierProvider<PesosManualesNotifier, List<RegistroPeso>>(PesosManualesNotifier.new);

/// Si la meta se corrige sola y si se trae el peso de Health Connect.
class AjustePesoNotifier extends AsyncNotifier<AjustePeso> {
  @override
  Future<AjustePeso> build() => ref.read(repositorioPerfilProvider).cargarAjustePeso();

  Future<void> poner(AjustePeso a) async {
    state = AsyncData(a);
    await ref.read(repositorioPerfilProvider).guardarAjustePeso(a);
  }
}

final ajustePesoProvider = AsyncNotifierProvider<AjustePesoNotifier, AjustePeso>(AjustePesoNotifier.new);

/// Si se puede leer el peso de Health Connect ahora (activado y con permiso).
final pesoHealthConnectListoProvider = FutureProvider<bool>((ref) async {
  if (!(await ref.watch(ajustePesoProvider.future)).healthConnect) return false;
  final estado = await ref.watch(estadoHealthConnectProvider.future);
  if (estado == EstadoHealthConnect.noDisponible || estado == EstadoHealthConnect.hayQueInstalar) return false;
  return ref.watch(fuenteEntrenamientosProvider).permisoPeso();
});

/// Las pesadas del último año en Health Connect. Se vuelven a leer al volver
/// a la app (ver [refrescarEntrenamientos], que invalida el estado).
final pesosHealthConnectProvider = FutureProvider<List<RegistroPeso>>((ref) async {
  if (!await ref.watch(pesoHealthConnectListoProvider.future)) return const [];
  final hoy = ref.watch(hoyProvider);
  try {
    return await ref.watch(fuenteEntrenamientosProvider).leerPesos(
          DateTime(hoy.year - 1, hoy.month, hoy.day),
          DateTime(hoy.year, hoy.month, hoy.day + 1),
        );
  } catch (e) {
    debugPrint('Health Connect: $e'.tr);
    return const [];
  }
});

/// Todas las pesadas, una por día, de la más vieja a la más nueva.
final pesosProvider = FutureProvider<List<RegistroPeso>>((ref) async => unaPorDia(
      await ref.watch(pesosManualesProvider.future),
      await ref.watch(pesosHealthConnectProvider.future),
    ));

/// Cómo viene el peso, para mostrar.
class ResumenPeso {
  const ResumenPeso({required this.pesadas, required this.tendencia, this.ritmo, this.buscado});

  final List<RegistroPeso> pesadas;
  final List<(DateTime, double)> tendencia;

  /// kg por semana en las últimas tres semanas; null si faltan pesadas.
  final double? ritmo;

  /// kg por semana que se buscan para el objetivo; null sin perfil.
  final double? buscado;

  double get actual => tendencia.last.$2;
  RegistroPeso get ultima => pesadas.last;
}

final resumenPesoProvider = FutureProvider<ResumenPeso?>((ref) async {
  final pesadas = await ref.watch(pesosProvider.future);
  if (pesadas.isEmpty) return null;
  final perfil = await ref.watch(perfilProvider.future);
  final t = tendencia(pesadas);
  return ResumenPeso(
    pesadas: pesadas,
    tendencia: t,
    ritmo: ritmoSemanal(pesadas, ref.watch(hoyProvider)),
    // En el embarazo, la lactancia y al crecer el peso cambia por otras razones.
    buscado: perfil == null || perfil.sinBalanza ? null : ritmoBuscado(perfil.objetivo, t.last.$2, perfil.ritmo),
  );
});

/// Lleva al perfil lo que dice la balanza: el peso (la tendencia, que no
/// salta con el agua del día) y, una vez por semana, la corrección de la
/// meta: con el gasto real si se anota lo que se come y, si no, según el
/// ritmo al que se baja o sube. Se llama al abrir la app, al
/// volver a ella y al anotar un peso.
Future<void> revisarPeso(WidgetRef ref) async {
  try {
    final perfil = await ref.read(perfilProvider.future);
    if (perfil == null) return;
    final pesadas = await ref.read(pesosProvider.future);
    final ajuste = await ref.read(ajustePesoProvider.future);
    final hoy = ref.read(hoyProvider);

    var nuevo = perfil;
    if (pesadas.isNotEmpty) {
      final actual = (tendencia(pesadas).last.$2 * 10).round() / 10;
      if (perfil.pesoKg == null || (perfil.pesoKg! - actual).abs() >= 0.05) nuevo = nuevo.conPeso(pesoKg: actual);
    }
    if (!ajuste.activo || perfil.menor) {
      if (nuevo.ajusteKcal != 0) nuevo = nuevo.conPeso(ajusteKcal: 0);
      if (ajuste.aviso != 0) await ref.read(ajustePesoProvider.notifier).poner(ajuste.copiar(aviso: 0));
    } else if (!perfil.gestante) {
      final revisado = ajuste.revisado == null ? null : fechaDeClave(ajuste.revisado!);
      final toca = revisado == null || soloFecha(hoy).difference(revisado).inDays >= 7;
      final ritmo = ritmoSemanal(pesadas, hoy);
      if (toca && ritmo != null) {
        final gasto = (await ref.read(gastoRealProvider.future))?.kcal;
        nuevo = nuevo.conPeso(
          ajusteKcal: gasto == null
              ? nuevoAjuste(perfil: nuevo, ritmo: ritmo, pesoKg: nuevo.pesoKg!)
              : ajusteConGasto(
                  perfil: nuevo,
                  gasto: gasto,
                  gastoExtra: await _gastoExtraPromedio(ref, perfil, hoy),
                  pesoKg: nuevo.pesoKg!,
                ),
        );
        await ref.read(ajustePesoProvider.notifier).poner(ajuste.copiar(
              revisado: claveFecha(hoy),
              aviso: ajuste.aviso + nuevo.ajusteKcal - perfil.ajusteKcal,
            ));
      }
    }
    if (nuevo.pesoKg != perfil.pesoKg || nuevo.ajusteKcal != perfil.ajusteKcal) {
      await ref.read(perfilProvider.notifier).guardar(nuevo);
    }
  } catch (e) {
    debugPrint('Peso: $e');
  }
}

/// Lo entrenado por día en las tres semanas que mira el gasto real. Sin
/// Health Connect es siempre el del perfil.
Future<double> _gastoExtraPromedio(WidgetRef ref, Perfil perfil, DateTime hoy) async {
  if (!await ref.read(healthConnectActivoProvider.future)) return perfil.gastoExtra;
  final dias = await Future.wait([
    for (var i = 1; i <= ventanaRitmo; i++)
      ref.read(perfilDelDiaProvider(claveFecha(DateTime(hoy.year, hoy.month, hoy.day - i))).future),
  ]);
  return dias.fold<double>(0, (s, p) => s + (p ?? perfil).gastoExtra) / dias.length;
}
