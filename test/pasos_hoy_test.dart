import 'package:flutter/widgets.dart' show AppLifecycleState, Widget;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/main.dart';
import 'package:recetas/state/pasos_hoy.dart';

import 'ayuda.dart';

void main() {
  var ahora = DateTime(2026, 12, 22, 10);
  setUp(() => ahora = DateTime(2026, 12, 22, 10));

  Widget app(HealthConnectFalso hc, PerfilEnMemoria repo) => ProviderScope(
        overrides: datosDePrueba(perfilEjemplo, null, null, null, hc, null, null, repo)
          ..add(relojPasosProvider.overrideWithValue(() => ahora)),
        child: const RecetasApp(),
      );

  testWidgets('activar y ver los pasos nuevos de Health Connect sin tocar nada', (t) async {
    final hc = HealthConnectFalso()..pasos = 3400;
    final repo = PerfilEnMemoria(perfilEjemplo);
    await t.pumpWidget(app(hc, repo));
    await t.pumpAndSettle();
    await t.tap(find.text('Ver mis pasos'));
    await t.pumpAndSettle();
    expect(repo.pasosActivos, isTrue);
    expect(find.text('3.400 pasos'), findsOneWidget);

    // Samsung Health manda diez pasos más.
    hc.pasos = 3410;
    await t.pump(PasosHoyNotifier.cadaCuanto);
    await t.pumpAndSettle();
    expect(find.text('3.410 pasos'), findsOneWidget);

    // Una lectura que falla no borra lo que ya se sabía.
    hc.pasos = null;
    await t.pump(PasosHoyNotifier.cadaCuanto);
    await t.pumpAndSettle();
    expect(find.text('3.410 pasos'), findsOneWidget);

    // Pero no pasa al día siguiente.
    ahora = DateTime(2026, 12, 23, 0, 1);
    await t.pump(PasosHoyNotifier.cadaCuanto);
    await t.pumpAndSettle();
    expect(find.text('0 pasos'), findsOneWidget);
  });

  testWidgets('con la app cerrada no lee; al volver, lee enseguida', (t) async {
    final hc = HealthConnectFalso(conPermisoPasos: true)..pasos = 100;
    await t.pumpWidget(app(hc, PerfilEnMemoria(perfilEjemplo)..pasosActivos = true));
    await t.pumpAndSettle();
    expect(find.text('100 pasos'), findsOneWidget);
    const salir = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
    salir.forEach(t.binding.handleAppLifecycleStateChanged);
    final lecturas = hc.lecturasPasos;
    await t.pump(PasosHoyNotifier.cadaCuanto * 3);
    expect(hc.lecturasPasos, lecturas);
    hc.pasos = 900;
    [...salir.reversed.skip(1), AppLifecycleState.resumed].forEach(t.binding.handleAppLifecycleStateChanged);
    await t.pumpAndSettle();
    expect(find.text('900 pasos'), findsOneWidget);
  });

  testWidgets('sin permiso no se activa y dice cómo darlo', (t) async {
    final repo = PerfilEnMemoria(perfilEjemplo);
    await t.pumpWidget(app(HealthConnectFalso()..daPermisoPasos = false, repo));
    await t.pumpAndSettle();
    await t.tap(find.text('Ver mis pasos'));
    await t.pump(const Duration(seconds: 1));
    expect(find.textContaining('no podemos leer tus pasos'), findsOneWidget);
    expect(repo.pasosActivos, isFalse);
    await t.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('sin Health Connect no aparece nada', (t) async {
    await t.pumpWidget(ProviderScope(overrides: datosDePrueba(perfilEjemplo), child: const RecetasApp()));
    await t.pumpAndSettle();
    expect(find.text('Ver mis pasos'), findsNothing);
  });
}
