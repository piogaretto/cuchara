import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/logros.dart';
import '../models/dia.dart';
import '../models/diario.dart';
import '../models/receta.dart';
import 'comunidad.dart';
import 'providers.dart';

/// A qué comida pertenece cada receta, por id.
final tiposDeRecetaProvider = FutureProvider<Map<String, TipoComida>>((ref) async => {
      for (final r in await ref.watch(recetasDisponiblesProvider.future)) r.id: r.tipoComida,
    });

/// Las comidas de hoy que ya tienen una receta anotada en el diario.
final comidasHechasHoyProvider = FutureProvider<Set<TipoComida>>((ref) async {
  final diario = await ref.watch(diarioProvider.future);
  final tipos = await ref.watch(tiposDeRecetaProvider.future);
  return comidasAnotadas(diario[claveFecha(ref.watch(hoyProvider))] ?? const [], tipos);
});

class Juego {
  const Juego({required this.estadisticas, required this.puntos, required this.logrados});

  final Estadisticas estadisticas;
  final int puntos;
  final Set<String> logrados;

  Nivel get nivel => nivelDe(puntos);
}

final juegoProvider = FutureProvider<Juego>((ref) async {
  final diario = await ref.watch(diarioProvider.future);
  final tipos = await ref.watch(tiposDeRecetaProvider.future);
  final prefs = await ref.watch(preferenciasProvider.future);
  final perfil = await ref.watch(perfilProvider.future);
  final e = calcularEstadisticas(
    diario,
    ref.watch(hoyProvider),
    tipos: tipos,
    alimentosEvitados: prefs.length,
    conPresupuesto: perfil?.presupuestoMensual != null,
  );
  final logrados = {for (final l in logros) if (l.logrado(e)) l.id};
  return Juego(estadisticas: e, puntos: calcularPuntos(diario, tipos, logrados.length), logrados: logrados);
});

/// Marca una comida de hoy como hecha (anota la receta en el diario) o la
/// desmarca (saca la última receta de esa comida).
Future<void> marcarComida(WidgetRef ref, TipoComida comida, String recetaId, {required bool hecha}) async {
  final clave = claveFecha(ref.read(hoyProvider));
  final notifier = ref.read(diarioProvider.notifier);
  if (hecha) {
    await notifier.agregar(clave, EntradaReceta(recetaId: recetaId));
    return;
  }
  final tipos = await ref.read(tiposDeRecetaProvider.future);
  final entradas = (await ref.read(diarioProvider.future))[clave] ?? const [];
  final i = entradas.lastIndexWhere((e) => e is EntradaReceta && tipos[e.recetaId] == comida);
  if (i >= 0) await notifier.quitar(clave, i);
}

class LogrosVistosNotifier extends AsyncNotifier<Set<String>?> {
  @override
  Future<Set<String>?> build() => ref.read(repositorioPerfilProvider).cargarLogrosVistos();

  Future<void> marcar(Set<String> ids) async {
    final nuevos = {...?state.value, ...ids};
    state = AsyncData(nuevos);
    await ref.read(repositorioPerfilProvider).guardarLogrosVistos(nuevos);
  }
}

final logrosVistosProvider =
    AsyncNotifierProvider<LogrosVistosNotifier, Set<String>?>(LogrosVistosNotifier.new);
