import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositorio_perfil.dart';
import '../data/repositorio_recetas.dart';
import '../logic/ajustador_receta.dart';
import '../logic/calculo_calorico.dart';
import '../logic/personalizador.dart';
import '../models/alimento.dart';
import '../models/perfil.dart';
import '../models/preferencias.dart';
import '../models/receta.dart';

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

/// Recetas personalizadas (sin lo que la persona evita), sin ajustar.
final recetasPersonalizadasProvider = FutureProvider<List<RecetaPersonalizada>>((ref) async {
  final catalogo = await ref.watch(catalogoProvider.future);
  final recetas = await ref.watch(recetasProvider.future);
  final preferencias = await ref.watch(preferenciasProvider.future);
  return [for (final r in recetas) personalizar(r, preferencias, catalogo)];
});

class ResultadoParaVos {
  const ResultadoParaVos({required this.recetas, required this.ocultas});

  /// En el orden de las comidas del día y, dentro de cada comida, de la que
  /// mejor encaja a la que menos.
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
      return porComida != 0 ? porComida : a.desvio.compareTo(b.desvio);
    });
  return ResultadoParaVos(
    recetas: recetas,
    ocultas: personalizadas.where((p) => !p.disponible).toList(),
  );
});
