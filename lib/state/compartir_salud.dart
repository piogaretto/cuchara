import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/compartir_salud.dart';
import '../models/dia.dart';
import 'entrenamientos.dart';
import 'comunidad.dart';
import 'peso.dart';
import 'providers.dart';

/// Qué se le pasa a otras apps por Health Connect.
class CompartirSaludNotifier extends AsyncNotifier<AjusteCompartir> {
  @override
  Future<AjusteCompartir> build() => ref.read(repositorioPerfilProvider).cargarCompartir();

  Future<void> poner(AjusteCompartir a) async {
    state = AsyncData(a);
    await ref.read(repositorioPerfilProvider).guardarCompartir(a);
  }
}

final compartirSaludProvider =
    AsyncNotifierProvider<CompartirSaludNotifier, AjusteCompartir>(CompartirSaludNotifier.new);

/// Qué se puede escribir ahora en Health Connect (comidas, peso). Se vuelve a
/// mirar al volver a la app, junto con el estado de Health Connect.
final permisosCompartirProvider = FutureProvider<({bool comidas, bool peso})>((ref) async {
  await ref.watch(estadoHealthConnectProvider.future);
  final fuente = ref.watch(fuenteEntrenamientosProvider);
  return (comidas: await fuente.permisoEscribirComidas(), peso: await fuente.permisoEscribirPeso());
});

/// Deja Health Connect igual que el diario y las pesadas de los últimos días:
/// escribe lo nuevo o cambiado y borra lo que se sacó.
class SincronizadorSalud {
  SincronizadorSalud(this._ref);

  final Ref _ref;
  bool _corriendo = false;
  Future<void> _actual = Future.value();
  bool _otraVez = false;

  /// Si ya está corriendo, da otra vuelta al terminar: dos a la vez podrían
  /// pisarse.
  Future<void> sincronizar() {
    if (_corriendo) {
      _otraVez = true;
      return _actual;
    }
    _corriendo = true;
    return _actual = _correr();
  }

  /// Apaga todo y borra de Health Connect lo que mandó Cuchara. false si algo
  /// no se pudo borrar.
  Future<bool> dejarDeMandar() async {
    final notifier = _ref.read(compartirSaludProvider.notifier);
    final ajuste = await _ref.read(compartirSaludProvider.future);
    await notifier.poner(ajuste.copiar(comidas: false, peso: false));
    // Si estaba mandando, que termine: si no, escribiría después de borrar.
    await _actual;
    final enviado = {...(await _ref.read(compartirSaludProvider.future)).enviado};
    final fuente = _ref.read(fuenteEntrenamientosProvider);
    try {
      if (enviado.keys.any(esIdDeComida) && await fuente.borrarComidas()) {
        enviado.removeWhere((id, _) => esIdDeComida(id));
      }
      if (enviado.keys.any((id) => !esIdDeComida(id)) && await fuente.borrarPesos()) {
        enviado.removeWhere((id, _) => !esIdDeComida(id));
      }
    } catch (e) {
      debugPrint('Health Connect: $e');
    }
    await notifier.poner((await _ref.read(compartirSaludProvider.future)).copiar(enviado: enviado));
    return enviado.isEmpty;
  }

  Future<void> _correr() async {
    try {
      do {
        _otraVez = false;
        // Se llama desde los avisos de cambio, que llegan antes de que el
        // `.future` del proveedor tenga lo nuevo: se espera a que termine.
        await Future<void>.value();
        await _unaVuelta();
      } while (_otraVez);
    } catch (e) {
      debugPrint('Health Connect: $e');
    } finally {
      _corriendo = false;
    }
  }

  Future<void> _unaVuelta() async {
    final ajuste = await _ref.read(compartirSaludProvider.future);
    if (!ajuste.activo) return;
    final fuente = _ref.read(fuenteEntrenamientosProvider);
    final comidas = ajuste.comidas && await fuente.permisoEscribirComidas();
    final peso = ajuste.peso && await fuente.permisoEscribirPeso();
    if (!comidas && !peso) return;

    final ahora = DateTime.now();
    final fechas = fechasCompartidas(_ref.read(hoyProvider));
    final registros = <RegistroCompartido>[];
    // Los días que se conocen enteros: solo en ellos se borra lo que falta.
    final diasComidas = <String>{};
    if (comidas) {
      final diario = await _ref.read(diarioProvider.future);
      final recetas = {for (final r in await _ref.read(recetasDisponiblesProvider.future)) r.id: r};
      for (final f in fechas) {
        final entradas = diario[f] ?? const <EntradaDia>[];
        final delDia = comidasCompartidas(
          fecha: f,
          entradas: entradas,
          consumos: entradas.isEmpty ? const [] : await _ref.read(consumosDelDiarioProvider(f).future),
          recetas: recetas,
          ahora: ahora,
        );
        if (delDia == null) continue;
        diasComidas.add(f);
        registros.addAll(delDia);
      }
    }
    if (peso) registros.addAll(pesosCompartidos(await _ref.read(pesosManualesProvider.future), fechas, ahora));

    // Lo que ya salió de la ventana de días queda en Health Connect y no se
    // sigue más.
    final enviado = {
      for (final e in ajuste.enviado.entries)
        if (fechas.contains(fechaDeId(e.key))) e.key: e.value,
    };
    final ids = {for (final r in registros) r.id};
    for (final id in enviado.keys.toList()) {
      final toca = esIdDeComida(id) ? diasComidas.contains(fechaDeId(id)) : peso;
      if (toca && !ids.contains(id) && await fuente.borrarCompartido(id)) enviado.remove(id);
    }
    for (final r in registros) {
      if (enviado[r.id] != r.firma && await fuente.escribir(r)) enviado[r.id] = r.firma;
    }
    if (mapEquals(enviado, ajuste.enviado)) return;
    // La persona pudo tocar los interruptores mientras tanto.
    final ultimo = await _ref.read(compartirSaludProvider.future);
    await _ref.read(compartirSaludProvider.notifier).poner(ultimo.copiar(enviado: enviado));
  }
}

final sincronizadorSaludProvider = Provider<SincronizadorSalud>(SincronizadorSalud.new);
