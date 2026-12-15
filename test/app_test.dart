import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/models/preferencias.dart';

import 'ayuda.dart';

Future<void> _iniciar(WidgetTester tester, Perfil? perfil, [Preferencias? prefs]) async {
  await tester.pumpWidget(ProviderScope(
    overrides: datosDePrueba(perfil, prefs),
    child: const RecetasApp(),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sin perfil, Para vos invita a completarlo', (tester) async {
    await _iniciar(tester, null);
    expect(find.text('Cargar mis datos'), findsOneWidget);
  });

  testWidgets('con perfil, Para vos muestra recetas ajustadas', (tester) async {
    await _iniciar(tester, perfilEjemplo);
    expect(find.textContaining('Tu día: 2000 kcal'), findsOneWidget);
    expect(find.text('meta 500 kcal'), findsOneWidget); // desayuno
    expect(find.textContaining('Más '), findsWidgets);
  });

  testWidgets('el detalle compara la versión para vos con la original', (tester) async {
    await _iniciar(tester, perfilEjemplo);
    await tester.tap(find.text('Bowl de pollo con arroz integral'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.textContaining('Original: 70 g'), 200);
    expect(find.textContaining('Original: 70 g'), findsOneWidget);

    await tester.dragUntilVisible(find.text('Original'), find.byType(CustomScrollView).last, const Offset(0, 200));
    await tester.tap(find.text('Original'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('70 g'), 200);
    expect(find.textContaining('Original: 70 g'), findsNothing);
    expect(find.text('70 g'), findsOneWidget);
  });

  testWidgets('un reemplazo elegido se ve en Para vos y en el detalle', (tester) async {
    await _iniciar(tester, perfilEjemplo, {
      'leche-descremada': const PreferenciaAlimento(motivo: Motivo.meCaeMal, reemplazoId: 'bebida-almendras'),
    });
    expect(find.textContaining('en vez de leche descremada'), findsOneWidget);
    await tester.tap(find.text('Avena con banana y mantequilla de maní'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('En vez de leche descremada'), 200);
    expect(find.text('Bebida de almendras sin azúcar'), findsOneWidget);
    expect(find.text('En vez de leche descremada'), findsOneWidget);
  });

  testWidgets('evitar un ingrediente necesario esconde la receta', (tester) async {
    await _iniciar(tester, perfilEjemplo, {
      'huevos': const PreferenciaAlimento(motivo: Motivo.noMeGusta),
    });
    expect(find.text('Tortilla de espinaca y queso'), findsNothing);
    await tester.scrollUntilVisible(find.textContaining('no aparece'), 200);
    expect(find.textContaining('lleva huevos'), findsOneWidget);
  });

  testWidgets('desde el detalle se marca un alimento y se elige reemplazo', (tester) async {
    await _iniciar(tester, perfilEjemplo);
    await tester.tap(find.text('Yogur con granola y frutillas'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Frutillas'), 200);
    await tester.tap(find.text('Frutillas'));
    await tester.pumpAndSettle();
    expect(find.text('¿Qué hacemos?'), findsOneWidget);
    // Solo frutas: nada de cambiar frutillas por carne.
    expect(find.textContaining('Cambiar por pechuga'), findsNothing);
    await tester.ensureVisible(find.text('Cambiar por arándanos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cambiar por arándanos'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Guardar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Arándanos'), 100);
    expect(find.text('Arándanos'), findsOneWidget);
    expect(find.text('En vez de frutillas'), findsOneWidget);
  });
}
