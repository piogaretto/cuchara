import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/apps_telefono.dart';
import '../data/health_connect.dart';
import 'entrenamientos.dart';
import 'providers.dart';

/// Qué apps están en el teléfono y cuáles ya le mandan datos a Cuchara.
class AppsConectadas {
  const AppsConectadas({required this.instaladas, required this.ultimo, required this.sePuedeLeer});

  final Set<String> instaladas;

  /// Cuándo fue lo último que mandó cada una, por paquete, en las últimas
  /// dos semanas.
  final Map<String, DateTime> ultimo;

  /// Si Cuchara tiene permiso para leer algo: sin él, que no haya datos no
  /// dice nada de la otra app.
  final bool sePuedeLeer;
}

/// Las de [paquetesConocidos]. Se vuelve a mirar al entrar a la guía y al
/// volver a la app.
final appsConectadasProvider = FutureProvider.autoDispose<AppsConectadas>((ref) async {
  final estado = await ref.watch(estadoHealthConnectProvider.future);
  final fuente = ref.watch(fuenteEntrenamientosProvider);
  final hoy = ref.watch(hoyProvider);
  final desde = DateTime(hoy.year, hoy.month, hoy.day - 13);
  final hasta = DateTime(hoy.year, hoy.month, hoy.day + 1);
  final instaladas = await ref.watch(appsTelefonoProvider).instaladas(paquetesConocidos);
  final ultimo = <String, DateTime>{};
  void anotar(String app, DateTime cuando) {
    final antes = ultimo[app];
    if (antes == null || cuando.isAfter(antes)) ultimo[app] = cuando;
  }

  final entrenamientos = estado == EstadoHealthConnect.conPermiso;
  final peso = await fuente.permisoPeso();
  try {
    if (entrenamientos) {
      final leido = await fuente.leer(desde, hasta);
      for (final s in leido.sesiones) {
        anotar(s.origen, s.inicio);
      }
      for (final r in [...leido.activas, ...leido.totales]) {
        anotar(r.origen, r.inicio);
      }
    }
    if (peso) {
      for (final p in await fuente.leerPesos(desde, hasta)) {
        if (p.origen case final origen?) anotar(origen, p.fecha);
      }
    }
  } catch (e) {
    debugPrint('Health Connect: $e');
  }
  return AppsConectadas(instaladas: instaladas, ultimo: ultimo, sePuedeLeer: entrenamientos || peso);
});
