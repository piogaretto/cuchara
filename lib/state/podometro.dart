import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/health_connect.dart';
import '../data/sensor_pasos.dart';
import '../logic/podometro.dart';
import '../models/diario.dart';
import 'entrenamientos.dart';
import 'providers.dart';

/// El sensor de pasos del teléfono. En las pruebas, uno de mentira.
final sensorPasosProvider = Provider<SensorPasos>(
  (ref) => defaultTargetPlatform == TargetPlatform.android && !kIsWeb ? const SensorPasosReal() : const SinSensorPasos(),
);

/// La hora, para saber de qué día es cada paso. Se reemplaza en las pruebas.
final relojPasosProvider = Provider<DateTime Function()>((ref) => DateTime.now);

class EstadoPodometro {
  const EstadoPodometro({
    this.disponible = false,
    this.activo = false,
    this.permiso = false,
    this.conHealthConnect = false,
    this.podometro = const Podometro.vacio(),
  });

  /// Si el teléfono tiene sensor de pasos: si no, no se ofrece.
  final bool disponible;

  /// Si la persona quiere ver sus pasos.
  final bool activo;

  /// Si el teléfono nos deja usar el sensor.
  final bool permiso;

  /// Si además se lee el total del día de Health Connect.
  final bool conHealthConnect;

  final Podometro podometro;

  bool get contando => disponible && activo && permiso;
  int get pasos => podometro.pasos;

  EstadoPodometro con({bool? activo, bool? permiso, bool? conHealthConnect, Podometro? podometro}) => EstadoPodometro(
        disponible: disponible,
        activo: activo ?? this.activo,
        permiso: permiso ?? this.permiso,
        conHealthConnect: conHealthConnect ?? this.conHealthConnect,
        podometro: podometro ?? this.podometro,
      );
}

/// Los pasos de hoy. Con la app a la vista escucha el sensor; al salir deja
/// de escucharlo (no gasta batería) y al volver el contador del teléfono
/// trae lo que se caminó mientras tanto.
class PodometroNotifier extends AsyncNotifier<EstadoPodometro> {
  /// El contador guarda lo caminado aunque Cuchara no llegue a anotar la
  /// última lectura: no hace falta escribir en cada paso.
  static const _guardarCada = Duration(seconds: 20);

  StreamSubscription<AvisoPasos>? _escucha;
  DateTime? _guardado;

  /// Si la app está a la vista: al salir puede haber un [arrancar] a medias.
  bool _aLaVista = false;

  @override
  Future<EstadoPodometro> build() async {
    ref.onDispose(() => _escucha?.cancel());
    final sensor = ref.read(sensorPasosProvider);
    if (!await sensor.disponible()) return const EstadoPodometro();
    final repo = ref.read(repositorioPerfilProvider);
    final activo = await repo.cargarPasosActivos();
    return EstadoPodometro(
      disponible: true,
      activo: activo,
      permiso: activo && await sensor.permiso(),
      podometro: ((await repo.cargarPodometro()) ?? const Podometro.vacio()).enDia(_ahora()),
    );
  }

  DateTime _ahora() => ref.read(relojPasosProvider)();

  void _poner(EstadoPodometro Function(EstadoPodometro) cambio) {
    if (state.value case final e?) state = AsyncData(cambio(e));
  }

  /// Pide los permisos y empieza a contar. false si no dieron el del sensor;
  /// el de Health Connect es optativo.
  Future<bool> activar() async {
    await future;
    if (!await ref.read(sensorPasosProvider).pedirPermiso()) return false;
    await pedirHealthConnect(releer: false);
    _poner((e) => e.con(activo: true, permiso: true));
    await ref.read(repositorioPerfilProvider).guardarPasosActivos(true);
    await arrancar();
    return true;
  }

  Future<void> desactivar() async {
    await parar();
    _poner((e) => e.con(activo: false));
    await ref.read(repositorioPerfilProvider).guardarPasosActivos(false);
  }

  /// Pide permiso para leer los pasos de Health Connect, si está en el teléfono.
  Future<void> pedirHealthConnect({bool releer = true}) async {
    final fuente = ref.read(fuenteEntrenamientosProvider);
    final estado = await fuente.estado();
    if (estado != EstadoHealthConnect.conPermiso && estado != EstadoHealthConnect.sinPermiso) return;
    if (!await fuente.permisoPasos()) await fuente.pedirPermisoPasos();
    if (releer) await this.releer();
  }

  /// Empieza a escuchar (al abrir la app o volver a ella). Si ya escucha,
  /// solo relee Health Connect.
  Future<void> arrancar() async {
    _aLaVista = true;
    if (!(await future).activo) return;
    final permiso = await ref.read(sensorPasosProvider).permiso();
    _poner((e) => e.con(permiso: permiso, podometro: e.podometro.enDia(_ahora())));
    if (!permiso || !_aLaVista) return;
    _escucha ??= ref.read(sensorPasosProvider).escuchar().listen(
          _llego,
          onError: (Object e) => debugPrint('Sensor de pasos: $e'),
        );
    await releer();
  }

  /// Deja de escuchar (al salir de la app).
  Future<void> parar() async {
    _aLaVista = false;
    final escucha = _escucha;
    if (escucha == null) return;
    _escucha = null;
    _poner((e) => e.con(podometro: e.podometro.enPausa()));
    await escucha.cancel();
    await _guardar();
  }

  void _llego(AvisoPasos a) {
    final ahora = _ahora();
    _poner((e) => e.con(
          podometro: switch (a.contador) {
            final valor? => e.podometro.conContador(valor, nanos: a.nanos, ahora: ahora, encendido: a.encendido),
            null => e.podometro.conPaso(nanos: a.nanos, ahora: ahora),
          },
        ));
    if (a.contador != null && (_guardado == null || ahora.difference(_guardado!) >= _guardarCada)) {
      _guardado = ahora;
      _guardar();
    }
  }

  Future<void> _guardar() async {
    if (state.value case final e?) await ref.read(repositorioPerfilProvider).guardarPodometro(e.podometro);
  }

  /// Lee el total del día de Health Connect: lo de antes de activar los
  /// pasos y lo que contó un reloj.
  Future<void> releer() async {
    if (!(await future).contando) return;
    final fuente = ref.read(fuenteEntrenamientosProvider);
    final puede = await fuente.permisoPasos();
    final desde = _ahora();
    final pasos = puede ? await fuente.leerPasos(soloFecha(desde), desde) : null;
    final ahora = _ahora();
    _poner((e) => e.con(
          conHealthConnect: puede,
          // Si justo cambió el día, lo leído es de ayer.
          podometro: pasos == null || claveFecha(ahora) != claveFecha(desde)
              ? null
              : e.podometro.conHealthConnect(pasos, ahora),
        ));
  }
}

final podometroProvider = AsyncNotifierProvider<PodometroNotifier, EstadoPodometro>(PodometroNotifier.new);
