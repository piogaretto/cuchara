import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdatos;
import 'package:timezone/timezone.dart' as tz;

import '../logic/recordatorios.dart';
import '../l10n/traducir.dart';

/// Muestra los recordatorios como notificaciones del teléfono. Se programan
/// en Android (AlarmManager), así que llegan con la app cerrada y después de
/// reiniciar el teléfono. No hace falta servidor.
abstract class Notificador {
  /// Si el teléfono puede mostrar notificaciones de la app (Android).
  bool get disponible;

  /// Prepara todo. [alTocar] se llama cuando se toca una notificación con la
  /// app abierta o en segundo plano. Devuelve true si la app se abrió
  /// tocando una.
  Future<bool> iniciar(VoidCallback alTocar);

  /// Pide el permiso de notificaciones (Android 13 o más). true si quedó dado.
  Future<bool> pedirPermiso();

  /// Cambia los recordatorios programados por estos.
  Future<void> programar(List<Aviso> avisos);

  /// Muestra uno ya, para probar.
  Future<void> mostrarAhora(String titulo, String cuerpo);
}

/// Sin notificaciones (pruebas, web, escritorio).
class SinNotificaciones implements Notificador {
  const SinNotificaciones();

  @override
  bool get disponible => false;

  @override
  Future<bool> iniciar(VoidCallback alTocar) async => false;

  @override
  Future<bool> pedirPermiso() async => false;

  @override
  Future<void> programar(List<Aviso> avisos) async {}

  @override
  Future<void> mostrarAhora(String titulo, String cuerpo) async {}
}

class NotificacionesAndroid implements Notificador {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<bool>? _iniciado;

  /// Qué abre la notificación al tocarla.
  static const destino = 'para_vos';

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  NotificationDetails get _detalles => NotificationDetails(
    android: AndroidNotificationDetails(
      'recordatorios',
      'Recordatorios de comidas'.tr,
      channelDescription: 'Cuánta proteína te falta y qué comer, a las horas que elegiste.'.tr,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      color: const Color(0xFF2346A8),
      category: AndroidNotificationCategory.reminder,
    ),
  );

  @override
  bool get disponible => true;

  @override
  Future<bool> iniciar(VoidCallback alTocar) => _iniciado ??= _iniciar(alTocar);

  Future<bool> _iniciar(VoidCallback alTocar) async {
    tzdatos.initializeTimeZones();
    try {
      final zona = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zona.identifier));
    } catch (e) {
      debugPrint('Zona horaria: $e');
    }
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notificacion')),
      onDidReceiveNotificationResponse: (_) => alTocar(),
    );
    final lanzada = await _plugin.getNotificationAppLaunchDetails();
    return lanzada?.didNotificationLaunchApp ?? false;
  }

  @override
  Future<bool> pedirPermiso() async {
    final android = _android;
    if (android == null) return false;
    if (await android.areNotificationsEnabled() == true) return true;
    return await android.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> programar(List<Aviso> avisos) async {
    await _iniciado;
    await _plugin.cancelAllPendingNotifications();
    for (final a in avisos) {
      final cuando = tz.TZDateTime(
        tz.local,
        a.cuando.year,
        a.cuando.month,
        a.cuando.day,
        a.cuando.hour,
        a.cuando.minute,
      );
      // Inexacta: Android la puede correr unos minutos para ahorrar batería,
      // pero no hace falta el permiso de alarmas exactas.
      await _plugin.zonedSchedule(
        id: a.id,
        scheduledDate: cuando,
        notificationDetails: _detalles,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: a.titulo,
        body: a.cuerpo,
        payload: destino,
      );
    }
  }

  @override
  Future<void> mostrarAhora(String titulo, String cuerpo) async {
    await _iniciado;
    await _plugin.show(id: 99, title: titulo, body: cuerpo, notificationDetails: _detalles, payload: destino);
  }
}
