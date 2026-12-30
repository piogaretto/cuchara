import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recetas/logic/macros.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/dia.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/models/preferencias.dart';
import 'package:recetas/ui/widgets/barra_agregar.dart';
import 'package:recetas/ui/widgets/franja_nutrientes.dart';

import 'ayuda.dart';

Future<void> _iniciar(WidgetTester tester, Perfil? perfil, [Preferencias? prefs, List<EntradaDia>? dia]) async {
  // Alto, para que Para vos muestre varias comidas sin desplazarse.
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: datosDePrueba(perfil, prefs, dia),
    child: const RecetasApp(),
  ));
  await tester.pumpAndSettle();
}

/// En Mi día las vitaminas, minerales y demás vienen plegados.
Future<void> _buscarNutriente(WidgetTester tester, String seccion, String nombre) async {
  await tester.scrollUntilVisible(find.text(seccion), 200, scrollable: find.byType(Scrollable).first);
  await tester.ensureVisible(find.text(seccion));
  await tester.pumpAndSettle();
  await tester.tap(find.text(seccion));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text(nombre));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => eleccionesDePrueba = {});

  testWidgets('sin perfil, Para vos invita a completarlo', (tester) async {
    await _iniciar(tester, null);
    expect(find.text('Empezar'), findsOneWidget);
  });

  testWidgets('con perfil, Para vos muestra recetas ajustadas', (tester) async {
    await _iniciar(tester, perfilEjemplo);
    expect(find.text('2000 kcal'), findsOneWidget);
    expect(find.textContaining('meta 500 kcal'), findsOneWidget); // desayuno
    // Que están ajustadas lo dice la guía, no cada fila.
    expect(find.text('Ajustada'), findsNothing);
    // La explicación de la primera vez se cierra y no vuelve.
    expect(find.textContaining('Cada receta ya viene'), findsOneWidget);
    await tester.tap(find.byTooltip('Entendido'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Cada receta ya viene'), findsNothing);
  });

  testWidgets('el detalle compara la versión para vos con la original', (tester) async {
    eleccionesDePrueba = {'almuerzo': 'bowl-pollo-arroz'};
    await _iniciar(tester, perfilEjemplo);
    await tester.scrollUntilVisible(find.text('Bowl de pollo con arroz integral'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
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

    // Cada ingrediente dice cuánto sale lo que se usa y el kilo.
    expect(find.text('\$\u00A0659 el kilo'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('Total, por porción'), 200);
    expect(find.textContaining('Total, por porción'), findsOneWidget);
  });

  testWidgets('la persona carga lo que paga y la receta se calcula con eso', (tester) async {
    eleccionesDePrueba = {'almuerzo': 'bowl-pollo-arroz'};
    await _iniciar(tester, perfilEjemplo);
    await tester.scrollUntilVisible(find.text('Bowl de pollo con arroz integral'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bowl de pollo con arroz integral'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('\$\u00A0659 el kilo'), 200);
    await Scrollable.ensureVisible(tester.element(find.text('Pechuga de pollo')), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pechuga de pollo'));
    await tester.pumpAndSettle();
    expect(find.text('¿Qué hacemos?'), findsOneWidget);
    expect(find.textContaining('Supermercados Disco'), findsOneWidget);

    await tester.tap(find.text('Lo pago distinto'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('mi-precio')), '450');
    await tester.enterText(find.byKey(const Key('mi-cantidad')), '500');
    await tester.pumpAndSettle();
    expect(find.text('Sale \$\u00A0900 el kilo.'), findsOneWidget);
    await tester.tap(find.text('Guardar').last);
    await tester.pumpAndSettle();
    expect(find.text('Tu precio: \$\u00A0900 el kilo'), findsOneWidget);
    expect(find.textContaining('Referencia: \$\u00A0659'), findsOneWidget);

    await tester.tapAt(const Offset(20, 20)); // cierra la hoja
    await tester.pumpAndSettle();
    expect(find.text('\$\u00A0900 el kilo'), findsOneWidget);
    expect(find.text('\$\u00A0659 el kilo'), findsNothing);
  });

  testWidgets('un reemplazo elegido se ve en Para vos y en el detalle', (tester) async {
    // Las otras comidas quedan fijas en recetas sin leche.
    eleccionesDePrueba = {
      'desayuno': 'avena-banana',
      'almuerzo': 'bowl-pollo-arroz',
      'merienda': 'yogur-granola',
      'cena': 'tortilla-espinaca',
    };
    await _iniciar(tester, perfilEjemplo, {
      'leche-descremada': const PreferenciaAlimento(motivo: Motivo.meCaeMal, reemplazoId: 'bebida-almendras'),
    });
    // Solo se ve una receta por comida: la avena con banana lleva leche.
    expect(find.text('Con reemplazo'), findsOneWidget);
    await tester.tap(find.text('Avena con banana y mantequilla de maní'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('En vez de leche descremada'), 200);
    expect(find.text('Bebida de almendras sin azúcar'), findsOneWidget);
    expect(find.text('En vez de leche descremada'), findsOneWidget);
  });

  testWidgets('elegir una necesidad en el perfil adapta Para vos y Explorar', (tester) async {
    await _iniciar(tester, perfilEjemplo);
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Elegir'), 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('Elegir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elegir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vegetariana'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sin carne ni pescado.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'Vegetariana'), findsOneWidget);

    await tester.tap(find.text('Para vos').first);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ActionChip, 'Vegetariana'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('Dejamos afuera'), 200);

    await tester.tap(find.text('Explorar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'bowl de pollo');
    await tester.pumpAndSettle();
    expect(find.text('Bowl de pollo con arroz integral'), findsNothing);
    // Sacando el filtro se ve igual, con el aviso.
    await tester.tap(find.text('Va conmigo'));
    await tester.pumpAndSettle();
    expect(find.text('Bowl de pollo con arroz integral'), findsOneWidget);
    expect(find.textContaining('que no va con vos'), findsWidgets);
  });

  testWidgets('Explorar: los filtros se combinan y se limpian', (tester) async {
    final total = (jsonDecode(File('assets/recetas.json').readAsStringSync()) as List).length;
    await _iniciar(tester, perfilEjemplo);
    await tester.tap(find.text('Explorar'));
    await tester.pumpAndSettle();
    expect(find.text('Va conmigo'), findsNothing); // sin necesidades en el perfil
    await tester.tap(find.text('Filtros'));
    await tester.pumpAndSettle();
    expect(find.text('Ver $total recetas'), findsOneWidget);
    await tester.tap(find.text('Para subir de peso'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sin gluten'));
    await tester.pumpAndSettle();
    expect(find.text('Ver $total recetas'), findsNothing);
    await tester.tap(find.textContaining(RegExp(r'^Ver \d+ recetas$')));
    await tester.pumpAndSettle();
    expect(find.text('Filtros (2)'), findsOneWidget);
    await tester.tap(find.text('Filtros (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Limpiar'));
    await tester.pumpAndSettle();
    expect(find.text('Ver $total recetas'), findsOneWidget);
  });

  testWidgets('evitar un ingrediente necesario esconde la receta', (tester) async {
    await _iniciar(tester, perfilEjemplo, {
      'huevos': const PreferenciaAlimento(motivo: Motivo.noMeGusta, sinReemplazo: true),
    });
    expect(find.text('Tortilla de espinaca y queso'), findsNothing);
    await tester.scrollUntilVisible(find.textContaining('no aparece'), 200);
    expect(find.textContaining(RegExp(r'llevan? huevos')), findsOneWidget);
  });

  testWidgets('desde el detalle se marca un alimento y se elige reemplazo', (tester) async {
    eleccionesDePrueba = {'merienda': 'yogur-granola'};
    await _iniciar(tester, perfilEjemplo);
    await tester.scrollUntilVisible(find.text('Yogur con granola y frutillas'), 200);
    await tester.ensureVisible(find.text('Yogur con granola y frutillas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yogur con granola y frutillas'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Frutillas'), 200);
    await tester.tap(find.text('Frutillas'));
    await tester.pumpAndSettle();
    expect(find.text('¿Qué hacemos?'), findsOneWidget);
    // Solo frutas: nada de cambiar frutillas por carne.
    // Por defecto la app elige el reemplazo; elegirlo a mano es opcional.
    expect(find.text('Que la app lo reemplace'), findsOneWidget);
    await tester.tap(find.text('Elegir el reemplazo yo'));
    await tester.pumpAndSettle();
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

  testWidgets('Mi día: lo guardado pasa a comido y se ve el % de cada nutriente', (tester) async {
    await _iniciar(tester, perfilEjemplo, null, const [
      EntradaAlimento(alimentoId: 'pechuga-pollo', cantidad: 200),
      EntradaReceta(recetaId: 'avena-banana', porciones: 1),
    ]);
    await tester.tap(find.text('Mi día'));
    await tester.pumpAndSettle();
    expect(find.text('Guardadas'), findsOneWidget);
    expect(find.text('Pechuga de pollo'), findsOneWidget);
    expect(find.textContaining('200 g'), findsOneWidget);
    expect(find.text('Comido hoy'), findsOneWidget);
    await tester.tap(find.text('La comí').first);
    await tester.pumpAndSettle();
    // El pollo pasó a lo comido; la avena sigue guardada.
    expect(find.text('La comí'), findsOneWidget);
    expect(find.text('Pechuga de pollo'), findsOneWidget);
    expect(find.text('200 g'), findsOneWidget);
    await _buscarNutriente(tester, 'Minerales', 'Magnesio');
    expect(find.text('Magnesio'), findsOneWidget);
    await _buscarNutriente(tester, 'Aminoácidos esenciales', 'Leucina');
    expect(find.text('Leucina'), findsOneWidget);
  });

  testWidgets('Mi día: tocar un nutriente sugiere alimentos y anota el elegido', (tester) async {
    await _iniciar(tester, perfilEjemplo, const {'leche-descremada': PreferenciaAlimento(motivo: Motivo.meCaeMal)});
    await tester.tap(find.text('Mi día'));
    await tester.pumpAndSettle();
    await _buscarNutriente(tester, 'Minerales', 'Calcio');
    await tester.tap(find.text('Calcio'));
    await tester.pumpAndSettle();
    expect(find.text('Te faltan 1000 mg para llegar a 1000.'), findsOneWidget);
    expect(find.text('Leche descremada'), findsNothing);
    await tester.tap(find.text('Más barato'));
    await tester.pumpAndSettle();
    await tester.tap(find.byWidgetPredicate((w) => '${w.key}'.contains('sugerencia-')).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Anotaste'), findsOneWidget);
    await tester.tap(find.text('Calcio'));
    await tester.pumpAndSettle();
    expect(find.text('Te faltan 1000 mg para llegar a 1000.'), findsNothing);
    expect(find.textContaining('Te faltan'), findsOneWidget);
  });

  testWidgets('Mi día: se busca un alimento en un nutriente y se ve en cuánto queda el día', (tester) async {
    await _iniciar(tester, perfilEjemplo);
    await tester.tap(find.text('Mi día'));
    await tester.pumpAndSettle();
    await _buscarNutriente(tester, 'Minerales', 'Calcio');
    await tester.tap(find.text('Calcio'));
    await tester.pumpAndSettle();
    Future<void> elegirLeche() async {
      await tester.enterText(find.byType(SearchBar), 'leche descremada');
      await tester.pumpAndSettle();
      expect(find.text('Más barato'), findsNothing);
      await tester.tap(find.byKey(const Key('sugerencia-leche-descremada')));
      await tester.pumpAndSettle();
      // Arranca en tazas; acá se escribe en ml.
      await tester.ensureVisible(find.byKey(const Key('medida-ml')));
      await tester.tap(find.byKey(const Key('medida-ml')));
      await tester.pumpAndSettle();
    }

    final por100 = catalogoDelArchivo().obtener('leche-descremada').nutrientes['calcio']!;
    int pct(double ml) => (por100 * ml / 100 / 1000 * 100).round();
    await elegirLeche();
    await tester.enterText(find.byType(TextField).last, '100');
    await tester.pumpAndSettle();
    expect(find.text('Aporta ${por100.round()} mg de calcio'), findsOneWidget);
    expect(find.text('Pasás de 0 % a ${pct(100)} %'), findsOneWidget);
    // Se actualiza al escribir, sin aceptar nada.
    await tester.enterText(find.byType(TextField).last, '200');
    await tester.pumpAndSettle();
    expect(find.text('${pct(200)} % de lo que necesitás en el día'), findsOneWidget);
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();
    // La segunda vez parte de lo ya anotado.
    await tester.tap(find.text('Calcio'));
    await tester.pumpAndSettle();
    await elegirLeche();
    await tester.enterText(find.byType(TextField).last, '100');
    await tester.pumpAndSettle();
    expect(find.text('Pasás de ${pct(200)} % a ${pct(300)} %'), findsOneWidget);
  });

  testWidgets('Mi día: un nutriente a limitar muestra dónde está, sin ofrecer anotarlo', (tester) async {
    await _iniciar(tester, perfilEjemplo);
    await tester.tap(find.text('Mi día'));
    await tester.pumpAndSettle();
    await _buscarNutriente(tester, 'Minerales', 'Sodio');
    await tester.tap(find.text('Sodio'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Conviene no pasar de 2300 mg'), findsOneWidget);
    expect(find.text('Más barato'), findsNothing);
    expect(find.textContaining('para anotarlo'), findsNothing);
  });

  testWidgets('Mi día: al agregar una receta se puede buscar', (tester) async {
    await _iniciar(tester, perfilEjemplo);
    await tester.tap(find.text('Mi día'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Agregar receta'), 300);
    await tester.tap(find.text('Agregar receta'));
    await tester.pumpAndSettle();
    expect(find.byType(SearchBar), findsOneWidget);
    await tester.enterText(find.byType(SearchBar), 'merluza al horno');
    await tester.pumpAndSettle();
    final merluza = find.text('Merluza al horno con arroz integral, chauchas y zanahoria');
    expect(merluza, findsOneWidget);
    expect(find.text('Dal de lentejas con espinaca y arroz integral'), findsNothing);
    await tester.enterText(find.byType(SearchBar), 'zzzz');
    await tester.pumpAndSettle();
    expect(find.text('Nada con eso todavía.'), findsOneWidget);
    await tester.enterText(find.byType(SearchBar), 'merluza al horno');
    await tester.pumpAndSettle();
    // Tocarla abre todo lo que se ve en Para vos; volver deja la búsqueda.
    await tester.tap(merluza);
    await tester.pumpAndSettle();
    expect(find.text('Cuánto de tu día cubre'), findsOneWidget);
    expect(find.textContaining('en el súper'), findsOneWidget);
    expect(find.byTooltip('Guardar para un día'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SearchBar), findsOneWidget);
    await tester.tap(merluza);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Una porción más'));
    await tester.pumpAndSettle();
    final kcal = tester.widget<FranjaNutrientes>(find.byType(FranjaNutrientes)).valores.first.$2;
    await tester.tap(find.text('Agregar al día'));
    await tester.pumpAndSettle();
    expect(find.byType(SearchBar), findsNothing);
    expect(merluza, findsOneWidget);
    expect(find.textContaining('2 porciones · versión para vos'), findsOneWidget);
    // Se anota lo mismo que se veía.
    expect(find.textContaining('${kcal.round()} kcal', findRichText: true), findsWidgets);
  });

  testWidgets('Mi día: el "+" agrega una receta sin abrirla', (tester) async {
    await _iniciar(tester, perfilEjemplo);
    await tester.tap(find.text('Mi día'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar receta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(SearchBar), 'merluza al horno');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Agregar sin abrir').first);
    await tester.pumpAndSettle();
    expect(find.byType(SearchBar), findsNothing);
    expect(find.textContaining('1 porción · versión para vos'), findsOneWidget);
  });

  testWidgets('Mi día: un alimento muestra macros, precio y nutrientes antes de agregarlo', (tester) async {
    await _iniciar(tester, perfilEjemplo);
    await tester.tap(find.text('Mi día'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar alimento'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(SearchBar), 'pechuga de pollo');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pechuga de pollo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('el kilo'), findsOneWidget);
    expect(find.textContaining('En 100 g, unos'), findsOneWidget);
    double kcal() => tester.widget<FranjaNutrientes>(find.byType(FranjaNutrientes)).valores.first.$2;
    final cada100 = kcal();
    await tester.enterText(find.byKey(const Key('cantidad-alimento')), '');
    await tester.pumpAndSettle();
    expect(tester.widget<BarraAgregar>(find.byType(BarraAgregar)).alAgregar, isNull);
    await tester.enterText(find.byKey(const Key('cantidad-alimento')), '250');
    await tester.pumpAndSettle();
    expect(kcal(), closeTo(cada100 * 2.5, 0.001));
    await tester.scrollUntilVisible(find.text('Magnesio'), 300,
        scrollable: find.descendant(of: find.byType(CustomScrollView).last, matching: find.byType(Scrollable)).first);
    await tester.tap(find.text('Agregar al día'));
    await tester.pumpAndSettle();
    expect(find.byType(SearchBar), findsNothing);
    expect(find.textContaining('250 g'), findsOneWidget);
  });

  testWidgets('Mi día: se anotan 2 huevos medianos sin pesar y se cambian después', (tester) async {
    await _iniciar(tester, perfilEjemplo);
    await tester.tap(find.text('Mi día'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar alimento'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(SearchBar), 'huevos');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Huevos'));
    await tester.pumpAndSettle();
    expect(find.textContaining('En 1 mediano (44 g)'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('cantidad-alimento')), '2');
    await tester.pumpAndSettle();
    final huevos = catalogoDelArchivo().obtener('huevos');
    expect(tester.widget<FranjaNutrientes>(find.byType(FranjaNutrientes)).valores.first.$2,
        closeTo(huevos.kcalPor100 * 0.88, 0.001));
    await tester.tap(find.text('Agregar al día'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('2 medianos (88 g)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('medida-grande')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2 grandes (100 g)'), findsOneWidget);
  });

  testWidgets('Mi día: sin perfil, el alimento muestra igual todos los nutrientes', (tester) async {
    await _iniciar(tester, null);
    await tester.tap(find.text('Mi día'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar alimento'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(SearchBar), 'pechuga de pollo');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pechuga de pollo'));
    await tester.pumpAndSettle();
    expect(find.text('Todos los nutrientes'), findsOneWidget);
    expect(find.text('Azúcares'), findsOneWidget);
    expect(find.textContaining('por ciento'), findsNothing);
  });

  testWidgets('Mi día sin datos del cuerpo pide completar el perfil', (tester) async {
    await _iniciar(tester, const Perfil(gastoBase: 2000));
    await tester.tap(find.text('Mi día'));
    await tester.pumpAndSettle();
    expect(find.text('Completar perfil'), findsOneWidget);
  });

  testWidgets('desde una receta se guarda en Mi día', (tester) async {
    eleccionesDePrueba = {'merienda': 'yogur-granola'};
    await _iniciar(tester, perfilEjemplo);
    await tester.scrollUntilVisible(find.text('Yogur con granola y frutillas'), 200);
    await tester.ensureVisible(find.text('Yogur con granola y frutillas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yogur con granola y frutillas'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Guardar para un día'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Guardada en Mi día.'), findsOneWidget);
  });

  testWidgets('las recetas con rinde muestran la receta entera al abrirlas', (tester) async {
    await _iniciar(tester, perfilEjemplo);
    await tester.tap(find.text('Explorar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(SearchBar), 'mousse');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mousse de chocolate'));
    await tester.pumpAndSettle();
    expect(find.text('4 porciones'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('95 g'), 200);
    expect(find.text('95 g'), findsOneWidget); // proteína de soja, como en la receta
    await tester.scrollUntilVisible(find.text('9 g'), 100);
    expect(find.text('9 g'), findsOneWidget); // cacao en vez de 20 g de chocolatada
  });

  testWidgets('cambiar el presupuesto desde Para vos cambia las recetas al momento', (tester) async {
    await _iniciar(tester, perfilEjemplo);
    expect(find.text('Más barata'), findsNothing);
    await tester.tap(find.text('Presupuesto'));
    await tester.pumpAndSettle();
    // Con $ 4.000 no hace falta abaratar: ya hay recetas que entran tal como están.
    await tester.tap(find.text('\$\u00A06.000'));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.text('Otro monto'))).pop();
    await tester.pumpAndSettle();
    expect(find.textContaining('\$\u00A06.000 al mes'), findsOneWidget);
    expect(find.text('Más barata'), findsWidgets);
  });

  testWidgets('el presupuesto del perfil se aplica sin tocar Guardar', (tester) async {
    await _iniciar(tester, perfilEjemplo);
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    final campo = find.widgetWithText(TextFormField, 'Para comida, por mes (opcional)');
    await tester.scrollUntilVisible(campo, 200, scrollable: find.byType(Scrollable).first);
    await tester.enterText(campo, '6000');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Para vos'));
    await tester.pumpAndSettle();
    expect(find.textContaining('\$\u00A06.000 al mes'), findsOneWidget);
    expect(find.text('Más barata'), findsWidgets);
  });

  testWidgets('cambiar las kcal en el perfil cambia Para vos sin tocar Guardar', (tester) async {
    await _iniciar(tester, perfilEjemplo);
    expect(find.text('2000 kcal'), findsOneWidget);
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    final campo = find.widgetWithText(TextFormField, 'Gasto diario');
    await tester.scrollUntilVisible(campo, 200, scrollable: find.byType(Scrollable).first);
    await tester.enterText(campo, '2500');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Para vos'));
    await tester.pumpAndSettle();
    // (2500 + 500) × 0,8
    expect(find.text('2400 kcal'), findsOneWidget);
    expect(find.textContaining('meta 600 kcal y '), findsOneWidget); // desayuno
  });

  testWidgets('Para vos muestra la proteína del día y de cada comida', (tester) async {
    await _iniciar(tester, perfilEjemplo);
    final proteina = macrosDe(perfilEjemplo).proteina;
    expect(find.text('y ${proteina.round()} g de proteína'), findsOneWidget);
    expect(find.text('meta 500 kcal y ${(proteina * 0.25).round()} g de proteína'), findsOneWidget);
  });

  testWidgets('Para vos muestra una receta por comida; los dados y la lista la cambian', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    eleccionesDePrueba = {'desayuno': 'avena-banana'};
    await _iniciar(tester, perfilEjemplo);
    expect(find.text('Avena con banana y mantequilla de maní'), findsOneWidget);
    expect(find.text('Avena cocida con manzana'), findsNothing);

    // La lista muestra todas las opciones del desayuno y se elige una.
    final lista = find.textContaining('Ver las ').first;
    await tester.tap(lista);
    await tester.pumpAndSettle();
    expect(find.text('Opciones para desayuno'), findsOneWidget);
    await tester.enterText(find.byType(SearchBar).last, 'avena manzana');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Avena cocida con manzana'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Avena cocida con manzana'));
    await tester.pumpAndSettle();
    expect(find.text('Avena cocida con manzana'), findsOneWidget);
    expect(find.text('Avena con banana y mantequilla de maní'), findsNothing);

    // Los dados siempre traen otra.
    await tester.tap(find.text('Otra').first);
    await tester.pumpAndSettle();
    expect(find.text('Avena cocida con manzana'), findsNothing);
  });

  testWidgets('las hojas y las listas no quedan debajo de los botones del teléfono', (tester) async {
    await tester.pumpWidget(ProviderScope(overrides: datosDePrueba(perfilEjemplo), child: const RecetasApp()));
    _bordeABorde(tester);
    await tester.pumpAndSettle();
    final alto = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    const botones = 126 / 2.625;

    await tester.tap(find.text('Presupuesto'));
    await tester.pumpAndSettle();
    final campo = tester.getRect(find.ancestor(of: find.text('Otro monto'), matching: find.byType(TextField)));
    expect(campo.bottom, lessThanOrEqualTo(alto - botones));
    Navigator.of(tester.element(find.text('Otro monto'))).pop();
    await tester.pumpAndSettle();

    // Una página abierta encima: lo último de la lista sube por encima de los botones.
    await tester.tap(find.byTooltip('Racha y logros').first);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -5000));
    await tester.pumpAndSettle();
    final ultimo = tester.getRect(find.text('Mes de cuchara').hitTestable().first);
    expect(ultimo.bottom, lessThanOrEqualTo(alto - botones));
  });
}

void _bordeABorde(WidgetTester tester) {
  // Un teléfono de borde a borde: 1080 x 2340 con 48 dp de botones virtuales.
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.625;
  tester.view.padding = const FakeViewPadding(top: 63, bottom: 126);
  tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 126);
  addTearDown(tester.view.reset);
}
