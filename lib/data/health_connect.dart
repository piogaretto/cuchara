import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

import '../logic/compartir_salud.dart';
import '../logic/entrenamientos.dart';
import '../models/peso.dart';
import '../models/receta.dart';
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

/// Lee de Health Connect lo que anotaron otras apps y, si la persona quiere,
/// les pasa sus comidas y su peso.
abstract class FuenteEntrenamientos {
  Future<EstadoHealthConnect> estado();

  /// Abre el diálogo de permisos de Health Connect. true si los dio.
  Future<bool> pedirPermiso();

  /// Abre Play Store en Health Connect.
  Future<void> instalar();

  /// Lo que se anotó entre [desde] y [hasta].
  Future<(List<SesionEjercicio>, List<RegistroCalorias>)> leer(DateTime desde, DateTime hasta);

  /// Si hay permiso para leer el peso (se pide aparte de los entrenamientos).
  Future<bool> permisoPeso();

  /// Pide permiso para leer el peso. true si lo dio.
  Future<bool> pedirPermisoPeso();

  /// Las pesadas anotadas entre [desde] y [hasta] (balanzas, Samsung Health…).
  Future<List<RegistroPeso>> leerPesos(DateTime desde, DateTime hasta);

  /// Permiso para leer los pasos, aparte de lo demás.
  Future<bool> permisoPasos();
  Future<bool> pedirPermisoPasos();

  /// Los pasos entre [desde] y [hasta], de todas las apps y sin repetir.
  /// null si no se pudo leer.
  Future<int?> leerPasos(DateTime desde, DateTime hasta);

  /// Permisos para escribir, cada uno aparte.
  Future<bool> permisoEscribirComidas();
  Future<bool> pedirPermisoEscribirComidas();
  Future<bool> permisoEscribirPeso();
  Future<bool> pedirPermisoEscribirPeso();

  /// Escribe [r], o reemplaza el que se escribió antes con ese id.
  Future<bool> escribir(RegistroCompartido r);

  /// Borra lo que se escribió con ese id.
  Future<bool> borrarCompartido(String id);

  /// Borra todo lo que escribió Cuchara, de cualquier fecha. Lo de otras apps
  /// no se toca: Health Connect no deja.
  Future<bool> borrarComidas();
  Future<bool> borrarPesos();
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

  @override
  Future<bool> permisoPeso() async => false;

  @override
  Future<bool> pedirPermisoPeso() async => false;

  @override
  Future<List<RegistroPeso>> leerPesos(DateTime desde, DateTime hasta) async => const [];

  @override
  Future<bool> permisoPasos() async => false;

  @override
  Future<bool> pedirPermisoPasos() async => false;

  @override
  Future<int?> leerPasos(DateTime desde, DateTime hasta) async => null;

  @override
  Future<bool> permisoEscribirComidas() async => false;

  @override
  Future<bool> pedirPermisoEscribirComidas() async => false;

  @override
  Future<bool> permisoEscribirPeso() async => false;

  @override
  Future<bool> pedirPermisoEscribirPeso() async => false;

  @override
  Future<bool> escribir(RegistroCompartido r) async => false;

  @override
  Future<bool> borrarCompartido(String id) async => false;

  @override
  Future<bool> borrarComidas() async => false;

  @override
  Future<bool> borrarPesos() async => false;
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

  static const _peso = [HealthDataType.WEIGHT];
  static const _accesoPeso = [HealthDataAccess.READ];

  @override
  Future<bool> permisoPeso() => _tiene(_peso, _accesoPeso);

