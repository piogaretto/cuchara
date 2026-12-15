import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositorio_perfil.dart';
import '../data/repositorio_recetas.dart';
import '../logic/ajustador_receta.dart';
import '../logic/calculo_calorico.dart';
import '../models/perfil.dart';
import '../models/receta.dart';

final repositorioRecetasProvider =
    Provider<RepositorioRecetas>((ref) => RepositorioRecetasAsset());

final repositorioPerfilProvider =
    Provider<RepositorioPerfil>((ref) => RepositorioPerfil());

final recetasProvider = FutureProvider<List<Receta>>(
  (ref) => ref.watch(repositorioRecetasProvider).todas(),
);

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

/// Recetas adaptadas al perfil, en el orden de las comidas del día y, dentro
/// de cada comida, de la que mejor encaja a la que menos.
/// Vacío si todavía no hay perfil cargado.
final recetasParaVosProvider = FutureProvider<List<RecetaAjustada>>((ref) async {
  final perfil = await ref.watch(perfilProvider.future);
  if (perfil == null) return [];
  final recetas = await ref.watch(recetasProvider.future);
  final ajustadas = [
    for (final r in recetas) ajustarReceta(r, metaPorComida(perfil, r.tipoComida)),
  ]..sort((a, b) {
      final porComida =
          a.receta.tipoComida.index.compareTo(b.receta.tipoComida.index);
      return porComida != 0 ? porComida : a.desvio.compareTo(b.desvio);
    });
  return ajustadas;
});
