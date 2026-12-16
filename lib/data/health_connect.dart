import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

import '../logic/entrenamientos.dart';
import '../l10n/traducir.dart';

/// En qué estado está Health Connect en este teléfono.
enum EstadoHealthConnect {
  /// No hay (no es Android, Android viejo, perfil de trabajo…): no se ofrece.
  noDisponible,

  /// Hay que instalarlo o actualizarlo desde Play Store (Android 9 a 13).
  hayQueInstalar,

  /// Listo, falta que la persona dé permiso.
  sinPermiso,

  /// Listo y con permiso para leer los entrenamientos.
  conPermiso,
}

/// Lee de Health Connect los entrenamientos que anotaron otras apps.
abstract class FuenteEntrenamientos {
  Future<EstadoHealthConnect> estado();

  /// Abre el diálogo de permisos de Health Connect. true si los dio.
  Future<bool> pedirPermiso();

  /// Abre Play Store en Health Connect.
  Future<void> instalar();

  /// Lo que se anotó entre [desde] y [hasta].
  Future<(List<SesionEjercicio>, List<RegistroCalorias>)> leer(DateTime desde, DateTime hasta);
}

/// Para pruebas, y en lo que no es Android.
class SinHealthConnect implements FuenteEntrenamientos {
  const SinHealthConnect();

  @override
  Future<EstadoHealthConnect> estado() async => EstadoHealthConnect.noDisponible;

  @override
  Future<bool> pedirPermiso() async => false;

  @override
  Future<void> instalar() async {}

  @override
  Future<(List<SesionEjercicio>, List<RegistroCalorias>)> leer(DateTime desde, DateTime hasta) async =>
      (const <SesionEjercicio>[], const <RegistroCalorias>[]);
}

class HealthConnectReal implements FuenteEntrenamientos {
  final _health = Health();
  bool _configurado = false;

  /// Solo lectura: entrenamientos, sus calorías totales (Hevy anota esas) y
  /// las calorías activas (Samsung Health y relojes).
  static const _tipos = [
    HealthDataType.WORKOUT,
    HealthDataType.TOTAL_CALORIES_BURNED,
    HealthDataType.ACTIVE_ENERGY_BURNED,
  ];
  static const _acceso = [HealthDataAccess.READ, HealthDataAccess.READ, HealthDataAccess.READ];

  Future<void> _configurar() async {
    if (_configurado) return;
    await _health.configure();
    _configurado = true;
  }

  @override
  Future<EstadoHealthConnect> estado() async {
    if (kIsWeb || !Platform.isAndroid) return EstadoHealthConnect.noDisponible;
    try {
      await _configurar();
      final sdk = await _health.getHealthConnectSdkStatus();
      if (sdk == HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired) {
        return EstadoHealthConnect.hayQueInstalar;
      }
      if (sdk != HealthConnectSdkStatus.sdkAvailable) return EstadoHealthConnect.noDisponible;
      final ok = await _health.hasPermissions(_tipos, permissions: _acceso);
      return ok == true ? EstadoHealthConnect.conPermiso : EstadoHealthConnect.sinPermiso;
    } catch (e) {
      debugPrint('Health Connect: $e'.tr);
      return EstadoHealthConnect.noDisponible;
    }
  }

  @override
  Future<bool> pedirPermiso() async {
    try {
      await _configurar();
      await _health.requestAuthorization(_tipos, permissions: _acceso);
      // Lo que vale es lo que quedó: la persona puede dar solo una parte.
      return await _health.hasPermissions(_tipos, permissions: _acceso) == true;
    } catch (e) {
      debugPrint('Health Connect: $e'.tr);
      return false;
    }
  }

  @override
  Future<void> instalar() => _health.installHealthConnect();

