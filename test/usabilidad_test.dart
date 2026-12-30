import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/logic/a_gusto.dart';
import 'package:recetas/logic/analisis_dia.dart';
import 'package:recetas/logic/calculo_calorico.dart';
import 'package:recetas/logic/lista_compras.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/dia.dart';
import 'package:recetas/models/pais.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/state/providers.dart';

import 'ayuda.dart';

/// Lo que se encontró usando la app como alguien que la abre por primera vez
/// (30/12/2026).
Future<ProviderContainer> _abrir(WidgetTester tester, Perfil? perfil, {List<EntradaDia>? dia}) async {
  tester.view.physicalSize = const Size(500, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: datosDePrueba(perfil, null, dia), child: const RecetasApp()));
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(RecetasApp)));
}

Future<void> _tocar(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

const _mujer = Perfil(gastoBase: 1668, sexo: Sexo.mujer, edad: 32, pesoKg: 68, alturaCm: 165);

void main() {
  setUp(() => eleccionesDePrueba = {});
  tearDown(() => paisActual = Pais.uruguay);

  group('gasto según la actividad', () {
    Perfil con(Actividad a, {double? extra}) => Perfil(
        gastoBase: 1668, sexo: Sexo.mujer, edad: 32, pesoKg: 68, alturaCm: 165, actividad: a, gastoExtraPuesto: extra);

    test('más actividad, más calorías', () {
      final metas = [for (final a in Actividad.values) metaDiaria(con(a))];
      expect(metas.first, 1668);
      for (var i = 1; i < metas.length; i++) {
        expect(metas[i], greaterThan(metas[i - 1]));
      }
      expect(con(Actividad.resistencia).gastoExtra, inInclusiveRange(200, 400));
    });

    test('un gasto extra puesto o medido reemplaza a la estimación, también si es 0', () {
      expect(metaDiaria(con(Actividad.resistencia, extra: 100)), 1768);
      expect(con(Actividad.resistencia).conGastoExtra(0).gastoExtra, 0); // Health Connect, sin entrenar hoy
    });

    test('se guarda si lo puso la persona; el 0 de versiones viejas era un campo vacío', () {
      expect(Perfil.fromJson(con(Actividad.fuerza).toJson()).gastoExtraPuesto, isNull);
      expect(Perfil.fromJson(con(Actividad.fuerza, extra: 0).toJson()).gastoExtraPuesto, 0);
      const vieja = {'gastoBase': 2000, 'gastoExtra': 0, 'actividad': 'fuerza'};
      expect(Perfil.fromJson(vieja).gastoExtraPuesto, isNull);
      expect(Perfil.fromJson({...vieja, 'gastoExtra': 300}).gastoExtra, 300);
      // La balanza ya corrigió la meta: sumar además la actividad la contaría dos veces.
      expect(Perfil.fromJson({...vieja, 'ajusteKcal': 150}).gastoExtra, 0);
    });
  });

  testWidgets('la bienvenida arma el perfil sin preguntar las kcal', (tester) async {
    final c = await _abrir(tester, null);
    // Mirar Perfil antes no lo deja vacío después.
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Para vos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Empezar'));
    await tester.pumpAndSettle();
    final seguir = find.widgetWithText(FilledButton, 'Seguir');
    expect(tester.widget<FilledButton>(seguir).onPressed, isNull); // primero hay que elegir
    await _tocar(tester, find.text('Bajar de peso'));
    await _tocar(tester, seguir);

    // Sin datos no sigue y dice qué falta.
    await _tocar(tester, seguir);
    expect(find.text('Entre 14 y 100 años'), findsOneWidget);
    expect(find.textContaining('Elegí una opción'), findsOneWidget);
    await _tocar(tester, find.text('Mujer'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Edad'), '32');
    await tester.enterText(find.widgetWithText(TextFormField, 'Peso'), '68');
    await tester.enterText(find.widgetWithText(TextFormField, 'Altura'), '165');
    await tester.pumpAndSettle();
    expect(find.textContaining('Entre '), findsNothing);
    await _tocar(tester, seguir);
    await _tocar(tester, find.text('Moderada'));
    await _tocar(tester, seguir);

    // Atrás vuelve un paso, sin perder lo elegido.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Paso 3 de 4'), findsOneWidget);
    await _tocar(tester, seguir);

    await _tocar(tester, find.text('Vegetariana'));
    await _tocar(tester, find.text('Ver mis recetas'));
    final p = c.read(perfilProvider).value!;
    expect(p.gastoBase, 1668);
    expect(p.gastoExtra, greaterThan(0));
    expect(p.objetivo, Objetivo.bajar);
    expect(p.necesidades, isNotEmpty);
    expect(find.text('Tu meta de hoy'), findsOneWidget);

    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    for (final (campo, valor) in [('Edad', '32'), ('Peso', '68'), ('Altura', '165'), ('Gasto diario', '1668')]) {
      expect(tester.widget<TextFormField>(find.widgetWithText(TextFormField, campo)).controller!.text, valor);
    }
    // Abrir Perfil no cambia lo guardado.
    await tester.pump(const Duration(seconds: 1));
    expect(c.read(perfilProvider).value!.toJson(), p.toJson());
  });

  testWidgets('Guardar sin datos lleva al que falta, y el error se borra al completarlo', (tester) async {
    final c = await _abrir(tester, null);
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    await _tocar(tester, find.text('Guardar y ver mis recetas'));
    expect(find.text('Falta completar o corregir un dato.'), findsOneWidget);
    expect(find.textContaining('poné cuántas kcal').hitTestable(), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Gasto diario'), '2000');
    await tester.pumpAndSettle();
    expect(find.textContaining('poné cuántas kcal'), findsNothing);
    await _tocar(tester, find.text('Guardar y ver mis recetas'));
    expect(c.read(perfilProvider).value!.gastoBase, 2000);
  });

  testWidgets('desde Mi día se abre la receta, y desde ahí se saca o se vuelve a guardar', (tester) async {
    final c = await _abrir(tester, _mujer, dia: [const EntradaReceta(recetaId: 'bowl-pollo-arroz', porciones: 2)]);
    await tester.tap(find.text('Mi día'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bowl de pollo con arroz integral'));
    await tester.pumpAndSettle();
    expect(find.text('Ingredientes'), findsOneWidget);
    expect(find.text('2 porciones'), findsOneWidget);

    // Ya está guardada: el botón lo muestra, y tocarlo la saca.
    await tester.tap(find.byTooltip('Guardada en Mi día'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sacar de Mi día'));
    await tester.pumpAndSettle();
    expect(c.read(diaProvider).value, isEmpty);
    await tester.tap(find.byTooltip('Guardar para un día'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(c.read(diaProvider).value, hasLength(1));
    expect(find.byTooltip('Guardar para un día'), findsNothing);
  });

  testWidgets('en Explorar la receta se abre ajustada al perfil', (tester) async {
    await _abrir(tester, _mujer);
    await tester.tap(find.text('Explorar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(SearchBar), 'bowl de pollo con arroz integral');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bowl de pollo con arroz integral').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Para tu meta de'), findsOneWidget);
  });

  testWidgets('Atrás vuelve a Para vos antes de cerrar la app', (tester) async {
    await _abrir(tester, _mujer);
    await tester.tap(find.text('Explorar'));
    await tester.pumpAndSettle();
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Tu meta de hoy'), findsOneWidget);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 0);
  });

  testWidgets('Mi día pliega las vitaminas y se abren al tocarlas', (tester) async {
    await _abrir(tester, _mujer);
    await tester.tap(find.text('Mi día'));
    await tester.pumpAndSettle();
    expect(find.text('Fibra'), findsOneWidget);
    expect(find.text('Vitamina A'), findsNothing);
    await tester.scrollUntilVisible(find.text('Vitaminas'), 200, scrollable: find.byType(Scrollable).last);
    await _tocar(tester, find.text('Vitaminas'));
    expect(find.text('Vitamina A'), findsOneWidget);
  });

  test('lo que ya se comió no se compra para hoy, pero sí para los días que siguen', () {
    final catalogo = catalogoDelArchivo();
    final banana = [Consumo(catalogo.obtener('banana'), 100)];
    final pollo = [Consumo(catalogo.obtener('pechuga-pollo'), 200)];
    Map<String, double> lista(int dias) => {
          for (final i in armarListaCompras([banana], yaComidas: [pollo], dias: dias)) i.alimento.id: i.cantidad,
        };
    expect(lista(1), {'banana': 100});
    expect(lista(3), {'banana': 300, 'pechuga-pollo': 400});
  });

  group('lo que va a gusto', () {
    test('lo suelto en los pasos se nombra; lo que ya es ingrediente, no', () {
      final catalogo = catalogoDelArchivo();
      final recetas = parsearRecetas(File('assets/recetas.json').readAsStringSync(), catalogo);
      final atun = recetas.firstWhere((r) => r.titulo == 'Pan integral con atún y tomate');
      expect(aGustoDe(atun), ['limón', 'pimienta']);
      for (final r in recetas) {
        final ids = {for (final i in r.ingredientes) i.alimento.id};
        final a = aGustoDe(r);
        if (ids.contains('ajo')) expect(a, isNot(contains('ajo')), reason: r.titulo);
        if (ids.contains('sal')) expect(a, isNot(contains('sal')), reason: r.titulo);
      }
    });

    test('en Brasil sale igual, con los nombres de allá', () {
      paisActual = Pais.brasil;
      final recetas = parsearRecetas(File('assets/recetas.json').readAsStringSync(), catalogoDelArchivo(Pais.brasil),
          contenidoDelArchivo(Pais.brasil));
      final conAjo = recetas.where((r) => aGustoDe(r).contains('alho'));
      expect(conAjo.length, greaterThan(150));
    });
  });
}
