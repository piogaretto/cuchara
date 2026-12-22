import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState, Widget;
import 'package:recetas/logic/podometro.dart';
import 'package:recetas/main.dart';
import 'package:recetas/state/podometro.dart';

import 'ayuda.dart';

DateTime h(int hora, [int min = 0, int dia = 22]) => DateTime(2026, 12, dia, hora, min);
final hace3Semanas = DateTime(2026, 12, 1);

void main() {
  group('cuenta', () {
    Podometro contador(Podometro p, int valor, DateTime ahora, {int nanos = 0, DateTime? encendido}) =>
        p.conContador(valor, nanos: nanos, ahora: ahora, encendido: encendido ?? hace3Semanas);

    test('diez pasos se ven enseguida y el contador no los repite', () {
      var p = contador(const Podometro.vacio(), 50000, h(10)).conHealthConnect(3000, h(10));
      for (var i = 1; i <= 10; i++) {
        p = p.conPaso(nanos: i, ahora: h(10));
        expect(p.pasos, 3000 + i);
      }
      // El contador llega tarde: incluye 8 y los otros 2 son posteriores.
      p = contador(p, 50008, h(10), nanos: 8);
      expect(p.pasos, 3010);
      p = contador(p, 50010, h(10), nanos: 10);
      expect(p.pasos, 3010);
    });

    test('al volver suma lo caminado con la app cerrada, una sola vez', () {
      final guardado = Podometro.fromJson(contador(const Podometro.vacio(), 50000, h(10)).conHealthConnect(1000, h(10)).enPausa().toJson());
      expect(guardado.pasos, 1000);
      // Health Connect contesta antes que el sensor, con los mismos pasos.
      expect(contador(guardado.conHealthConnect(3000, h(12)), 52000, h(12)).pasos, 3000);
      // Y al revés.
      expect(contador(guardado, 52000, h(12)).conHealthConnect(3000, h(12)).pasos, 3000);
      // Health Connect atrasado: gana el teléfono.
      expect(contador(guardado, 52000, h(12)).conHealthConnect(1500, h(12)).pasos, 3000);
      // El reloj contó más: gana Health Connect, y lo nuevo se suma encima.
      expect(contador(contador(guardado, 52000, h(12)).conHealthConnect(4000, h(12)), 52010, h(12)).pasos, 4010);
    });

    test('Health Connect que ya incluye los pasos sueltos no los repite', () {
      var p = contador(const Podometro.vacio(), 100, h(10));
      for (var i = 1; i <= 8; i++) {
        p = p.conPaso(nanos: i, ahora: h(10));
      }
      p = p.conHealthConnect(108, h(10));
      expect(p.pasos, 108);
      expect(contador(p, 108, h(10), nanos: 8).pasos, 108);
    });

    test('un día nuevo arranca de cero y no se lleva pasos de ayer', () {
      final ayer = contador(const Podometro.vacio(), 50000, h(22, 0, 21)).conHealthConnect(8000, h(22, 0, 21)).enPausa();
      final hoy = contador(ayer, 51000, h(9));
      expect(hoy.pasos, 0);
      expect(hoy.conHealthConnect(400, h(9)).pasos, 400);
    });

    test('con la app abierta a medianoche, los pasos nuevos son del día nuevo', () {
      final antes = contador(const Podometro.vacio(), 50000, h(23, 59, 21));
      expect(contador(antes, 50007, h(0, 1)).pasos, 7);
    });

    test('si el teléfono se reinicia, el contador vuelve a cero y no se pierde nada', () {
      final antes = contador(const Podometro.vacio(), 50000, h(10)).conHealthConnect(2000, h(10)).enPausa();
      expect(contador(antes, 300, h(12), encendido: h(11)).pasos, 2300);
      // Aunque ya haya pasado la lectura vieja.
      final pocos = contador(const Podometro.vacio(), 100, h(10), encendido: h(8)).enPausa();
      expect(contador(pocos, 150, h(12), encendido: h(11)).pasos, 250);
      // Prendido hoy por primera vez: todo es de hoy.
      expect(contador(const Podometro.vacio(), 300, h(12), encendido: h(8)).pasos, 300);
    });

    test('el detector antes de la primera lectura del contador no se pierde', () {
      final p = const Podometro.vacio().conPaso(nanos: 1, ahora: h(10)).conPaso(nanos: 2, ahora: h(10));
      expect(p.pasos, 2);
      expect(contador(p, 50002, h(10), nanos: 2).pasos, 2);
    });
  });

  group('en la app', () {
    /// Los providers de [datosDePrueba], con el sensor y Health Connect de mentira.
    (PerfilEnMemoria, Widget) app(SensorPasosFalso sensor) {
      final repo = PerfilEnMemoria(perfilEjemplo);
      final hc = HealthConnectFalso()..pasos = 3400;
      return (
        repo,
        ProviderScope(
          overrides: datosDePrueba(perfilEjemplo, null, null, null, hc, null, null, sensor, repo)
            ..add(relojPasosProvider.overrideWithValue(() => h(10))),
          child: const RecetasApp(),
        ),
      );
    }

    testWidgets('activar, caminar diez pasos y verlos sin tocar nada', (t) async {
      final sensor = SensorPasosFalso();
      final (repo, w) = app(sensor);
      await t.pumpWidget(w);
      await t.pumpAndSettle();
      await t.tap(find.text('Contar mis pasos'));
      await t.pumpAndSettle();
      expect(repo.pasosActivos, isTrue);
      sensor.contar(50000);
      await t.pumpAndSettle();
      expect(find.text('3.400 pasos'), findsOneWidget);
      sensor.caminar(10);
      await t.pumpAndSettle();
      expect(find.text('3.410 pasos'), findsOneWidget);

      // Al salir deja de escuchar; al volver, lo caminado está.
      const salir = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
      salir.forEach(t.binding.handleAppLifecycleStateChanged);
      await t.pumpAndSettle();
      expect(sensor.escuchando, isFalse);
      [...salir.reversed.skip(1), AppLifecycleState.resumed].forEach(t.binding.handleAppLifecycleStateChanged);
      await t.pumpAndSettle();
      expect(sensor.escuchando, isTrue);
      sensor.contar(50200);
      await t.pumpAndSettle();
      expect(find.text('3.600 pasos'), findsOneWidget);
    });

    testWidgets('sin permiso no se activa y dice cómo darlo', (t) async {
      final (repo, w) = app(SensorPasosFalso(daPermiso: false));
      await t.pumpWidget(w);
      await t.pumpAndSettle();
      await t.tap(find.text('Contar mis pasos'));
      await t.pump(const Duration(seconds: 1));
      expect(find.textContaining('Actividad física'), findsOneWidget);
      expect(repo.pasosActivos, isFalse);
      await t.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('sin sensor no aparece nada', (t) async {
      await t.pumpWidget(ProviderScope(overrides: datosDePrueba(perfilEjemplo), child: const RecetasApp()));
      await t.pumpAndSettle();
      expect(find.text('Contar mis pasos'), findsNothing);
    });
  });
}
