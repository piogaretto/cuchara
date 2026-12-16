import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recetas/logic/logros.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/dia.dart';
import 'package:recetas/models/receta.dart';
import 'package:recetas/state/providers.dart';

import 'ayuda.dart';

const _tipos = {
  'a': TipoComida.desayuno,
  'b': TipoComida.almuerzo,
  'c': TipoComida.merienda,
  'd': TipoComida.cena,
};

List<EntradaDia> _recetas(List<String> ids) => [for (final i in ids) EntradaReceta(recetaId: i)];

void main() {
  test('la racha cuenta días seguidos y sigue viva hasta que termina hoy', () {
    final diario = {
      '2026-12-10': _recetas(['a']),
      '2026-12-11': _recetas(['a']),
      '2026-12-12': _recetas(['a']),
      // Hueco el 13.
      '2026-12-14': _recetas(['a']),
      '2026-12-15': _recetas(['b']),
      '2026-12-16': <EntradaDia>[],
    };
    final ayer = calcularEstadisticas(diario, DateTime(2026, 12, 16), tipos: _tipos);
    expect(ayer.racha, 2);
    expect(ayer.rachaHoy, isFalse);
    expect(ayer.mejorRacha, 3);
    expect(calcularEstadisticas(diario, DateTime(2026, 12, 17), tipos: _tipos).racha, 0);
    expect(calcularEstadisticas(diario, DateTime(2026, 12, 15), tipos: _tipos).rachaHoy, isTrue);
  });

  test('día redondo, puntos, niveles y logros', () {
    final diario = {
      '2026-12-14': _recetas(['a', 'b', 'c', 'd']),
      '2026-12-15': [..._recetas(['a', 'b']), const EntradaAlimento(alimentoId: 'banana', cantidad: 100)],
    };
    final e = calcularEstadisticas(diario, DateTime(2026, 12, 15), tipos: _tipos, alimentosEvitados: 1);
    expect(e.diasRedondos, 1);
    expect(e.comidas, 7);
    expect(e.recetasDistintas, 4);
    final logrados = {for (final l in logros) if (l.logrado(e)) l.id};
    expect(logrados, {'primer-bocado', 'dia-redondo', 'a-tu-gusto'});
    // 70 por comidas, 30 por el día redondo, 60 por tres logros.
    expect(calcularPuntos(diario, _tipos, logrados.length), 160);
    expect(nivelDe(0).numero, 1);
    expect(nivelDe(160).nombre, 'Pinche');
    expect(nivelDe(160).avance(160), closeTo(100 / 120, 1e-9));
    expect(nivelDe(99999).hasta, isNull);
    // No se inflan los puntos anotando de más.
    expect(calcularPuntos({'2026-12-14': _recetas(List.filled(20, 'a'))}, _tipos, 0), 60);
  });

  testWidgets('Para vos guarda en Mi día; ahí "La comí" anota, llena el anillo y festeja', (tester) async {
    tester.view.physicalSize = const Size(800, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final datos = datosDePrueba(perfilEjemplo);
    await tester.pumpWidget(ProviderScope(
      overrides: [...datos, hoyProvider.overrideWithValue(DateTime(2026, 12, 17))],
      child: const RecetasApp(),
    ));
    await tester.pumpAndSettle();
    // En Para vos ya no se anota lo comido: solo se guarda.
    expect(find.text('La comí'), findsNothing);
    final botones = find.text('Guardar en Mi día');
    final n = botones.evaluate().length;
    expect(n, greaterThan(1));
    expect(find.text('0/$n'), findsOneWidget);

    // Guardar y volver a tocar la saca.
    await tester.tap(botones.first);
    await tester.pumpAndSettle();
    expect(find.text('Guardada en Mi día'), findsOneWidget);
    await tester.tap(find.text('Guardada en Mi día'));
    await tester.pumpAndSettle();
    expect(find.text('Guardada en Mi día'), findsNothing);

    for (var i = 0; i < n; i++) {
      await tester.tap(find.text('Guardar en Mi día').first);
      await tester.pumpAndSettle();
    }
    // Guardar no cuenta como comido.
    expect(find.text('0/$n'), findsOneWidget);

    await tester.tap(find.text('Mi día'));
    await tester.pumpAndSettle();
    expect(find.text('Guardadas'), findsOneWidget);
    expect(find.text('La comí'), findsNWidgets(n));
    await tester.tap(find.text('La comí').first);
    await tester.pumpAndSettle();
    expect(find.text('La comí'), findsNWidgets(n - 1));
    expect(find.text('Comido hoy'), findsOneWidget);
    for (var i = 1; i < n; i++) {
      await tester.tap(find.text('La comí').first);
      await tester.pumpAndSettle();
    }
    expect(find.text('Guardadas'), findsNothing);
    expect(find.textContaining('¡Día redondo!'), findsOneWidget);

    await tester.tap(find.text('Para vos'));
    await tester.pumpAndSettle();
    expect(find.text('¡Listo!'), findsOneWidget);
    expect(find.text('1 día'), findsOneWidget);
    expect(find.text('Nivel 2'), findsOneWidget);
  });
}