  Future<bool> _tiene(List<HealthDataType> tipos, List<HealthDataAccess> acceso) async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      await _configurar();
      return await _health.hasPermissions(tipos, permissions: acceso) == true;
    } catch (e) {
      debugPrint('Health Connect: $e'.tr);
      return false;
    }
  }

  Future<bool> _pedir(List<HealthDataType> tipos, List<HealthDataAccess> acceso) async {
    try {
      await _configurar();
      await _health.requestAuthorization(tipos, permissions: acceso);
      return await _health.hasPermissions(tipos, permissions: acceso) == true;
    } catch (e) {
      debugPrint('Health Connect: $e'.tr);
      return false;
    }
  }

  static const _pasos = [HealthDataType.STEPS];

  @override
  Future<bool> permisoPasos() => _tiene(_pasos, const [HealthDataAccess.READ]);

  @override
  Future<bool> pedirPermisoPasos() => _pedir(_pasos, const [HealthDataAccess.READ]);

  @override
  Future<int?> leerPasos(DateTime desde, DateTime hasta) async {
    try {
      await _configurar();
      return await _health.getTotalStepsInInterval(desde, hasta);
    } catch (e) {
      debugPrint('Health Connect: $e'.tr);
      return null;
    }
  }

  static const _comidas = [HealthDataType.NUTRITION];
  static const _escritura = [HealthDataAccess.WRITE];

  @override
  Future<bool> permisoEscribirComidas() => _tiene(_comidas, _escritura);

  @override
  Future<bool> pedirPermisoEscribirComidas() => _pedir(_comidas, _escritura);

  @override
  Future<bool> permisoEscribirPeso() => _tiene(_peso, _escritura);

  @override
  Future<bool> pedirPermisoEscribirPeso() => _pedir(_peso, _escritura);

  @override
  Future<bool> escribir(RegistroCompartido r) async {
    await _configurar();
    // Con el mismo id, Health Connect se queda con la versión más nueva.
    final version = DateTime.now().millisecondsSinceEpoch.toDouble();
    switch (r) {
      case PesoCompartido(:final kg):
        return _health.writeHealthData(
          value: kg,
          type: HealthDataType.WEIGHT,
          startTime: r.inicio,
          clientRecordId: r.id,
          clientRecordVersion: version,
          recordingMethod: RecordingMethod.manual,
        );
      case ComidaCompartida(nutrientes: final n):
        return _health.writeMeal(
          mealType: switch (r.tipo) {
            TipoComida.desayuno => MealType.BREAKFAST,
            TipoComida.almuerzo => MealType.LUNCH,
            TipoComida.cena => MealType.DINNER,
            TipoComida.merienda || TipoComida.snack => MealType.SNACK,
            null => MealType.UNKNOWN,
          },
          startTime: r.inicio,
          endTime: r.fin,
          clientRecordId: r.id,
          clientRecordVersion: version,
          recordingMethod: RecordingMethod.manual,
          name: r.nombre,
          caloriesConsumed: n['energia'],
          protein: n['proteina'],
          carbohydrates: n['carbohidratos'],
          fatTotal: n['grasa'],
          fiber: n['fibra'],
          sugar: n['azucares'],
          fatSaturated: n['saturadas'],
          fatMonounsaturated: n['monoinsaturadas'],
          fatPolyunsaturated: n['poliinsaturadas'],
          fatTransMonoenoic: n['trans'],
          cholesterol: n['colesterol'],
          vitaminA: n['vitA'],
          b1Thiamin: n['b1'],
          b2Riboflavin: n['b2'],
          b3Niacin: n['b3'],
          b5PantothenicAcid: n['b5'],
          b6Pyridoxine: n['b6'],
          b9Folate: n['folato'],
          b12Cobalamin: n['b12'],
          vitaminC: n['vitC'],
          vitaminD: n['vitD'],
          vitaminE: n['vitE'],
          vitaminK: n['vitK'],
          calcium: n['calcio'],
          copper: n['cobre'],
          iron: n['hierro'],
          magnesium: n['magnesio'],
          manganese: n['manganeso'],
          phosphorus: n['fosforo'],
          potassium: n['potasio'],
          selenium: n['selenio'],
          sodium: n['sodio'],
          zinc: n['zinc'],
        );
    }
  }

  @override
  Future<bool> borrarCompartido(String id) async {
    await _configurar();
    return _health.deleteByClientRecordId(
      dataTypeKey: esIdDeComida(id) ? HealthDataType.NUTRITION : HealthDataType.WEIGHT,
      clientRecordId: id,
    );
  }

  @override
  Future<bool> borrarComidas() => _borrarTodo(HealthDataType.NUTRITION);

  @override
  Future<bool> borrarPesos() => _borrarTodo(HealthDataType.WEIGHT);

  Future<bool> _borrarTodo(HealthDataType tipo) async {
    await _configurar();
    return _health.delete(
      type: tipo,
      startTime: DateTime(2026),
      endTime: DateTime.now().add(const Duration(days: 1)),
    );
  }

  /// El paquete de Cuchara: su propio peso, ya anotado a mano, no se vuelve
  /// a leer.
  static const _cuchara = 'uy.recetas.recetas';

  @override
  Future<bool> pedirPermisoPeso() => _pedir(_peso, _accesoPeso);

  @override
  Future<List<RegistroPeso>> leerPesos(DateTime desde, DateTime hasta) async {
    await _configurar();
    final puntos = await _health.getHealthDataFromTypes(types: _peso, startTime: desde, endTime: hasta);
    return [
      for (final p in puntos)
        if (p.value case NumericHealthValue(:final numericValue) when numericValue > 0 && p.sourceId != _cuchara)
          // Health Connect guarda el peso en kilos; se deja con la hora para
          // quedarse con la primera pesada del día.
          RegistroPeso(fecha: p.dateFrom, kg: numericValue.toDouble(), origen: p.sourceId),
    ];
  }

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
        final (nombre, met) = deporte(v.workoutActivityType);
        sesiones.add(SesionEjercicio(
          inicio: p.dateFrom,
          fin: p.dateTo,
          origen: p.sourceId,
          nombre: nombre,
          met: met,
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

/// El deporte en palabras de acá, y su intensidad en MET (cuántas veces el
/// gasto en reposo) según el Compendium of Physical Activities 2024, a ritmo
/// moderado. null si no se sabe qué deporte es.
(String, double?) deporte(HealthWorkoutActivityType t) => switch (t) {
      HealthWorkoutActivityType.STRENGTH_TRAINING ||
      HealthWorkoutActivityType.WEIGHTLIFTING ||
      HealthWorkoutActivityType.TRADITIONAL_STRENGTH_TRAINING ||
      HealthWorkoutActivityType.FUNCTIONAL_STRENGTH_TRAINING =>
        ('Fuerza'.tr, 3.5),
      HealthWorkoutActivityType.CALISTHENICS => ('Calistenia'.tr, 3.8),
      HealthWorkoutActivityType.BIKING || HealthWorkoutActivityType.HAND_CYCLING => ('Bici'.tr, 7.0),
      HealthWorkoutActivityType.BIKING_STATIONARY => ('Bici fija'.tr, 6.8),
      HealthWorkoutActivityType.RUNNING || HealthWorkoutActivityType.RUNNING_TREADMILL => ('Correr'.tr, 7.5),
      HealthWorkoutActivityType.WALKING || HealthWorkoutActivityType.WALKING_TREADMILL => ('Caminata'.tr, 3.8),
      HealthWorkoutActivityType.HIKING => ('Senderismo'.tr, 6.0),
      HealthWorkoutActivityType.SWIMMING ||
      HealthWorkoutActivityType.SWIMMING_POOL ||
      HealthWorkoutActivityType.SWIMMING_OPEN_WATER =>
        ('Natación'.tr, 5.8),
      HealthWorkoutActivityType.SOCCER => ('Fútbol'.tr, 7.0),
      HealthWorkoutActivityType.BASKETBALL => ('Básquetbol'.tr, 7.5),
      HealthWorkoutActivityType.TENNIS || HealthWorkoutActivityType.PADDLE_SPORTS => ('Tenis o pádel'.tr, 7.0),
      HealthWorkoutActivityType.YOGA => ('Yoga', 2.3),
      HealthWorkoutActivityType.PILATES => ('Pilates', 2.8),
      HealthWorkoutActivityType.HIGH_INTENSITY_INTERVAL_TRAINING => ('HIIT', 7.0),
      HealthWorkoutActivityType.ROWING || HealthWorkoutActivityType.ROWING_MACHINE => ('Remo'.tr, 5.0),
      HealthWorkoutActivityType.ELLIPTICAL => ('Elíptica'.tr, 5.0),
      HealthWorkoutActivityType.DANCING ||
      HealthWorkoutActivityType.CARDIO_DANCE ||
      HealthWorkoutActivityType.SOCIAL_DANCE =>
        ('Baile'.tr, 4.8),
      HealthWorkoutActivityType.BOXING ||
      HealthWorkoutActivityType.KICKBOXING ||
      HealthWorkoutActivityType.MARTIAL_ARTS =>
        ('Artes marciales'.tr, 5.8),
      _ => ('Entrenamiento'.tr, null),
    };

/// Las apps que la guía explica cómo conectar (las mismas de `<queries>` en
/// el AndroidManifest).
const paquetesConocidos = [
  'com.sec.android.app.shealth',
  'com.fitbit.FitbitMobile',
  'com.strava',
  'com.hevy',
  'com.xiaomi.wearable',
  'com.garmin.android.apps.connectmobile',
  'com.myfitnesspal.android',
];

/// Nombre corto de la app que anotó el entrenamiento.
String nombreApp(String paquete) => switch (paquete) {
      'com.hevy' => 'Hevy',
      'com.sec.android.app.shealth' => 'Samsung Health',
      'com.google.android.apps.fitness' => 'Fit',
      'com.google.android.apps.healthdata' => 'Health Connect',
      'com.strava' => 'Strava',
      'com.fitbit.FitbitMobile' => 'Google Health',
      'com.xiaomi.wearable' => 'Mi Fitness',
      'com.huami.watch.hmwatchmanager' => 'Zepp',
      'com.myfitnesspal.android' => 'MyFitnessPal',
      'com.runtastic.android' => 'adidas Running',
      'com.garmin.android.apps.connectmobile' => 'Garmin',
      _ => paquete.split('.').last,
    };
