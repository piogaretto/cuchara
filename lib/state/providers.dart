import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositorio_perfil.dart';
import '../data/repositorio_recetas.dart';
import '../logic/ajustador_receta.dart';
import '../logic/analisis_dia.dart';
import '../logic/calculo_calorico.dart';
import '../logic/personalizador.dart';
import '../logic/presupuesto.dart';
import '../models/alimento.dart';
import '../models/dia.dart';
import '../models/perfil.dart';
import '../models/preferencias.dart';
import '../models/receta.dart';
import 'comunidad.dart';

final repositorioRecetasProvider =
    Provider<RepositorioRecetas>((ref) => RepositorioRecetasAsset());

final repositorioPerfilProvider =
    Provider<RepositorioPerfil>((ref) => RepositorioPerfil());

final catalogoProvider = FutureProvider<Catalogo>(
  (ref) => ref.watch(repositorioRecetasProvider).catalogo(),
);

final recetasProvider = FutureProvider<List<Receta>>((ref) async {
  final catalogo = await ref.watch(catalogoProvider.future);
  return ref.watch(repositorioRecetasProvider).todas(catalogo);
});

class PerfilNotifier extends AsyncNotifier<Perfil?> {
  @override
  Future<Perfil?> build() => ref.read(repositorioPerfilProvider).cargar();

  Future<void> guardar(Perfil perfil) async {
    await ref.read(repositorioPerfilProvider).guardar(perfil);
    state = AsyncData(perfil);
  }
}

final perfilProvider =
    AsyncNotifierProvider<PerfilNotifier, Perfil?>(PerfilNotifier.new);

/// Si ya se cerró la explicación que aparece arriba de Para vos.
class GuiaParaVosNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() => ref.read(repositorioPerfilProvider).cargarGuiaVista();

  Future<void> cerrar() async {
    state = const AsyncData(true);
    await ref.read(repositorioPerfilProvider).guardarGuiaVista();
  }
}

final guiaParaVosVistaProvider =
    AsyncNotifierProvider<GuiaParaVosNotifier, bool>(GuiaParaVosNotifier.new);

/// Alimentos que la persona no quiere comer y qué hacer con cada uno.
class PreferenciasNotifier extends AsyncNotifier<Preferencias> {
  @override
  Future<Preferencias> build() => ref.read(repositorioPerfilProvider).cargarPreferencias();

  Future<void> poner(String alimentoId, PreferenciaAlimento pref) =>
      _guardar({...?state.value, alimentoId: pref});

  Future<void> quitar(String alimentoId) =>
      _guardar({...?state.value}..remove(alimentoId));

  Future<void> _guardar(Preferencias nuevas) async {
    state = AsyncData(nuevas);
    await ref.read(repositorioPerfilProvider).guardarPreferencias(nuevas);
  }
}

final preferenciasProvider =
    AsyncNotifierProvider<PreferenciasNotifier, Preferencias>(PreferenciasNotifier.new);

/// Recetas personalizadas (sin lo que la persona evita y, si cargó un
/// presupuesto, con lo caro cambiado por algo más barato), sin ajustar:
/// las oficiales más las guardadas de la comunidad.
final recetasPersonalizadasProvider = FutureProvider<List<RecetaPersonalizada>>((ref) async {
  final catalogo = await ref.watch(catalogoProvider.future);
  final recetas = [
    ...await ref.watch(recetasProvider.future),
    // Las de la comunidad que la persona guardó también se adaptan a ella.
    ...await ref.watch(guardadasSegurasProvider.future),
  ];
  final preferencias = await ref.watch(preferenciasProvider.future);
  final perfil = await ref.watch(perfilProvider.future);
  return [
    for (final r in recetas)
      personalizar(r, preferencias, catalogo, presupuesto: presupuestoPorComida(perfil, r.tipoComida)),
  ];
});

class ResultadoParaVos {
  const ResultadoParaVos({required this.recetas, required this.ocultas});

  /// En el orden de las comidas del día y, dentro de cada comida, primero
  /// las que entran en el presupuesto y después de la que mejor encaja en
  /// las calorías a la que menos.
  final List<RecetaAjustada> recetas;

  /// Recetas que necesitan algo que la persona evita.
  final List<RecetaPersonalizada> ocultas;
}

/// null si todavía no hay perfil cargado.
final paraVosProvider = FutureProvider<ResultadoParaVos?>((ref) async {
  final perfil = await ref.watch(perfilProvider.future);
  if (perfil == null) return null;
  final personalizadas = await ref.watch(recetasPersonalizadasProvider.future);
  final recetas = [
    for (final p in personalizadas.where((p) => p.disponible))
      ajustarReceta(
        p.receta,
        metaPorComida(perfil, p.receta.tipoComida),
        personalizacion: p,
      ),
  ]..sort((a, b) {
      final porComida = a.receta.tipoComida.index.compareTo(b.receta.tipoComida.index);
      if (porComida != 0) return porComida;
      if (a.excedePresupuesto != b.excedePresupuesto) return a.excedePresupuesto ? 1 : -1;
      return a.desvio.compareTo(b.desvio);
    });
  return ResultadoParaVos(
    recetas: recetas,
    ocultas: personalizadas.where((p) => !p.disponible).toList(),
  );
});

/// Lo que la persona come hoy, en el orden en que lo cargó.
class DiaNotifier extends AsyncNotifier<List<EntradaDia>> {
  @override
  Future<List<EntradaDia>> build() => ref.read(repositorioPerfilProvider).cargarDia();

  Future<void> agregar(EntradaDia e) => _guardar([...?state.value, e]);

  Future<void> reemplazar(int i, EntradaDia e) => _guardar([...?state.value]..[i] = e);

  Future<void> quitar(int i) => _guardar([...?state.value]..removeAt(i));

  Future<void> vaciar() => _guardar([]);

  Future<void> _guardar(List<EntradaDia> nuevo) async {
    state = AsyncData(nuevo);
    await ref.read(repositorioPerfilProvider).guardarDia(nuevo);
  }
}

final diaProvider = AsyncNotifierProvider<DiaNotifier, List<EntradaDia>>(DiaNotifier.new);

/// Cada entrada del día resuelta a alimentos y cantidades.
final consumosDelDiaProvider = FutureProvider<List<List<Consumo>>>((ref) async {
  final dia = await ref.watch(diaProvider.future);
  final catalogo = await ref.watch(catalogoProvider.future);
  final recetas = await ref.watch(recetasProvider.future);
  final preferencias = await ref.watch(preferenciasProvider.future);
  final perfil = await ref.watch(perfilProvider.future);
  final porId = {for (final r in recetas) r.id: r};
  return [
    for (final e in dia)
      consumosDe(e, recetas: porId, catalogo: catalogo, preferencias: preferencias, perfil: perfil),
  ];
});

/// Nutrientes del día contra lo que el cuerpo necesita. null si faltan datos
/// del cuerpo en el perfil.
final analisisDiaProvider = FutureProvider<List<ResultadoNutriente>?>((ref) async {
  final perfil = await ref.watch(perfilProvider.future);
  if (perfil == null || !perfil.tieneDatosCorporales) return null;
  final consumos = await ref.watch(consumosDelDiaProvider.future);
  return analizarDia([for (final c in consumos) ...c], perfil);
});
