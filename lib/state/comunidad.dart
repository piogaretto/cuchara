import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/comunidad.dart';
import '../data/repositorio_perfil.dart';
import '../models/alimento.dart';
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

/// Recetas de la comunidad que también quedan copiadas en el teléfono.
class RecetasConCopia {
  const RecetasConCopia(this.recetas, {this.sinConexion = false, this.hayCopia = true});

  final List<Receta> recetas;

  /// No se pudo hablar con el servidor: [recetas] es la última copia.
  final bool sinConexion;

  /// false si todavía no se habían bajado nunca: no es que no tenga recetas.
  final bool hayCopia;
}

/// Las dos listas que se copian (ver `RepositorioPerfil.cargarCopiaRecetas`).
const _mias = 'mias';
const _guardadas = 'guardadas';

/// Primero la copia del teléfono, para no esperar a la red, y después lo que
/// diga el servidor, que pasa a ser la copia nueva. Nunca falla.
///
/// Sin sesión muestra la copia, si hay: es la de un respaldo recuperado (al
/// cerrar sesión se borra, ver [borrarCopias]).
Stream<RecetasConCopia> _conCopia(
  Ref ref,
  String lista,
  Future<List<Receta>> Function(RepositorioComunidad repo, Catalogo catalogo) bajar,
) async* {
  // Al entrar o salir se arma de nuevo. No se espera: pide el nombre al servidor.
  ref.watch(cuentaProvider.future).ignore();
  final repo = ref.watch(repositorioComunidadProvider);
  final perfil = ref.watch(repositorioPerfilProvider);
  final catalogo = await ref.watch(catalogoProvider.future);
  final usuario = repo.usuarioId;

  CopiaRecetas? copia;
  try {
    copia = await perfil.cargarCopiaRecetas(lista);
  } catch (_) {
    // Ilegible: como si no estuviera.
  }
  if (usuario != null && copia?.cuenta != usuario) copia = null;
  final copiadas = [for (final f in copia?.filas ?? const <Map<String, dynamic>>[]) ?recetaDeFila(f, catalogo)];
  if (usuario == null || copia != null) yield RecetasConCopia(copiadas);
  if (usuario == null) return;

  final List<Receta> bajadas;
  try {
    bajadas = await bajar(repo, catalogo).timeout(const Duration(seconds: 15));
  } catch (_) {
    yield RecetasConCopia(copiadas, sinConexion: true, hayCopia: copia != null);
    return;
  }
  // Mientras bajaba pudo cerrar sesión: no dejar sus recetas en el teléfono.
  if (repo.usuarioId != usuario) return;
  final filas = [for (final r in bajadas) filaCompletaDeReceta(r)];
  if (copia != null && jsonEncode(copia.filas) == jsonEncode(filas)) return;
  await perfil.guardarCopiaRecetas(lista, (cuenta: usuario, filas: filas));
  yield RecetasConCopia(bajadas);
}

/// Las recetas propias: privadas, en revisión o publicadas.
final misRecetasProvider = StreamProvider<RecetasConCopia>((ref) => _conCopia(ref, _mias, (r, c) => r.mias(c)));

/// Borra las copias del teléfono, al cerrar sesión o borrar la cuenta.
Future<void> borrarCopias(WidgetRef ref) async {
  final perfil = ref.read(repositorioPerfilProvider);
  await perfil.guardarCopiaRecetas(_mias, null);
  await perfil.guardarCopiaRecetas(_guardadas, null);
}

/// Al volver a la app: si la última vez no hubo conexión, prueba de nuevo.
void reintentarSinConexion(WidgetRef ref) {
  for (final p in [misRecetasProvider, guardadasProvider]) {
    if (ref.read(p).value?.sinConexion ?? false) ref.invalidate(p);
  }
}

final pendientesProvider = FutureProvider<List<Receta>>((ref) async {
  final cuenta = await ref.watch(cuentaProvider.future);
  if (cuenta == null || !cuenta.esModerador) return const [];
  final catalogo = await ref.watch(catalogoProvider.future);
  return ref.watch(repositorioComunidadProvider).pendientes(catalogo);
});

/// Recetas de la comunidad que la persona guardó. Se suman a Para vos.
final guardadasProvider = StreamProvider<RecetasConCopia>((ref) {
  ref.watch(interaccionesProvider.select((i) => i.value?.guardadas.length));
  return _conCopia(ref, _guardadas, (r, c) => r.guardadas(c));
});

/// Todo lo que la persona puede cocinar y anotar: las oficiales, las suyas y
/// las que guardó de la comunidad (sin repetir).
final recetasDisponiblesProvider = FutureProvider<List<Receta>>((ref) async {
  final vistas = <String>{};
  return [
    for (final r in [
      ...await ref.watch(recetasProvider.future),
      ...(await ref.watch(misRecetasProvider.future)).recetas,
      ...(await ref.watch(guardadasProvider.future)).recetas,
    ])
      if (vistas.add(r.id)) r,
  ];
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
