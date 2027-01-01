import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositorio_perfil.dart';
import '../data/repositorio_recetas.dart';
import '../logic/ajustador_receta.dart';
import '../logic/analisis_dia.dart';
import '../logic/calculo_calorico.dart';
import '../logic/con_lo_que_tengo.dart';
import '../logic/informe_semanal.dart';
import '../logic/logros.dart';
import '../logic/macros.dart';
import '../logic/necesidades.dart';
import '../logic/personalizador.dart';
import '../logic/presupuesto.dart';
import '../models/alimento.dart';
import '../models/dia.dart';
import '../models/diario.dart';
import '../models/pais.dart';
import '../models/perfil.dart';
import '../models/preferencias.dart';
import '../models/receta.dart';
import 'alimentos_propios.dart';
import 'comunidad.dart';
import 'entrenamientos.dart';
import '../l10n/traducir.dart';

final repositorioRecetasProvider =
    Provider<RepositorioRecetas>((ref) => RepositorioRecetasAsset());

final repositorioPerfilProvider =
    Provider<RepositorioPerfil>((ref) => RepositorioPerfil());

/// El país según el idioma y la región del teléfono.
final paisDetectadoProvider = Provider<Pais>((ref) => Pais.detectar(PlatformDispatcher.instance.locales));

/// El país que la persona eligió en el perfil; null mientras sea automático.
class PaisElegidoNotifier extends AsyncNotifier<Pais?> {
  @override
  Future<Pais?> build() => ref.read(repositorioPerfilProvider).cargarPais();

  Future<void> elegir(Pais? pais) async {
    state = AsyncData(pais);
    await ref.read(repositorioPerfilProvider).guardarPais(pais);
  }
}

final paisElegidoProvider = AsyncNotifierProvider<PaisElegidoNotifier, Pais?>(PaisElegidoNotifier.new);

/// El país con el que funciona la app: el elegido o, si no, el detectado.
/// De él salen la moneda, los precios y el idioma.
final paisProvider = FutureProvider<Pais>((ref) async {
  final elegido = await ref.watch(paisElegidoProvider.future);
  return elegido ?? ref.watch<Pais>(paisDetectadoProvider);
});

/// El catálogo con los precios de referencia del país.
final catalogoBaseProvider = FutureProvider<Catalogo>((ref) async {
  final pais = await ref.watch(paisProvider.future);
  return ref.watch(repositorioRecetasProvider).catalogo(pais);
});

/// Precios que cargó la persona: lo que paga ella donde compra, el kilo o
/// litro en la moneda del país. Mandan sobre los de referencia en todas las
/// cuentas. Cada país tiene los suyos.
class MisPreciosNotifier extends AsyncNotifier<Map<String, double>> {
  Pais _pais = Pais.uruguay;

  @override
  Future<Map<String, double>> build() async {
    _pais = await ref.watch(paisProvider.future);
    return ref.read(repositorioPerfilProvider).cargarMisPrecios(_pais);
  }

  Future<void> poner(String alimentoId, double porKg) => _guardar({...?state.value, alimentoId: porKg});

  Future<void> quitar(String alimentoId) => _guardar({...?state.value}..remove(alimentoId));

  Future<void> _guardar(Map<String, double> nuevos) async {
    state = AsyncData(nuevos);
    await ref.read(repositorioPerfilProvider).guardarMisPrecios(nuevos, _pais);
  }
}

final misPreciosProvider =
    AsyncNotifierProvider<MisPreciosNotifier, Map<String, double>>(MisPreciosNotifier.new);

/// Fuente que se muestra en un precio que cargó la persona.
String get fuenteMiPrecio => 'tu precio'.tr;

/// El catálogo que usa toda la app: el de referencia con los precios de la
/// persona encima.
final catalogoProvider = FutureProvider<Catalogo>((ref) async {
  final base = await ref.watch(catalogoBaseProvider.future);
  final mios = await ref.watch(misPreciosProvider.future);
  final propios = await ref.watch(alimentosPropiosProvider.future);
  if (mios.isEmpty && propios.isEmpty) return base;
  return Catalogo([
    for (final a in base.todos.followedBy([for (final p in propios) p.alimento])) mios[a.id] == null ? a : a.conPrecio(mios[a.id], fuenteMiPrecio),
  ]);
});

