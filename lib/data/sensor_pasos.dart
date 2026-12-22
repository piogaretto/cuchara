import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Un aviso del sensor de pasos.
class AvisoPasos {
  const AvisoPasos({required this.nanos, required this.encendido, this.contador});

  /// Cuándo pasó, en nanosegundos desde que se prendió el teléfono.
  final int nanos;

  /// Cuándo se prendió el teléfono.
  final DateTime encendido;

  /// Pasos desde que se prendió el teléfono. null si es el aviso de un paso.
  final int? contador;
}

/// El sensor de pasos del teléfono.
abstract class SensorPasos {
  /// Si el teléfono tiene sensor de pasos.
  Future<bool> disponible();

  /// Si hay permiso de actividad física (Android 10 o más).
  Future<bool> permiso();

  /// Pide el permiso. true si quedó dado.
  Future<bool> pedirPermiso();

  /// Los avisos, mientras se escuche.
  Stream<AvisoPasos> escuchar();
}

/// Sin sensor (pruebas, web, escritorio).
class SinSensorPasos implements SensorPasos {
  const SinSensorPasos();

  @override
  Future<bool> disponible() async => false;

  @override
  Future<bool> permiso() async => false;

  @override
  Future<bool> pedirPermiso() async => false;

  @override
  Stream<AvisoPasos> escuchar() => const Stream.empty();
}

/// Lo resuelve SensorPasos.kt.
class SensorPasosReal implements SensorPasos {
  const SensorPasosReal();

  static const _canal = MethodChannel('cuchara/pasos');
  static const _enVivo = EventChannel('cuchara/pasos_en_vivo');

  @override
  Future<bool> disponible() => _preguntar('disponible');

  @override
  Future<bool> permiso() => _preguntar('permiso');

  @override
  Future<bool> pedirPermiso() => _preguntar('pedirPermiso');

  Future<bool> _preguntar(String metodo) async {
    try {
      return await _canal.invokeMethod<bool>(metodo) ?? false;
    } catch (e) {
      debugPrint('Sensor de pasos: $e');
      return false;
    }
  }

  @override
  Stream<AvisoPasos> escuchar() => _enVivo.receiveBroadcastStream().map((e) {
        final m = e as Map<Object?, Object?>;
        return AvisoPasos(
          nanos: m['nanos']! as int,
          encendido: DateTime.fromMillisecondsSinceEpoch(m['encendido']! as int),
          contador: m['contador'] as int?,
        );
      });
}
