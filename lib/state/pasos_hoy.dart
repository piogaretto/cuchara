import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/health_connect.dart';
import '../models/diario.dart';
import 'entrenamientos.dart';
import 'providers.dart';

/// La hora, para saber qué día leer. Se reemplaza en las pruebas.
final relojPasosProvider = Provider<DateTime Function()>((ref) => DateTime.now);

class PasosHoy {
  const PasosHoy({this.disponible = false, this.activo = false, this.permiso = false, this.pasos, this.fecha});

  /// Si el teléfono tiene Health Connect: si no, no se ofrece.
  final bool disponible;

  /// Si la persona quiere ver sus pasos.
  final bool activo;

  /// Si Health Connect nos deja leerlos.
  final bool permiso;

  /// Los pasos del día [fecha] (`aaaa-mm-dd`). null si todavía no se leyeron.
  final int? pasos;
  final String? fecha;

  bool get mostrando => disponible && activo && permiso;
}

/// Los pasos de hoy según Health Connect, donde los anotan Samsung Health,
/// el reloj u otras apps. Cuchara no cuenta pasos: solo lee ese total,
/// seguido mientras la app está a la vista.
class PasosHoyNotifier extends AsyncNotifier<PasosHoy> {
  /// Health Connect no avisa cuando hay algo nuevo: hay que preguntar.
  static const cadaCuanto = Duration(seconds: 10);

  Timer? _reloj;
  bool _leyendo = false;

  @override
  Future<PasosHoy> build() async {
    ref.onDispose(() => _reloj?.cancel());
    final activo = await ref.read(repositorioPerfilProvider).cargarPasosActivos();
    return _leer(activo, null);
  }

  Future<PasosHoy> _leer(bool activo, PasosHoy? antes) async {
    final fuente = ref.read(fuenteEntrenamientosProvider);
    final estado = await fuente.estado();
    if (estado != EstadoHealthConnect.conPermiso && estado != EstadoHealthConnect.sinPermiso) return const PasosHoy();
    if (!activo) return const PasosHoy(disponible: true);
    if (!await fuente.permisoPasos()) return const PasosHoy(disponible: true, activo: true);
    final ahora = ref.read(relojPasosProvider)();
    final fecha = claveFecha(ahora);
    final pasos = await fuente.leerPasos(soloFecha(ahora), ahora);
    return PasosHoy(
      disponible: true,
      activo: true,
      permiso: true,
      // Si falló la lectura, sigue lo último que se supo de hoy.
      pasos: pasos ?? (antes?.fecha == fecha ? antes?.pasos : null),
      fecha: fecha,
    );
  }

  Future<void> _releer() async {
    if (_leyendo) return;
    _leyendo = true;
    try {
      final antes = await future;
      final nuevo = await _leer(antes.activo, antes);
      // Si mientras tanto se activó o apagó, lo leído ya no vale.
      if (state.value?.activo == antes.activo) state = AsyncData(nuevo);
    } finally {
      _leyendo = false;
    }
  }

  /// Pide permiso para leer los pasos. false si no lo dieron.
  Future<bool> activar() async {
    await future;
    final fuente = ref.read(fuenteEntrenamientosProvider);
    if (!await fuente.permisoPasos() && !await fuente.pedirPermisoPasos()) return false;
    await ref.read(repositorioPerfilProvider).guardarPasosActivos(true);
    state = AsyncData(await _leer(true, state.value));
    _programar();
    return true;
  }

  Future<void> desactivar() async {
    parar();
    state = const AsyncData(PasosHoy(disponible: true));
    await ref.read(repositorioPerfilProvider).guardarPasosActivos(false);
  }

  /// Lee ya y sigue leyendo (al abrir la app o volver a ella).
  Future<void> arrancar() async {
    _programar();
    await _releer();
  }

  /// Deja de leer (al salir de la app).
  void parar() {
    _reloj?.cancel();
    _reloj = null;
  }

  void _programar() {
    _reloj?.cancel();
    _reloj = Timer.periodic(cadaCuanto, (_) {
      if (state.value?.activo ?? false) _releer();
    });
  }
}

final pasosHoyProvider = AsyncNotifierProvider<PasosHoyNotifier, PasosHoy>(PasosHoyNotifier.new);