final recetasProvider = FutureProvider<List<Receta>>((ref) async {
  final catalogo = await ref.watch(catalogoProvider.future);
  final pais = await ref.watch(paisProvider.future);
  return ref.watch(repositorioRecetasProvider).todas(catalogo, pais);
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

/// Qué receta se muestra en cada comida de Para vos. Sin elección, la que
/// mejor encaja (la primera).
/// La receta que la persona eligió para cada comida de hoy, con los dados o
/// de la lista. Valen por el día: al otro día Para vos vuelve a mostrar la
/// que mejor encaja, así no queda pegada una que se eligió con otras metas.
class EleccionesNotifier extends AsyncNotifier<Map<String, String>> {
  static const _fecha = '_fecha';

  @override
  Future<Map<String, String>> build() async {
    final guardadas = await ref.read(repositorioPerfilProvider).cargarElecciones();
    final hoy = claveFecha(ref.watch(hoyProvider));
    return guardadas[_fecha] == hoy ? guardadas : {};
  }

  Future<void> elegir(TipoComida comida, String recetaId) async {
    final nuevas = {...?state.value, comida.name: recetaId, _fecha: claveFecha(ref.read(hoyProvider))};
    state = AsyncData(nuevas);
    await ref.read(repositorioPerfilProvider).guardarElecciones(nuevas);
  }
}

final eleccionesProvider =
    AsyncNotifierProvider<EleccionesNotifier, Map<String, String>>(EleccionesNotifier.new);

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

/// Lo que marcó la persona más lo que hay que evitar por sus necesidades
/// (celíaca, vegana, embarazada…). Es lo que usan las recetas y las
/// sugerencias; la lista del perfil muestra solo lo que marcó ella.
final preferenciasEfectivasProvider = FutureProvider<Preferencias>((ref) async {
  final propias = await ref.watch(preferenciasProvider.future);
  final necesidades = (await ref.watch(perfilProvider.future))?.necesidades ?? const {};
  if (necesidades.isEmpty) return propias;
  return preferenciasCon(propias, necesidades, await ref.watch(catalogoProvider.future));
});

/// Las recetas que la persona puede comer según sus necesidades y lo que
/// marcó, tal cual o con un reemplazo. null sin necesidades: van todas.
final vaConmigoProvider = FutureProvider<bool Function(Receta)?>((ref) async {
  final perfil = await ref.watch(perfilProvider.future);
  if (perfil == null || perfil.necesidades.isEmpty) return null;
  final preferencias = await ref.watch(preferenciasEfectivasProvider.future);
  final catalogo = await ref.watch(catalogoProvider.future);
  return (r) => personalizar(r, preferencias, catalogo).disponible;
});

/// Recetas personalizadas (sin lo que la persona evita y, si cargó un
/// presupuesto, con lo caro cambiado por algo más barato), sin ajustar:
/// las oficiales, las propias y las guardadas de la comunidad.
final recetasPersonalizadasProvider = FutureProvider<List<RecetaPersonalizada>>((ref) async {
  final catalogo = await ref.watch(catalogoProvider.future);
  // Las propias y las que guardó de la comunidad también se adaptan a ella.
  final recetas = await ref.watch(recetasDisponiblesProvider.future);
  final preferencias = await ref.watch(preferenciasEfectivasProvider.future);
  final perfil = await ref.watch(perfilProvider.future);
  return [
    for (final r in recetas)
      personalizar(r, preferencias, catalogo, presupuesto: presupuestoPorComida(perfil, r.tipoComida)),
  ];
});

class ResultadoParaVos {
  const ResultadoParaVos({required this.recetas, required this.ocultas});

  /// En el orden de las comidas del día y, dentro de cada comida, de la que
  /// mejor encaja a la que menos, mirando las kcal, la proteína y el
  /// presupuesto juntos ([RecetaAjustada.puntaje]).
  final List<RecetaAjustada> recetas;

  /// Recetas que necesitan algo que la persona evita.
  final List<RecetaPersonalizada> ocultas;
}

/// null si todavía no hay perfil cargado.
final paraVosProvider = FutureProvider<ResultadoParaVos?>((ref) async {
  // Con Health Connect, la meta de hoy suma lo que ya se entrenó.
  final perfil = await ref.watch(perfilHoyProvider.future);
  if (perfil == null) return null;
  final personalizadas = await ref.watch(recetasPersonalizadasProvider.future);
  final catalogo = await ref.watch(catalogoProvider.future);
  final preferencias = await ref.watch(preferenciasEfectivasProvider.future);
  // Lo que falta del día, repartido entre lo que todavía no se comió.
  final metas = await ref.watch(metasHoyProvider.future) ?? metasDeHoy(perfil);
  final recetas = [
    for (final p in personalizadas.where((p) => p.disponible))
      adaptarParaPerfil(
        p.original,
        perfil,
        preferencias: preferencias,
        catalogo: catalogo,
        meta: metas[p.original.tipoComida],
      ),
  ]..sort((a, b) {
      final porComida = a.receta.tipoComida.index.compareTo(b.receta.tipoComida.index);
      if (porComida != 0) return porComida;
      // Primero la que mejor llega a las kcal y a la proteína sin pasarse
      // del presupuesto.
      return a.puntaje.compareTo(b.puntaje);
    });
  return ResultadoParaVos(
    recetas: recetas,
    ocultas: personalizadas.where((p) => !p.disponible).toList(),
  );
});

/// Las recetas guardadas para comer: se guardan desde Para vos o desde una
/// receta y esperan en Mi día hasta que se marcan como comidas (ahí pasan al
/// diario de hoy). Se guarda en la misma clave que el antiguo plan de Mi día,
/// así lo que ya estaba cargado aparece como guardado.
class DiaNotifier extends AsyncNotifier<List<EntradaDia>> {
  @override
  Future<List<EntradaDia>> build() => ref.read(repositorioPerfilProvider).cargarDia();

  Future<void> agregar(EntradaDia e) => _guardar([...?state.value, e]);

  Future<void> reemplazar(int i, EntradaDia e) => _guardar([...?state.value]..[i] = e);

  Future<void> quitar(int i) => _guardar([...?state.value]..removeAt(i));

  /// Cambia esa misma entrada, si todavía está.
  Future<void> reemplazarEntrada(EntradaDia vieja, EntradaDia nueva) async {
    final i = (state.value ?? const <EntradaDia>[]).indexWhere((x) => identical(x, vieja));
    await (i >= 0 ? reemplazar(i, nueva) : agregar(nueva));
  }

  /// Saca esa misma entrada, si todavía está.
  Future<void> quitarEntrada(EntradaDia e) async {
    final i = (state.value ?? const <EntradaDia>[]).indexWhere((x) => identical(x, e));
    if (i >= 0) await quitar(i);
  }

  /// La vuelve a poner donde estaba (al deshacer "La comí").
  Future<void> insertar(int i, EntradaDia e) {
    final actual = [...?state.value];
    return _guardar(actual..insert(i.clamp(0, actual.length), e));
  }

  /// Saca la receta de las guardadas, esté las veces que esté. Devuelve cómo
  /// deshacerlo.
  Future<Future<void> Function()> quitarReceta(String recetaId) async {
    final sacadas = [
      for (final (i, e) in (state.value ?? const <EntradaDia>[]).indexed)
        if (e is EntradaReceta && e.recetaId == recetaId) (i, e),
    ];
    await _guardar([for (final e in state.value ?? const <EntradaDia>[]) if (!sacadas.any((s) => identical(s.$2, e))) e]);
    return () async {
      for (final (i, e) in sacadas) {
        await insertar(i, e);
      }
    };
  }

  Future<void> vaciar() => _guardar([]);

  /// Guarda la receta o, si ya estaba guardada, la saca. Devuelve cómo
  /// deshacer lo segundo.
  Future<Future<void> Function()?> alternarReceta(String recetaId) async {
    final actual = state.value ?? await future;
    final guardada = actual.any((e) => e is EntradaReceta && e.recetaId == recetaId);
    if (guardada) return quitarReceta(recetaId);
    await agregar(EntradaReceta(recetaId: recetaId));
    return null;
  }

  Future<void> _guardar(List<EntradaDia> nuevo) async {
    state = AsyncData(nuevo);
    await ref.read(repositorioPerfilProvider).guardarDia(nuevo);
  }
}

final diaProvider = AsyncNotifierProvider<DiaNotifier, List<EntradaDia>>(DiaNotifier.new);

/// Resuelve las entradas de un día a alimentos y cantidades.
/// Las recetas "para vos" se ajustan a la meta de [fecha].
Future<List<List<Consumo>>> _resolver(Ref ref, List<EntradaDia> entradas, String fecha,
    {Map<TipoComida, MetaComida>? metas, Perfil? conPerfil}) async {
  final catalogo = await ref.watch(catalogoProvider.future);
  final recetas = await ref.watch(recetasDisponiblesProvider.future);
  final preferencias = await ref.watch(preferenciasEfectivasProvider.future);
  final perfil = conPerfil ?? await ref.watch(perfilDelDiaProvider(fecha).future);
  final porId = {for (final r in recetas) r.id: r};
  return [
    for (final e in entradas)
      consumosDe(e, recetas: porId, catalogo: catalogo, preferencias: preferencias, perfil: perfil, metas: metas),
  ];
}

/// Cada receta guardada resuelta a alimentos y cantidades (para sus kcal).
/// Como en Para vos: con la meta de hoy de cada comida.
final consumosGuardadasProvider = FutureProvider<List<List<Consumo>>>(
  (ref) async => _resolver(ref, await ref.watch(diaProvider.future), claveFecha(ref.watch(hoyProvider)),
      metas: await ref.watch(metasHoyProvider.future)),
);

/// Las metas de cada comida de hoy (ver [metasDeHoy]): con Health Connect
/// la meta del día suma lo entrenado, y lo que falta se reparte entre las
/// comidas que todavía no se comieron. null sin perfil.
final metasHoyProvider = FutureProvider<Map<TipoComida, MetaComida>?>((ref) async {
  final perfil = await ref.watch(perfilHoyProvider.future);
  if (perfil == null) return null;
  final hoy = claveFecha(ref.watch(hoyProvider));
  final entradas = (await ref.watch(diarioProvider.future))[hoy] ?? const <EntradaDia>[];
  final recetas = await ref.watch(recetasDisponiblesProvider.future);
  final consumos = [for (final c in await ref.watch(consumosDelDiarioProvider(hoy).future)) ...c];
  return _metas(perfil, entradas, recetas, consumos);
});

Map<TipoComida, MetaComida> _metas(Perfil perfil, List<EntradaDia> entradas, List<Receta> recetas, List<Consumo> consumos) =>
    metasDeHoy(
      perfil,
      hechas: comidasAnotadas(entradas, {for (final r in recetas) r.id: r.tipoComida}),
      kcalComidas: consumos.fold(0, (s, c) => s + c.alimento.kcalPor100 * c.cantidad / 100),
      proteinaComida: consumos.fold(0, (s, c) => s + c.alimento.proteinaPor100 * c.cantidad / 100),
    );

/// La fecha de hoy. Se reemplaza en las pruebas para que no dependan del reloj.
///
/// Con la app abierta de un día para el otro la renueva `RefrescarAlVolver`.
final hoyProvider = Provider<DateTime>((ref) => soloFecha(ref.watch(relojProvider)()));

/// Qué hora es. Se reemplaza en las pruebas.
final relojProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// El diario: lo que la persona anotó que comió cada día. Mi día es el
/// diario de hoy; de acá salen los nutrientes, la racha y los puntos.
class DiarioNotifier extends AsyncNotifier<Diario> {
  @override
  Future<Diario> build() => ref.read(repositorioPerfilProvider).cargarDiario();

  List<EntradaDia> _de(String fecha) => [...?state.value?[fecha]];

  /// Devuelve la entrada como quedó anotada, con sus metas.
  Future<EntradaDia> agregar(String fecha, EntradaDia e) async {
    final fijada = await _fijar(fecha, e);
    await _poner(fecha, _de(fecha)..add(fijada));
    return fijada;
  }

  /// Devuelve cómo deshacerlo.
  Future<Future<void> Function()> agregarVarias(String fecha, List<EntradaDia> es) async {
    final anotadas = [for (final e in es) await agregar(fecha, e)];
    return () async {
      for (final e in anotadas) {
        await quitarEntrada(fecha, e);
      }
    };
  }

  /// Una receta para vos que se anota hoy queda con las metas de este
  /// momento: lo comido no cambia si después se entrena o se toca el perfil.
  Future<EntradaDia> _fijar(String fecha, EntradaDia e) async {
    if (e is! EntradaReceta || !e.paraVos || e.metaKcal != null) return e;
    if (fecha != claveFecha(ref.read(hoyProvider))) return e;
    // Las mismas cuentas que metasHoyProvider, pero sin leerlo: depende del
    // diario, que es este notifier.
    final perfil = await ref.read(perfilHoyProvider.future);
    final recetas = await ref.read(recetasDisponiblesProvider.future);
    final tipo = e.comida ?? recetas.where((r) => r.id == e.recetaId).firstOrNull?.tipoComida;
    if (perfil == null || tipo == null) return e;
    final catalogo = await ref.read(catalogoProvider.future);
    final preferencias = await ref.read(preferenciasEfectivasProvider.future);
    final porId = {for (final r in recetas) r.id: r};
    final entradas = _de(fecha);
    final consumos = [
      for (final x in entradas)
        ...consumosDe(x, recetas: porId, catalogo: catalogo, preferencias: preferencias, perfil: perfil),
    ];
    final meta = _metas(perfil, entradas, recetas, consumos)[tipo]!;
    return e.conMetas(meta.kcal, meta.proteina);
  }

  Future<void> reemplazar(String fecha, int i, EntradaDia e) => _poner(fecha, _de(fecha)..[i] = e);

  /// Vuelve a poner una entrada donde estaba (al deshacer).
  Future<void> insertar(String fecha, int i, EntradaDia e) {
    final entradas = _de(fecha);
    return _poner(fecha, entradas..insert(i.clamp(0, entradas.length), e));
  }

  Future<void> quitar(String fecha, int i) => _poner(fecha, _de(fecha)..removeAt(i));

  /// Saca esa misma entrada, si todavía está.
  Future<void> quitarEntrada(String fecha, EntradaDia e) async {
    final i = _de(fecha).indexWhere((x) => identical(x, e));
    if (i >= 0) await quitar(fecha, i);
  }

  Future<void> _poner(String fecha, List<EntradaDia> entradas) async {
    final nuevo = {...?state.value, fecha: entradas};
    if (entradas.isEmpty) nuevo.remove(fecha);
    state = AsyncData(nuevo);
    await ref.read(repositorioPerfilProvider).guardarDiario(nuevo);
  }
}

final diarioProvider = AsyncNotifierProvider<DiarioNotifier, Diario>(DiarioNotifier.new);

/// Las entradas del diario de una fecha (`aaaa-mm-dd`) resueltas a alimentos.
final consumosDelDiarioProvider = FutureProvider.family<List<List<Consumo>>, String>((ref, fecha) async {
  final diario = await ref.watch(diarioProvider.future);
  return _resolver(ref, diario[fecha] ?? const [], fecha);
});

/// Nutrientes de un día del diario contra lo que el cuerpo necesita.
final analisisDiarioProvider = FutureProvider.family<List<ResultadoNutriente>?, String>((ref, fecha) async {
  final perfil = await ref.watch(perfilDelDiaProvider(fecha).future);
  if (perfil == null || !perfil.tieneDatosCorporales) return null;
  final consumos = await ref.watch(consumosDelDiarioProvider(fecha).future);
  return analizarDia([for (final c in consumos) ...c], perfil);
});

/// El informe de la semana que empieza el lunes [lunes] (`aaaa-mm-dd`).
/// null si faltan datos del cuerpo en el perfil.
final informeSemanalProvider = FutureProvider.family<InformeSemanal?, String>((ref, lunes) async {
  final perfil = await ref.watch(perfilProvider.future);
  if (perfil == null || !perfil.tieneDatosCorporales) return null;
  final fechas = diasDeSemana(fechaDeClave(lunes));
  final porDia = [
    for (final f in fechas)
      [for (final c in await ref.watch(consumosDelDiarioProvider(claveFecha(f)).future)) ...c],
  ];
  // Con Health Connect cada día tiene su meta: se compara con el promedio
  // de los días que ya pasaron.
  final hoy = ref.watch(hoyProvider);
  final metas = [
    for (final f in fechas.where((f) => !f.isAfter(hoy)))
      metaDiaria(await ref.watch(perfilDelDiaProvider(claveFecha(f)).future) ?? perfil),
  ];
  final meta = metas.isEmpty ? metaDiaria(perfil) : metas.reduce((a, b) => a + b) / metas.length;
  return armarInforme(fechas, porDia, perfil, meta);
});

/// Lo que la persona tildó en la lista de compras porque ya lo tiene.
class TengoNotifier extends AsyncNotifier<Set<String>> {
  /// Una compra nueva empieza de cero: lo tildado vale una semana desde la
  /// última vez que se tildó algo.
  static const duraDias = 7;

  @override
  Future<Set<String>> build() async {
    final repo = ref.read(repositorioPerfilProvider);
    final hoy = ref.watch(hoyProvider);
    final fecha = await repo.cargarFechaTengo();
    if (fecha == null || fechaDeClave(fecha).isBefore(DateTime(hoy.year, hoy.month, hoy.day - duraDias + 1))) return {};
    return repo.cargarTengo();
  }

  Future<void> alternar(String alimentoId) {
    final actual = {...?state.value};
    if (!actual.remove(alimentoId)) actual.add(alimentoId);
    return _guardar(actual);
  }

  Future<void> vaciar() => _guardar({});

  Future<void> _guardar(Set<String> nuevo) async {
    state = AsyncData(nuevo);
    final repo = ref.read(repositorioPerfilProvider);
    await repo.guardarTengo(nuevo);
    await repo.guardarFechaTengo(claveFecha(ref.read(hoyProvider)));
  }
}

final tengoProvider = AsyncNotifierProvider<TengoNotifier, Set<String>>(TengoNotifier.new);

/// Lo del día para comprar, resuelto a alimentos (con las cantidades
/// ajustadas de cada receta): lo guardado para comer y, aparte, lo que ya se
/// comió hoy, que solo hace falta para los días que siguen.
final consumosParaComprarProvider =
    FutureProvider<({List<List<Consumo>> guardadas, List<List<Consumo>> comidas})>((ref) async {
  final hoy = claveFecha(ref.watch(hoyProvider));
  return (
    guardadas: await ref.watch(consumosGuardadasProvider.future),
    comidas: await ref.watch(consumosDelDiarioProvider(hoy).future),
  );
});

/// Las kcal y la proteína de lo que ya se comió hoy.
final comidoHoyProvider = FutureProvider<({double kcal, double proteina})>((ref) async {
  final hoy = claveFecha(ref.watch(hoyProvider));
  final consumos = (await ref.watch(consumosDelDiarioProvider(hoy).future)).expand((c) => c);
  return (
    kcal: consumos.fold<double>(0, (s, c) => s + c.alimento.kcalPor100 * c.cantidad / 100),
    proteina: consumos.fold<double>(0, (s, c) => s + c.alimento.proteinaPor100 * c.cantidad / 100),
  );
});

/// Lo que hay en casa para cocinar ("Con lo que tengo"). Queda marcado hasta
/// que la persona lo saque; es aparte de lo tildado en la lista de compras,
/// que dura una semana.
class EnCasaNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async => await ref.read(repositorioPerfilProvider).cargarEnCasa() ?? enCasaDeEntrada;

  Future<void> alternar(String alimentoId) async {
    final actual = {...state.value ?? await future};
    if (!actual.remove(alimentoId)) actual.add(alimentoId);
    await _guardar(actual);
  }

  Future<void> vaciar() => _guardar({});

  Future<void> _guardar(Set<String> nuevo) async {
    state = AsyncData(nuevo);
    await ref.read(repositorioPerfilProvider).guardarEnCasa(nuevo);
  }
}

final enCasaProvider = AsyncNotifierProvider<EnCasaNotifier, Set<String>>(EnCasaNotifier.new);

/// Las recetas para cocinar con lo que hay: las de siempre y las de la gente
/// que ya se trajeron, con lo que la persona no come cambiado. Sin
/// presupuesto: lo que ya se tiene no se compra.
final _recetasParaEnCasaProvider = FutureProvider.autoDispose<List<RecetaPersonalizada>>((ref) async {
  final catalogo = await ref.watch(catalogoProvider.future);
  final preferencias = await ref.watch(preferenciasEfectivasProvider.future);
  final deLaGente = ref.watch(comunidadDisponibleProvider) ? ref.watch(comunidadProvider).value : null;
  final vistas = <String>{};
  return [
    for (final r in [...await ref.watch(recetasDisponiblesProvider.future), ...?deLaGente])
      if (vistas.add(r.id)) personalizar(r, preferencias, catalogo),
  ];
});

final alimentosParaMarcarProvider = FutureProvider.autoDispose<({List<Alimento> usados, List<Alimento> todos})>((ref) async {
  return alimentosParaMarcar(await ref.watch(recetasProvider.future), await ref.watch(catalogoProvider.future));
});

final recetasConLoQueTengoProvider = FutureProvider.autoDispose<List<RecetaConLoQueTengo>>((ref) async => recetasConLoQueTengo(
      await ref.watch(_recetasParaEnCasaProvider.future),
      await ref.watch(enCasaProvider.future),
      await ref.watch(preferenciasEfectivasProvider.future),
      await ref.watch(catalogoProvider.future),
    ));

/// Las recetas favoritas, por id. Quedan en el teléfono.
class FavoritasNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() => ref.read(repositorioPerfilProvider).cargarFavoritas();

  Future<void> alternar(String recetaId) async {
    final nuevas = {...state.value ?? await future};
    if (!nuevas.remove(recetaId)) nuevas.add(recetaId);
    state = AsyncData(nuevas);
    await ref.read(repositorioPerfilProvider).guardarFavoritas(nuevas);
  }
}

