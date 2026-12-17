import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/notificaciones.dart';
import '../logic/logros.dart';
import '../logic/recordatorios.dart';
import '../models/diario.dart';
import 'entrenamientos.dart';
import 'comunidad.dart';
import 'providers.dart';

/// Quién muestra las notificaciones. En las pruebas, nadie.
final notificadorProvider = Provider<Notificador>(
  (ref) =>
      defaultTargetPlatform == TargetPlatform.android && !kIsWeb ? NotificacionesAndroid() : const SinNotificaciones(),
);

/// Qué recordatorios quiere la persona.
class RecordatoriosNotifier extends AsyncNotifier<AjustesRecordatorios> {
  @override
  Future<AjustesRecordatorios> build() => ref.read(repositorioPerfilProvider).cargarRecordatorios();

  Future<void> guardar(AjustesRecordatorios a) async {
    state = AsyncData(a);
    await ref.read(repositorioPerfilProvider).guardarRecordatorios(a);
  }

  /// Prende o apaga todos. Al prender pide el permiso de Android; si no lo
  /// dan, quedan apagados y devuelve false.
  Future<bool> activar(bool activos) async {
    final actual = state.value ?? await future;
    if (activos && !await ref.read(notificadorProvider).pedirPermiso()) {
      await guardar(actual.copiar(ofrecidos: true));
      return false;
    }
    await guardar(actual.copiar(activos: activos, ofrecidos: true));
    return true;
  }

  /// La tarjeta de Para vos se cerró sin activarlos.
  Future<void> noOfrecerMas() async => guardar((state.value ?? await future).copiar(ofrecidos: true));
}

final recordatoriosProvider = AsyncNotifierProvider<RecordatoriosNotifier, AjustesRecordatorios>(
  RecordatoriosNotifier.new,
);

/// Lo comido hoy y las metas, para armar los avisos. null sin perfil.
final estadoDeHoyProvider = FutureProvider<EstadoDeHoy?>((ref) async {
  final perfil = await ref.watch(perfilProvider.future);
  final perfilHoy = await ref.watch(perfilHoyProvider.future);
  if (perfil == null || perfilHoy == null) return null;
  final fecha = ref.watch(hoyProvider);
  final hoy = claveFecha(fecha);
  final entradas = (await ref.watch(diarioProvider.future))[hoy] ?? const [];
  final recetas = await ref.watch(recetasDisponiblesProvider.future);
  final consumos = [for (final c in await ref.watch(consumosDelDiarioProvider(hoy).future)) ...c];
  return EstadoDeHoy(
    fecha: fecha,
    perfilHoy: perfilHoy,
    perfil: perfil,
    hechas: comidasAnotadas(entradas, {for (final r in recetas) r.id: r.tipoComida}),
    kcalComidas: consumos.fold(0, (s, c) => s + c.alimento.kcalPor100 * c.cantidad / 100),
    proteinaComida: consumos.fold(0, (s, c) => s + c.alimento.proteinaPor100 * c.cantidad / 100),
  );
});
