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
final comunidadProvider = FutureProvider<List<Receta>>((ref) async {
  final catalogo = await ref.watch(catalogoProvider.future);
  return ref.watch(repositorioComunidadProvider).explorar(catalogo);
});

/// Estrellas de todas las recetas, tal cual las tiene el servidor. Si falla
/// (sin conexión), quedan vacías: Explorar sigue andando.
final puntajesServidorProvider = FutureProvider<Map<String, Puntaje>>((ref) async {
  try {
    return await ref.watch(repositorioComunidadProvider).puntajes();
  } catch (_) {
    return const {};
  }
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
/// Las recetas propias (privadas, en revisión o publicadas), o ninguna si no
/// hay conexión: no tienen que tirar abajo Para vos ni Mi día.
final misRecetasSegurasProvider = FutureProvider<List<Receta>>((ref) async {
  try {
    return await ref.watch(misRecetasProvider.future);
  } catch (_) {
    return const [];
  }
});

/// Todo lo que la persona puede cocinar y anotar: las oficiales, las suyas y
/// las que guardó de la comunidad (sin repetir).
final recetasDisponiblesProvider = FutureProvider<List<Receta>>((ref) async {
  final vistas = <String>{};
  return [
    for (final r in [
      ...await ref.watch(recetasProvider.future),
      ...await ref.watch(misRecetasSegurasProvider.future),
      ...await ref.watch(guardadasSegurasProvider.future),
    ])
      if (vistas.add(r.id)) r,
  ];
});

final guardadasSegurasProvider = FutureProvider<List<Receta>>((ref) async {
  try {
    return await ref.watch(guardadasProvider.future);
  } catch (_) {
    return const [];
  }
});

class Interacciones {
  const Interacciones({this.guardadas = const {}, this.estrellas = const {}, this.ajustes = const {}});

  final Set<String> guardadas;

  /// Lo que calificó la persona, por [Receta.ref].
  final Map<String, int> estrellas;

  /// Cambios a los puntajes del servidor desde la última vez que se bajaron,
  /// para que la calificación se vea al instante.
  final Map<String, Puntaje> ajustes;

  Interacciones copiar({Set<String>? guardadas, Map<String, int>? estrellas, Map<String, Puntaje>? ajustes}) =>
      Interacciones(
        guardadas: guardadas ?? this.guardadas,
        estrellas: estrellas ?? this.estrellas,
        ajustes: ajustes ?? this.ajustes,
      );
}

/// Guardadas y estrellas de la persona. Se actualizan al instante y, si el
/// servidor falla, vuelven atrás.
class InteraccionesNotifier extends AsyncNotifier<Interacciones> {
  @override
  Future<Interacciones> build() async {
    final cuenta = await ref.watch(cuentaProvider.future);
    if (cuenta == null) return const Interacciones();
    final repo = ref.read(repositorioComunidadProvider);
    final (guardadas, estrellas) = await (repo.idsGuardadas(), repo.misEstrellas()).wait;
    return Interacciones(guardadas: guardadas, estrellas: estrellas);
  }

  /// [estrellas] de 1 a 5; tocar la misma que ya estaba la saca.
  Future<void> calificar(String recetaRef, int estrellas) async {
    // Si recién entró, esperar a saber qué tenía calificado antes de tocar nada.
    final antes = await future;
    final previa = antes.estrellas[recetaRef];
    final nueva = previa == estrellas ? null : estrellas;
    final ajuste = antes.ajustes[recetaRef] ?? Puntaje.nada;
    final sinPrevia = previa == null ? ajuste : ajuste.mas(-previa, votos: -1);
    state = AsyncData(antes.copiar(
      estrellas: nueva == null ? ({...antes.estrellas}..remove(recetaRef)) : {...antes.estrellas, recetaRef: nueva},
      ajustes: {...antes.ajustes, recetaRef: nueva == null ? sinPrevia : sinPrevia.mas(nueva)},
    ));
    try {
      await ref.read(repositorioComunidadProvider).calificar(recetaRef, nueva);
    } catch (_) {
      state = AsyncData(antes);
      rethrow;
    }
  }

  Future<void> alternarGuardada(String id) async {
    final antes = await future;
    final valor = !antes.guardadas.contains(id);
    state = AsyncData(antes.copiar(
      guardadas: valor ? {...antes.guardadas, id} : ({...antes.guardadas}..remove(id)),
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

/// Puntaje de cada receta: el del servidor más lo que la persona tocó.
final puntajesProvider = Provider<Map<String, Puntaje>>((ref) {
  final servidor = ref.watch(puntajesServidorProvider).value ?? const {};
  final ajustes = ref.watch(interaccionesProvider).value?.ajustes ?? const {};
  if (ajustes.isEmpty) return servidor;
  return {
    ...servidor,
    for (final e in ajustes.entries)
      e.key: (servidor[e.key] ?? Puntaje.nada).mas(e.value.suma, votos: e.value.cantidad),
  };
});

/// Después de crear, editar, borrar o moderar una receta.
void refrescarComunidad(WidgetRef ref) {
  ref.invalidate(comunidadProvider);
  ref.invalidate(puntajesServidorProvider);
  ref.invalidate(interaccionesProvider); // sus ajustes ya vienen en los puntajes nuevos
  ref.invalidate(misRecetasProvider);
  ref.invalidate(pendientesProvider);
  ref.invalidate(guardadasProvider);
}