final favoritasProvider = AsyncNotifierProvider<FavoritasNotifier, Set<String>>(FavoritasNotifier.new);

/// Las recetas elegidas para los días que vienen, por fecha. Lo de hoy vive en
/// las guardadas de Mi día ([diaProvider]): cuando llega el día, [traerHoy]
/// lo pasa ahí.
class PlanNotifier extends AsyncNotifier<Diario> {
  @override
  Future<Diario> build() => ref.read(repositorioPerfilProvider).cargarPlan();

  List<EntradaDia> _de(String fecha) => [...?state.value?[fecha]];

  Future<void> agregar(String fecha, EntradaDia e) => ponerDias({fecha: _de(fecha)..add(e)});

  Future<void> reemplazar(String fecha, int i, EntradaDia e) => ponerDias({fecha: _de(fecha)..[i] = e});

  Future<void> quitar(String fecha, int i) => ponerDias({fecha: _de(fecha)..removeAt(i)});

  Future<void> insertar(String fecha, int i, EntradaDia e) {
    final entradas = _de(fecha);
    return ponerDias({fecha: entradas..insert(i.clamp(0, entradas.length), e)});
  }

  /// Saca esa misma entrada, si todavía está.
  Future<void> quitarEntrada(String fecha, EntradaDia e) async {
    final i = _de(fecha).indexWhere((x) => identical(x, e));
    if (i >= 0) await quitar(fecha, i);
  }

