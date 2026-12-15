import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/comunidad.dart';
import '../models/receta.dart';
import 'providers.dart';

/// Se reemplaza en main() por la implementación con Supabase cuando la app
/// se compiló con servidor. Por defecto (y en los tests) no hay comunidad.
final repositorioComunidadProvider = Provider<RepositorioComunidad>((ref) => const ComunidadDesactivada());

final comunidadDisponibleProvider = Provider<bool>((ref) => ref.watch(repositorioComunidadProvider).disponible);

final cuentaProvider = StreamProvider<Cuenta?>((ref) => ref.watch(repositorioComunidadProvider).cambiosDeCuenta());

/// Recetas publicadas por la comunidad.
final comunidadProvider = FutureProvider.family<List<Receta>, OrdenComunidad>((ref, orden) async {
  final catalogo = await ref.watch(catalogoProvider.future);
  return ref.watch(repositorioComunidadProvider).explorar(catalogo, orden);
});

final misRecetasProvider = FutureProvider<List<Receta>>((ref) async {
  final cuenta = await ref.watch(cuentaProvider.future);
  if (cuenta == null) return const [];
  final catalogo = await ref.watch(catalogoProvider.future);
  return ref.watch(repositorioComunidadProvider).mias(catalogo);
});

final pendientesProvider = FutureProvider<List<Receta>>((ref) async {
  final cuenta = await ref.watch(cuentaProvider.future);
  if (cuenta == null || !cuenta.esModerador) return const [];
  final catalogo = await ref.watch(catalogoProvider.future);
  return ref.watch(repositorioComunidadProvider).pendientes(catalogo);
});

/// Recetas de la comunidad que la persona guardó. Se suman a Para vos.
final guardadasProvider = FutureProvider<List<Receta>>((ref) async {
  final cuenta = await ref.watch(cuentaProvider.future);
  if (cuenta == null) return const [];
  ref.watch(interaccionesProvider.select((i) => i.value?.guardadas.length));
  final catalogo = await ref.watch(catalogoProvider.future);
  return ref.watch(repositorioComunidadProvider).guardadas(catalogo);
});

/// Lo mismo que [guardadasProvider] pero sin fallar nunca: si no hay
/// conexión, Para vos sigue andando con las oficiales.
final guardadasSegurasProvider = FutureProvider<List<Receta>>((ref) async {
  try {
    return await ref.watch(guardadasProvider.future);
  } catch (_) {
    return const [];
  }
});

class Interacciones {
  const Interacciones({this.meGusta = const {}, this.guardadas = const {}, this.ajusteMeGusta = const {}});

  final Set<String> meGusta;
  final Set<String> guardadas;

  /// Diferencia entre el contador que vino del servidor y lo que la persona
  /// tocó desde entonces, para mostrarlo al instante.
  final Map<String, int> ajusteMeGusta;

  int meGustaDe(Receta r) => r.meGusta + (ajusteMeGusta[r.id] ?? 0);
}

/// Me gusta y guardadas de la persona. Se actualiza al instante y, si el
/// servidor falla, vuelve atrás.
class InteraccionesNotifier extends AsyncNotifier<Interacciones> {
  @override
  Future<Interacciones> build() async {
    final cuenta = await ref.watch(cuentaProvider.future);
    if (cuenta == null) return const Interacciones();
    final repo = ref.read(repositorioComunidadProvider);
    final (meGusta, guardadas) = await (repo.idsMeGusta(), repo.idsGuardadas()).wait;
    return Interacciones(meGusta: meGusta, guardadas: guardadas);
  }

  Future<void> alternarMeGusta(String id) async {
    // Si recién entró, esperar a saber qué tenía marcado antes de tocar nada.
    final antes = await future;
    final valor = !antes.meGusta.contains(id);
    state = AsyncData(Interacciones(
      meGusta: valor ? {...antes.meGusta, id} : ({...antes.meGusta}..remove(id)),
      guardadas: antes.guardadas,
      ajusteMeGusta: {...antes.ajusteMeGusta, id: (antes.ajusteMeGusta[id] ?? 0) + (valor ? 1 : -1)},
    ));
    try {
      await ref.read(repositorioComunidadProvider).ponerMeGusta(id, valor);
    } catch (_) {
      state = AsyncData(antes);
      rethrow;
    }
  }

  Future<void> alternarGuardada(String id) async {
    final antes = await future;
    final valor = !antes.guardadas.contains(id);
    state = AsyncData(Interacciones(
      meGusta: antes.meGusta,
      guardadas: valor ? {...antes.guardadas, id} : ({...antes.guardadas}..remove(id)),
      ajusteMeGusta: antes.ajusteMeGusta,
    ));
    try {
      await ref.read(repositorioComunidadProvider).ponerGuardada(id, valor);
    } catch (_) {
      state = AsyncData(antes);
      rethrow;
    }
  }
}

final interaccionesProvider =
    AsyncNotifierProvider<InteraccionesNotifier, Interacciones>(InteraccionesNotifier.new);

/// Después de crear, editar, borrar o moderar una receta.
void refrescarComunidad(WidgetRef ref) {
  ref.invalidate(comunidadProvider);
  ref.invalidate(misRecetasProvider);
  ref.invalidate(pendientesProvider);
  ref.invalidate(guardadasProvider);
}
