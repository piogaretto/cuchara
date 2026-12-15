import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recetas/data/comunidad.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/ingrediente.dart';
import 'package:recetas/models/receta.dart';
import 'package:recetas/state/comunidad.dart';

import 'ayuda.dart';
import 'comunidad_en_memoria.dart';

Receta tostadas({EstadoReceta estado = EstadoReceta.publicada, int meGusta = 4}) {
  final c = catalogoDelArchivo();
  return Receta(
    id: 'tostadas',
    titulo: 'Tostadas con palta y tomate',
    descripcion: 'Rápidas para la mañana.',
    tipoComida: TipoComida.desayuno,
    ingredientes: [
      Ingrediente(alimento: c.todos.first, cantidad: 100),
    ],
    pasos: const ['Tostar y armar.'],
    autorId: 'ana',
    autorNombre: 'Ana',
    origen: OrigenReceta.usuario,
    estado: estado,
    meGusta: meGusta,
  );
}

Future<ComunidadEnMemoria> _iniciar(WidgetTester tester, {Cuenta? cuenta, List<Receta>? recetas}) async {
  // Pantalla alta: los formularios entran enteros sin tener que desplazar.
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final comunidad = ComunidadEnMemoria(cuenta: cuenta)..sembrar(recetas ?? [tostadas()]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...datosDePrueba(perfilEjemplo),
      repositorioComunidadProvider.overrideWithValue(comunidad),
    ],
    child: const RecetasApp(),
  ));
  await tester.pumpAndSettle();
  return comunidad;
}

Future<void> _irAComunidad(WidgetTester tester) async {
  await tester.tap(find.text('Explorar'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Comunidad'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sin servidor no aparece nada de comunidad', (tester) async {
    await tester.pumpWidget(ProviderScope(overrides: datosDePrueba(perfilEjemplo), child: const RecetasApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explorar'));
    await tester.pumpAndSettle();
    expect(find.text('Comunidad'), findsNothing);
  });

  testWidgets('explorar muestra las recetas de la comunidad con autor y me gusta', (tester) async {
    await _iniciar(tester);
    await _irAComunidad(tester);
    expect(find.text('Tostadas con palta y tomate'), findsOneWidget);
    expect(find.textContaining('por Ana · 4 me gusta'), findsOneWidget);
  });

  testWidgets('para dar me gusta pide entrar, y después lo cuenta', (tester) async {
    final comunidad = await _iniciar(tester);
    await _irAComunidad(tester);
    await tester.tap(find.text('Tostadas con palta y tomate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4'));
    await tester.pumpAndSettle();
    expect(find.text('Entrar'), findsWidgets);

    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'j@ejemplo.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Contraseña'), 'clave-buena');
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();

    // Vuelve al detalle con la sesión iniciada y el me gusta ya dado.
    expect(find.text('5'), findsOneWidget);
    expect(comunidad.meGusta, {'tostadas'});
  });

  testWidgets('una receta guardada aparece adaptada en Para vos', (tester) async {
    final comunidad = await _iniciar(tester, cuenta: const Cuenta(id: 'yo', nombre: 'Juan'));
    expect(find.text('Tostadas con palta y tomate'), findsNothing);
    await _irAComunidad(tester);
    await tester.tap(find.text('Tostadas con palta y tomate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(comunidad.guardadasIds, {'tostadas'});
    expect(find.text('En Para vos'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Para vos').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Tostadas con palta y tomate'), 200);
    expect(find.text('Tostadas con palta y tomate'), findsOneWidget);
  });

  testWidgets('subir una receta la deja en revisión, no publicada', (tester) async {
    final comunidad = await _iniciar(tester, cuenta: const Cuenta(id: 'yo', nombre: 'Juan'), recetas: []);
    await _irAComunidad(tester);
    expect(find.textContaining('Subí la primera receta'), findsOneWidget);
    await tester.tap(find.text('Subir una receta'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Nombre de la receta'), 'Ensalada tibia');
    await tester.ensureVisible(find.text('Agregar ingrediente'));
    await tester.tap(find.text('Agregar ingrediente'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byWidgetPredicate((w) => w is TextField && w.decoration?.suffixText != null && w.decoration?.labelText == null).first, '150');
    await tester.ensureVisible(find.widgetWithText(TextFormField, 'Paso 1'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Paso 1'), 'Mezclar todo.');
    await tester.ensureVisible(find.text('Enviar para publicar'));
    await tester.tap(find.text('Enviar para publicar'));
    await tester.pumpAndSettle();

    final subida = comunidad.recetas.values.single;
    expect(subida.titulo, 'Ensalada tibia');
    expect(subida.estado, EstadoReceta.pendiente);
    expect(subida.ingredientes.single.cantidad, 150); // rinde 1
    expect(subida.rinde, 1);
    // Todavía no aparece en Explorar.
    expect(find.text('Ensalada tibia'), findsNothing);
  });

  testWidgets('moderación publica una receta pendiente', (tester) async {
    final comunidad = await _iniciar(
      tester,
      cuenta: const Cuenta(id: 'mod', nombre: 'J', esModerador: true),
      recetas: [tostadas(estado: EstadoReceta.pendiente)],
    );
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Para revisar'));
    await tester.tap(find.text('Para revisar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tostadas con palta y tomate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publicar'));
    await tester.pumpAndSettle();
    expect(comunidad.recetas['tostadas']!.estado, EstadoReceta.publicada);
    expect(find.text('No hay recetas esperando revisión.'), findsOneWidget);
  });

  testWidgets('reportar manda el motivo', (tester) async {
    final comunidad = await _iniciar(tester, cuenta: const Cuenta(id: 'yo', nombre: 'Juan'));
    await _irAComunidad(tester);
    await tester.tap(find.text('Tostadas con palta y tomate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reportar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(MotivoReporte.peligrosa.etiqueta));
    await tester.pumpAndSettle();
    expect(comunidad.reportes.single.$2, MotivoReporte.peligrosa);
  });
}