  /// Cambia esos días y deja los demás como están.
  Future<void> ponerDias(Diario dias) async {
    final nuevo = {...state.value ?? await future, ...dias}..removeWhere((_, e) => e.isEmpty);
    state = AsyncData(nuevo);
    await ref.read(repositorioPerfilProvider).guardarPlan(nuevo);
  }

  /// Pasa lo planificado para hoy a las guardadas de Mi día y olvida lo de
  /// los días que ya pasaron. Lo que ya estaba guardado no se repite.
  Future<void> traerHoy() async {
    final plan = await future;
    final hoy = claveFecha(ref.read(hoyProvider));
    final vencidos = [for (final f in plan.keys) if (f.compareTo(hoy) <= 0) f];
    if (vencidos.isEmpty) return;
    final guardadas = await ref.read(diaProvider.future);
    final ya = {for (final e in guardadas) if (e is EntradaReceta) e.recetaId};
    for (final e in plan[hoy] ?? const <EntradaDia>[]) {
      if (e is! EntradaReceta || ya.add(e.recetaId)) await ref.read(diaProvider.notifier).agregar(e);
    }
    await ponerDias({for (final f in vencidos) f: const []});
  }
}

final planProvider = AsyncNotifierProvider<PlanNotifier, Diario>(PlanNotifier.new);

