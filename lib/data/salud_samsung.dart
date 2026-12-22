import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../logic/entrenamientos.dart';

/// Si se puede leer directo de Samsung Health.
enum EstadoSamsung {
  /// Esta versión de Cuchara no trae el SDK de Samsung: no se ofrece.
  noDisponible,
  sinPermiso,
  conPermiso,
}

/// Samsung Health no dejó leer. [codigo] es el de su SDK (ErrorCode).
class ErrorSamsung implements Exception {
  const ErrorSamsung(this.codigo, this.mensaje);

  final String codigo;
  final String mensaje;

  @override
  String toString() => '$mensaje ($codigo)';
}

/// Las calorías activas del día directo de Samsung Health, que a Health
/// Connect solo le pasa las de los entrenamientos.
abstract class SaludSamsung {
  Future<EstadoSamsung> estado();

  /// true si dieron permiso. Tira [ErrorSamsung] si Samsung Health no deja.
  Future<bool> pedirPermiso();

  /// Calorías activas por hora entre [desde] y [hasta].
  Future<List<RegistroCalorias>> leer(DateTime desde, DateTime hasta);
}

/// En las pruebas y en lo que no es Android.
class SinSamsung implements SaludSamsung {
  const SinSamsung();

  @override
  Future<EstadoSamsung> estado() async => EstadoSamsung.noDisponible;

  @override
  Future<bool> pedirPermiso() async => false;

  @override
  Future<List<RegistroCalorias>> leer(DateTime desde, DateTime hasta) async => const [];
}

/// Lo resuelve SaludSamsung.kt, si la app se compiló con el SDK.
class SaludSamsungReal implements SaludSamsung {
  const SaludSamsungReal();

  static const _canal = MethodChannel('cuchara/samsung');

  @override
  Future<EstadoSamsung> estado() async {
    try {
      return await _canal.invokeMethod<bool>('permiso') == true ? EstadoSamsung.conPermiso : EstadoSamsung.sinPermiso;
    } on MissingPluginException {
      return EstadoSamsung.noDisponible;
    } on PlatformException catch (e) {
      // Se ofrece igual: al pedir permiso, Samsung Health dice qué le falta.
      debugPrint('Samsung Health: $e');
      return EstadoSamsung.sinPermiso;
    }
  }

  @override
  Future<bool> pedirPermiso() async {
    try {
      return await _canal.invokeMethod<bool>('pedirPermiso') == true;
    } on PlatformException catch (e) {
      throw ErrorSamsung(e.code, e.message ?? '');
    }
  }

  @override
  Future<List<RegistroCalorias>> leer(DateTime desde, DateTime hasta) async {
    final horas = await _canal.invokeListMethod<Map<Object?, Object?>>('activas', {
      'desde': desde.millisecondsSinceEpoch,
      'hasta': hasta.millisecondsSinceEpoch,
    });
    return [
      for (final h in horas ?? const <Map<Object?, Object?>>[])
        RegistroCalorias(
          inicio: DateTime.fromMillisecondsSinceEpoch(h['inicio']! as int),
          fin: DateTime.fromMillisecondsSinceEpoch(h['fin']! as int),
          origen: 'com.sec.android.app.shealth',
          kcal: h['kcal']! as double,
        ),
    ];
  }
}
