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

/// Lo mismo, contando el snack como la merienda: para el anillo del día.
final lugaresHechosHoyProvider = FutureProvider<Set<TipoComida>>(
  (ref) async => {for (final t in await ref.watch(comidasHechasHoyProvider.future)) lugarDe(t)},
);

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

/// Pasa una receta guardada al diario de hoy: "La comí", en Mi día.
/// Devuelve cómo deshacerlo; null si no había nada que pasar.
/// Con [porciones] menores a las guardadas, el resto queda para otro momento.
Future<Future<void> Function()?> comerGuardada(WidgetRef ref, int i, {double? porciones}) async {
  final guardadas = await ref.read(diaProvider.future);
  if (i < 0 || i >= guardadas.length) return null;
  final entrada = guardadas[i];
  final hoy = claveFecha(ref.read(hoyProvider));
  final diario = ref.read(diarioProvider.notifier);
  final dia = ref.read(diaProvider.notifier);
  if (entrada is EntradaReceta && porciones != null && porciones < entrada.porciones) {
    final anotada = await diario.agregar(hoy, entrada.copyWith(porciones: porciones));
    final resto = entrada.copyWith(porciones: entrada.porciones - porciones);
    await dia.reemplazar(i, resto);
    return () async {
      await diario.quitarEntrada(hoy, anotada);
      await dia.reemplazarEntrada(resto, entrada);
    };
  }
  final aComer = entrada is EntradaReceta && porciones != null ? entrada.copyWith(porciones: porciones) : entrada;
  final anotada = await diario.agregar(hoy, aComer);
  await dia.quitar(i);
  return () async {
    await diario.quitarEntrada(hoy, anotada);
    await dia.insertar(i, entrada);
  };
}

/// Las comidas que arma Para vos hoy, con el snack en el lugar de la
/// merienda: cuando todas tienen una receta en el
/// diario, el día está redondo.
final comidasDelDiaProvider = FutureProvider<Set<TipoComida>>((ref) async {
  final r = await ref.watch(paraVosProvider.future);
  if (r == null) return {};
  return {for (final a in r.recetas) lugarDe(a.receta.tipoComida)};
});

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