/// Lo planificado, resuelto a alimentos: por fecha, cada receta. Los días que
/// vienen van con la meta de un día cualquiera.
final consumosDelPlanProvider = FutureProvider<Map<String, List<List<Consumo>>>>((ref) async {
  final plan = await ref.watch(planProvider.future);
  final perfil = await ref.watch(perfilProvider.future);
  return {
    for (final e in plan.entries) e.key: await _resolver(ref, e.value, e.key, conPerfil: perfil),
  };
});

/// Por comida, las recetas que mejor van con la persona un día cualquiera,
/// de la mejor a la peor: con ellas se arma la semana.
final recetasParaPlanificarProvider = FutureProvider.autoDispose<Map<TipoComida, List<RecetaAjustada>>>((ref) async {
  final perfil = await ref.watch(perfilProvider.future);
  if (perfil == null) return const {};
  final catalogo = await ref.watch(catalogoProvider.future);
  final preferencias = await ref.watch(preferenciasEfectivasProvider.future);
  final porComida = <TipoComida, List<RecetaAjustada>>{};
  for (final p in await ref.watch(recetasPersonalizadasProvider.future)) {
    if (!p.disponible) continue;
    porComida
        .putIfAbsent(p.original.tipoComida, () => [])
        .add(adaptarParaPerfil(p.original, perfil, preferencias: preferencias, catalogo: catalogo));
  }
  for (final lista in porComida.values) {
    lista.sort((a, b) => a.puntaje.compareTo(b.puntaje));
  }
  return porComida;
});