  @override
  Future<(List<SesionEjercicio>, List<RegistroCalorias>)> leer(DateTime desde, DateTime hasta) async {
    await _configurar();
    final puntos = await _health.getHealthDataFromTypes(
      types: const [HealthDataType.WORKOUT, HealthDataType.ACTIVE_ENERGY_BURNED],
      startTime: desde,
      endTime: hasta,
    );
    final sesiones = <SesionEjercicio>[];
    final activas = <RegistroCalorias>[];
    for (final p in puntos) {
      final v = p.value;
      if (p.type == HealthDataType.WORKOUT && v is WorkoutHealthValue) {
        sesiones.add(SesionEjercicio(
          inicio: p.dateFrom,
          fin: p.dateTo,
          origen: p.sourceId,
          nombre: nombreDeporte(v.workoutActivityType),
          kcalTotales: v.totalEnergyBurned?.toDouble(),
        ));
      } else if (p.type == HealthDataType.ACTIVE_ENERGY_BURNED && v is NumericHealthValue) {
        activas.add(RegistroCalorias(
          inicio: p.dateFrom,
          fin: p.dateTo,
          origen: p.sourceId,
          kcal: v.numericValue.toDouble(),
        ));
      }
    }
    return (sesiones, activas);
  }
}

/// El deporte en palabras de acá.
String nombreDeporte(HealthWorkoutActivityType t) => switch (t) {
      HealthWorkoutActivityType.STRENGTH_TRAINING ||
      HealthWorkoutActivityType.WEIGHTLIFTING ||
      HealthWorkoutActivityType.TRADITIONAL_STRENGTH_TRAINING ||
      HealthWorkoutActivityType.FUNCTIONAL_STRENGTH_TRAINING =>
        'Fuerza'.tr,
      HealthWorkoutActivityType.CALISTHENICS => 'Calistenia'.tr,
      HealthWorkoutActivityType.BIKING || HealthWorkoutActivityType.HAND_CYCLING => 'Bici'.tr,
      HealthWorkoutActivityType.BIKING_STATIONARY => 'Bici fija'.tr,
      HealthWorkoutActivityType.RUNNING || HealthWorkoutActivityType.RUNNING_TREADMILL => 'Correr'.tr,
      HealthWorkoutActivityType.WALKING || HealthWorkoutActivityType.WALKING_TREADMILL => 'Caminata'.tr,
      HealthWorkoutActivityType.HIKING => 'Senderismo'.tr,
      HealthWorkoutActivityType.SWIMMING ||
      HealthWorkoutActivityType.SWIMMING_POOL ||
      HealthWorkoutActivityType.SWIMMING_OPEN_WATER =>
        'Natación'.tr,
      HealthWorkoutActivityType.SOCCER => 'Fútbol'.tr,
      HealthWorkoutActivityType.BASKETBALL => 'Básquetbol'.tr,
      HealthWorkoutActivityType.TENNIS || HealthWorkoutActivityType.PADDLE_SPORTS => 'Tenis o pádel'.tr,
      HealthWorkoutActivityType.YOGA => 'Yoga',
      HealthWorkoutActivityType.PILATES => 'Pilates',
      HealthWorkoutActivityType.HIGH_INTENSITY_INTERVAL_TRAINING => 'HIIT',
      HealthWorkoutActivityType.ROWING || HealthWorkoutActivityType.ROWING_MACHINE => 'Remo'.tr,
      HealthWorkoutActivityType.ELLIPTICAL => 'Elíptica'.tr,
      HealthWorkoutActivityType.DANCING ||
      HealthWorkoutActivityType.CARDIO_DANCE ||
      HealthWorkoutActivityType.SOCIAL_DANCE =>
        'Baile'.tr,
      HealthWorkoutActivityType.BOXING ||
      HealthWorkoutActivityType.KICKBOXING ||
      HealthWorkoutActivityType.MARTIAL_ARTS =>
        'Artes marciales'.tr,
      _ => 'Entrenamiento'.tr,
    };

/// Nombre corto de la app que anotó el entrenamiento.
String nombreApp(String paquete) => switch (paquete) {
      'com.hevy' => 'Hevy',
      'com.sec.android.app.shealth' => 'Samsung Health',
      'com.google.android.apps.fitness' => 'Fit',
      'com.google.android.apps.healthdata' => 'Health Connect',
      'com.strava' => 'Strava',
      'com.fitbit.FitbitMobile' => 'Fitbit',
      'com.garmin.android.apps.connectmobile' => 'Garmin',
      _ => paquete.split('.').last,
    };