/// Lo que le cambia a una receta ya elegida al adaptarla a la persona, con la
/// misma meta con la que se calcula su fila. Sin [fecha], un día cualquiera.
final cambiosDeRecetaProvider = FutureProvider.autoDispose.family<
    List<CambioPorPreferencia>,
    ({
      String recetaId,
      TipoComida? comida,
      double? metaKcal,
      double? metaProteina,
      Map<String, String>? enCasa,
      String? fecha,
      bool guardada,
    })>((ref, e) async {
  final receta = (await ref.watch(recetasDisponiblesProvider.future)).where((r) => r.id == e.recetaId).firstOrNull;
  final perfil =
      await (e.fecha == null ? ref.watch(perfilProvider.future) : ref.watch(perfilDelDiaProvider(e.fecha!).future));
  if (receta == null || perfil == null) return const [];
  final metas = e.guardada ? await ref.watch(metasHoyProvider.future) : null;
  final p = adaptarParaPerfil(
    receta,
    perfil,
    preferencias: await ref.watch(preferenciasEfectivasProvider.future),
    catalogo: await ref.watch(catalogoProvider.future),
    meta: e.metaKcal != null ? MetaComida(e.metaKcal!, e.metaProteina) : metas?[e.comida ?? receta.tipoComida],
    comida: e.comida,
    enCasa: e.enCasa,
  ).personalizacion!;
  return p.disponible ? p.cambios : const [];
});
