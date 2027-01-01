import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recetas/logic/analisis_dia.dart';
import 'package:recetas/logic/frecuentes.dart';
import 'package:recetas/logic/lista_compras.dart';
import 'package:recetas/logic/logros.dart';
import 'package:recetas/logic/plan.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/dia.dart';
import 'package:recetas/models/necesidad.dart';
import 'package:recetas/models/pais.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/models/receta.dart';
import 'package:recetas/state/alimentos_propios.dart';
import 'package:recetas/state/providers.dart';

import 'ayuda.dart';

/// Lo que se encontró usando la app todos los días (30/12/2026).

/// Miércoles a las 13: toca almorzar.
DateTime _ahora = DateTime(2026, 12, 30, 13);
const _hoy = '2026-12-30', _ayer = '2026-12-29', _manana = '2026-12-31';

const _mujer = Perfil(gastoBase: 1668, sexo: Sexo.mujer, edad: 32, pesoKg: 68, alturaCm: 165);
const _bowl = 'bowl-pollo-arroz';
const _nombreBowl = 'Bowl de pollo con arroz integral';

Future<ProviderContainer> _abrir(WidgetTester tester, PerfilEnMemoria repo) async {
  tester.view.physicalSize = const Size(500, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...datosDePrueba(null, null, null, null, null, null, null, repo),
      relojProvider.overrideWithValue(() => _ahora),
    ],
    child: const RecetasApp(),
  ));
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(RecetasApp)));
}

Future<void> _tocar(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _miDia(WidgetTester tester) async {
  await tester.tap(find.text('Mi día'));
  await tester.pumpAndSettle();
}

/// Vuelve al principio de la lista: lo de arriba no se arma si no se ve.
Future<void> _arriba(WidgetTester tester) async {
  await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 900));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    eleccionesDePrueba = {};
    _ahora = DateTime(2026, 12, 30, 13);
  });
  tearDown(() => paisActual = Pais.uruguay);

  testWidgets('se guarda una porción aunque la receta rinda más, y se puede guardar la olla', (tester) async {
    final c = await _abrir(tester, PerfilEnMemoria(_mujer));
    await tester.tap(find.text('Explorar'));
    await tester.pumpAndSettle();
    final receta = (await c.read(recetasProvider.future)).firstWhere((r) => r.rinde >= 4);
    await tester.enterText(find.byType(SearchBar), receta.titulo);
    await tester.pumpAndSettle();
    await tester.tap(find.text(receta.titulo).last);
    await tester.pumpAndSettle();
    expect(find.text('${receta.rinde} porciones'), findsOneWidget);
    Future<void> guardar(int mas) async {
      await tester.tap(find.byIcon(mas == 0 ? Icons.bookmark_add_outlined : Icons.bookmark_added));
      await tester.pumpAndSettle();
      for (var i = 0; i < mas; i++) {
        await tester.tap(find.byTooltip('Media porción más'));
      }
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();
    }

    await guardar(0);
    expect((c.read(diaProvider).value!.single as EntradaReceta).porciones, 1);

    // Ya está hoy: propone mañana, y Mi día queda como estaba.
    await guardar(2);
    expect(c.read(diaProvider).value, hasLength(1));
    expect((c.read(planProvider).value!['2026-12-31']!.single as EntradaReceta).porciones, greaterThan(1));
    expect(find.textContaining('Guardada para mañana'), findsOneWidget);
    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();
    expect(c.read(planProvider).value!['2026-12-31'] ?? const [], isEmpty);
  });

  testWidgets('desde Para vos se guarda para hoy, y "Otro día" la pasa', (tester) async {
    final c = await _abrir(tester, PerfilEnMemoria(_mujer));
    await _tocar(tester, find.text('Guardar en Mi día').first);
    final id = (c.read(diaProvider).value!.single as EntradaReceta).recetaId;
    await tester.tap(find.text('Otro día'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('guardar-2027-01-01')));
    await _tocar(tester, find.byKey(const Key('comida-cena')));
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(c.read(diaProvider).value, isEmpty);
    final e = c.read(planProvider).value!['2027-01-01']!.single as EntradaReceta;
    expect((e.recetaId, e.comida), (id, TipoComida.cena));
    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();
    expect(c.read(diaProvider).value, hasLength(1));
    expect(c.read(planProvider).value!['2027-01-01'] ?? const [], isEmpty);
  });

  test('una receta puede contar como otra comida', () async {
    const e = EntradaReceta(recetaId: _bowl, comida: TipoComida.cena);
    expect((EntradaDia.fromJson(e.toJson()) as EntradaReceta).comida, TipoComida.cena);
    expect(e.copyWith(porciones: 2).conMetas(500, 30).comida, TipoComida.cena);
    expect(comidasAnotadas([e], {_bowl: TipoComida.almuerzo}), {TipoComida.cena});
    expect(comidasAnotadas([e.conComida(null)], {_bowl: TipoComida.almuerzo}), {TipoComida.almuerzo});
  });

  testWidgets('al tocar una receta anotada se cambia de comida', (tester) async {
    final c = await _abrir(
        tester, PerfilEnMemoria(_mujer, null, const [], {
      _hoy: [const EntradaReceta(recetaId: _bowl)],
    }));
    await _miDia(tester);
    await _tocar(tester, find.text('Bowl de pollo con arroz integral'));
    await _tocar(tester, find.byKey(const Key('comida-cena')));
    await tester.tap(find.widgetWithText(FilledButton, 'Listo'));
    await tester.pumpAndSettle();
    expect(c.read(diarioProvider).value![_hoy]!.single.comida, TipoComida.cena);
    expect(find.textContaining('Cena'), findsWidgets);
  });

  testWidgets('si el presupuesto cambia un ingrediente, se aclara junto al nombre', (tester) async {
    final c = await _abrir(tester, PerfilEnMemoria(_mujer.conPresupuesto(4500), null, const [
      EntradaReceta(recetaId: _bowl),
    ]));
    await _miDia(tester);
    await c.read(catalogoProvider.future);
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp('^Con .* en vez de ')), findsOneWidget);
  });

  testWidgets('"La comí" con varias porciones pregunta cuántas y deja el resto', (tester) async {
    final c = await _abrir(tester, PerfilEnMemoria(_mujer, null, [const EntradaReceta(recetaId: _bowl, porciones: 4)]));
    await _miDia(tester);
    await tester.tap(find.text('La comí'));
    await tester.pumpAndSettle();
    expect(find.text('¿Cuánto comiste?'), findsOneWidget);
    await tester.tap(find.text('Anotar'));
    await tester.pumpAndSettle();
    double comidas() => c.read(diarioProvider).value![_hoy]!.cast<EntradaReceta>().fold(0, (s, e) => s + e.porciones);
    double guardadas() => c.read(diaProvider).value!.cast<EntradaReceta>().fold(0, (s, e) => s + e.porciones);
    expect(comidas(), 1);
    expect(guardadas(), 3);

    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();
    expect(c.read(diarioProvider).value![_hoy], isNull);
    expect(guardadas(), 4);
    expect(c.read(diaProvider).value, hasLength(1));
  });

  testWidgets('con la app abierta a medianoche, Mi día pasa a hoy y trae lo planificado', (tester) async {
    final repo = PerfilEnMemoria(_mujer, null, null, {
      _hoy: [const EntradaAlimento(alimentoId: 'banana', cantidad: 118)],
    })..plan = {
        _manana: [const EntradaReceta(recetaId: _bowl)],
      };
    final c = await _abrir(tester, repo);
    await _miDia(tester);
    expect(find.text('Banana'), findsOneWidget);
    expect(find.text('1 comida planificada para los próximos días.'), findsOneWidget);

    _ahora = DateTime(2026, 12, 31, 0, 1);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text('Banana'), findsNothing);
    expect(find.text(_nombreBowl), findsOneWidget);
    expect(c.read(planProvider).value, isEmpty);
    expect((repo.dia.single as EntradaReceta).recetaId, _bowl);
  });

  testWidgets('Para vos dice lo que queda del día', (tester) async {
    final c = await _abrir(tester, PerfilEnMemoria(_mujer));
    expect(find.text('Tu meta de hoy'), findsOneWidget);
    await c.read(diarioProvider.notifier).agregar(_hoy, const EntradaAlimento(alimentoId: 'pechuga-pollo', cantidad: 200));
    await tester.pumpAndSettle();
    expect(find.text('Te quedan'), findsOneWidget);
    await c.read(diarioProvider.notifier).agregar(_hoy, const EntradaAlimento(alimentoId: 'pechuga-pollo', cantidad: 5000));
    await tester.pumpAndSettle();
    expect(find.text('Pasaste tu meta por'), findsOneWidget);
    expect(find.text('y llegaste a tu proteína'), findsOneWidget);
  });

  testWidgets('un alimento suelto cuenta como la comida de la hora, y se puede cambiar', (tester) async {
    final c = await _abrir(tester, PerfilEnMemoria(_mujer));
    await _miDia(tester);
    await _tocar(tester, find.text('Agregar alimento'));
    await tester.enterText(find.byType(SearchBar), 'banana');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Agregar sin abrir').first);
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(find.byKey(const Key('comida-almuerzo'))).selected, isTrue);
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();
    EntradaAlimento anotado() => c.read(diarioProvider).value![_hoy]!.single as EntradaAlimento;
    expect(anotado().comida, TipoComida.almuerzo);
    await _arriba(tester);
    expect(find.textContaining('· Almuerzo'), findsOneWidget);
    await tester.tap(find.text('Para vos'));
    await tester.pumpAndSettle();
    expect(find.text('1/4'), findsOneWidget);

    await _miDia(tester);
    await _arriba(tester);
    await _tocar(tester, find.textContaining('· Almuerzo'));
    await _tocar(tester, find.byKey(const Key('comida-ninguna')));
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();
    expect(anotado().comida, isNull);
  });

  test('la comida de un alimento se guarda, y lo anotado antes no la tiene', () {
    const e = EntradaAlimento(alimentoId: 'banana', cantidad: 100, comida: TipoComida.merienda);
    expect((EntradaDia.fromJson(e.toJson()) as EntradaAlimento).comida, TipoComida.merienda);
    final vieja = EntradaDia.fromJson({'tipo': 'alimento', 'alimento': 'banana', 'cantidad': 100});
    expect((vieja as EntradaAlimento).comida, isNull);
    expect(comidasAnotadas([e, vieja], const {}), {TipoComida.merienda});
  });

  test('lo que más se anota va primero, con la última cantidad', () {
    EntradaAlimento a(String id, double g) => EntradaAlimento(alimentoId: id, cantidad: g);
    final diario = {
      '2026-08-01': [for (var i = 0; i < 9; i++) a('sal', 1)], // hace mucho: no cuenta
      '2026-12-27': [a('banana', 100), a('huevos', 50)],
      '2026-12-28': [a('banana', 120), a('leche-descremada', 200)],
    };
    final f = alimentosFrecuentes(diario, DateTime(2026, 12, 30));
    expect([for (final e in f) e.alimentoId], ['banana', 'leche-descremada', 'huevos']);
    expect(f.first.cantidad, 120);
  });

  testWidgets('lo de siempre se anota de un toque, y se repite lo de ayer', (tester) async {
    final c = await _abrir(
      tester,
      PerfilEnMemoria(_mujer, null, null, {
        _ayer: [
          const EntradaAlimento(alimentoId: 'banana', cantidad: 118, comida: TipoComida.desayuno),
          const EntradaReceta(recetaId: _bowl, metaKcal: 500),
          const EntradaAlimento(alimentoId: 'huevos', cantidad: 100, comida: TipoComida.cena),
        ],
      }),
    );
    await _miDia(tester);
    await _tocar(tester, find.text('Repetir lo de ayer'));
    // A las 13 vienen tildados el desayuno y el almuerzo; la cena no.
    List<bool?> tildados() => [for (final t in tester.widgetList<CheckboxListTile>(find.byType(CheckboxListTile))) t.value];
    expect(tildados(), [true, true, false]);
    await tester.tap(find.text('Anotar en hoy'));
    await tester.pumpAndSettle();
    final anotadas = c.read(diarioProvider).value![_hoy]!;
    expect(anotadas, hasLength(2));
    expect((anotadas[1] as EntradaReceta).metaKcal, isNot(500)); // la meta es la de hoy
    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();
    expect(c.read(diarioProvider).value![_hoy], isNull);

    await _tocar(tester, find.text('Agregar alimento'));
    expect(find.text('Lo que más anotás'), findsOneWidget);
    await tester.tap(find.descendant(
      of: find.byKey(const Key('frecuente-banana')),
      matching: find.byTooltip('Agregar lo mismo que la última vez'),
    ));
    await tester.pumpAndSettle();
    final e = c.read(diarioProvider).value![_hoy]!.single as EntradaAlimento;
    expect((e.cantidad, e.comida), (118, TipoComida.almuerzo));
  });

  testWidgets('quitar algo del día se puede deshacer, y vuelve a su lugar', (tester) async {
    final c = await _abrir(
      tester,
      PerfilEnMemoria(_mujer, null, null, {
        _hoy: [
          const EntradaAlimento(alimentoId: 'banana', cantidad: 118),
          const EntradaAlimento(alimentoId: 'huevos', cantidad: 100),
        ],
      }),
    );
    await _miDia(tester);
    await _tocar(tester, find.text('Banana'));
    await tester.tap(find.text('Quitar del día'));
    await tester.pumpAndSettle();
    expect(c.read(diarioProvider).value![_hoy], hasLength(1));
    expect(find.text('Quitaste banana.'), findsOneWidget);
    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();
    expect([for (final e in c.read(diarioProvider).value![_hoy]!) (e as EntradaAlimento).alimentoId], ['banana', 'huevos']);
  });

  group('lo tildado de la lista de compras', () {
    Future<Set<String>> tengo(String? fecha) async {
      final repo = PerfilEnMemoria(_mujer)
        ..tengo = {'banana'}
        ..fechaTengo = fecha;
      final c = ProviderContainer(overrides: [
        repositorioPerfilProvider.overrideWithValue(repo),
        hoyProvider.overrideWithValue(DateTime(2026, 12, 30)),
      ]);
      addTearDown(c.dispose);
      return c.read(tengoProvider.future);
    }

    test('dura una semana', () async {
      expect(await tengo('2026-12-24'), {'banana'});
      expect(await tengo('2026-12-23'), isEmpty);
      expect(await tengo(null), isEmpty);
    });
  });

  group('la semana planificada', () {
    test('completar no toca lo elegido ni lo ya comido, y no repite', () async {
      final repo = PerfilEnMemoria(_mujer);
      final c = ProviderContainer(overrides: datosDePrueba(null, null, null, null, null, null, null, repo));
      addTearDown(c.dispose);
      final recetas = await c.read(recetasProvider.future);
      final tipos = {for (final r in recetas) r.id: r.tipoComida};
      final sub = c.listen(recetasParaPlanificarProvider.future, (_, _) {});
      final porComida = await sub.read();
      final semana = completarSemana(
        {
          _hoy: const [],
          _manana: [const EntradaReceta(recetaId: _bowl)],
          '2027-01-01': const [],
        },
        porComida: porComida,
        tipos: tipos,
        yaHechas: {
          _hoy: {TipoComida.desayuno, TipoComida.almuerzo},
        },
        azar: Random(1),
      );
      List<TipoComida> comidas(String f) => [for (final e in semana[f]!) tipos[(e as EntradaReceta).recetaId]!];
      expect(comidas(_hoy), [TipoComida.merienda, TipoComida.cena]);
      expect((semana[_manana]!.first as EntradaReceta).recetaId, _bowl);
      expect(comidas(_manana).where((t) => t == TipoComida.almuerzo), hasLength(1));
      expect(comidas('2027-01-01').toSet(), comidasPrincipales.toSet());
      final todas = [for (final d in semana.values) for (final e in d) (e as EntradaReceta).recetaId];
      expect(todas.toSet(), hasLength(todas.length));
    });

    test('la lista de compras suma cada día una vez', () {
      final catalogo = catalogoDelArchivo();
      final items = armarListaCompras(
        [
          [Consumo(catalogo.obtener('banana'), 100)],
          [Consumo(catalogo.obtener('banana'), 100)],
        ],
        yaComidas: [
          [Consumo(catalogo.obtener('pechuga-pollo'), 200)],
        ],
        dias: 7,
        planificados: true,
      );
      expect(items.single.cantidad, 200);
      expect(items.single.dias, 7); // para avisar lo que vence antes
    });

    testWidgets('se completa, se deshace y arma la compra', (tester) async {
      final repo = PerfilEnMemoria(_mujer);
      final c = await _abrir(tester, repo);
      await _miDia(tester);
      await tester.tap(find.text('Tu semana'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Completar por mí'));
      await tester.pumpAndSettle();
      expect(repo.plan, hasLength(6));
      expect(repo.plan.values.every((d) => d.length == 4), isTrue);
      expect(repo.dia, hasLength(3)); // hoy, sin el desayuno: ya pasó
      await tester.tap(find.text('Deshacer'));
      await tester.pumpAndSettle();
      expect(repo.plan, isEmpty);
      expect(repo.dia, isEmpty);

      await tester.tap(find.byKey(const Key('agregar-$_manana')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(SearchBar).last, _nombreBowl);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Agregar sin abrir').first);
      await tester.pumpAndSettle();
      expect(repo.plan.keys, [_manana]);
      await tester.tap(find.text('Lista de compras'));
      await tester.pumpAndSettle();
      expect(find.text('Hay 5 días sin nada elegido.'), findsOneWidget);
      final consumos = (await c.read(consumosDelPlanProvider.future))[_manana]!;
      expect(find.textContaining('${consumos.single.where((x) => x.cantidad > 0 && x.alimento.grupo != 'agua').length} cosas'), findsOneWidget);
    });
  });

  testWidgets('avisa si algo ya elegido no va con una alergia', (tester) async {
    await _abrir(
      tester,
      PerfilEnMemoria(
        const Perfil(gastoBase: 1668, sexo: Sexo.mujer, edad: 32, pesoKg: 68, necesidades: {Necesidad.sinHuevo}),
        null,
        [const EntradaReceta(recetaId: 'tortilla-espinaca'), const EntradaReceta(recetaId: _bowl)],
      )..plan = {
          _manana: [const EntradaReceta(recetaId: 'tortilla-espinaca', porciones: 2)],
        },
    );
    await _miDia(tester);
    final aviso = find.text('No va con lo que necesitás');
    expect(aviso, findsOneWidget);
    await tester.tap(find.text('Tu semana'));
    await tester.pumpAndSettle();
    expect(aviso, findsNWidgets(2));
  });

  testWidgets('las favoritas se marcan en la receta y se filtran en Explorar', (tester) async {
    final repo = PerfilEnMemoria(_mujer);
    await _abrir(tester, repo);
    await tester.tap(find.text('Explorar'));
    await tester.pumpAndSettle();
    await _tocar(tester, find.widgetWithText(FilterChip, 'Favoritas'));
    expect(find.text('Todavía no tenés favoritas.'), findsOneWidget);
    await _tocar(tester, find.widgetWithText(FilterChip, 'Favoritas'));
    await tester.enterText(find.byType(SearchBar), _nombreBowl);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining(_nombreBowl).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Marcar como favorita'));
    await tester.pumpAndSettle();
    expect(repo.favoritas, {_bowl});
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(SearchBar), '');
    await tester.pumpAndSettle();
    await _tocar(tester, find.widgetWithText(FilterChip, 'Favoritas'));
    expect(find.textContaining(_nombreBowl), findsOneWidget);
  });

  testWidgets('modo cocina: pantalla prendida y todo se tilda', (tester) async {
    final llamadas = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('cuchara/apps'), (m) async {
      if (m.method == 'pantallaEncendida') llamadas.add(m.arguments);
      return null;
    });
    await _abrir(tester, PerfilEnMemoria(_mujer, null, [const EntradaReceta(recetaId: _bowl)]));
    await _miDia(tester);
    await tester.tap(find.text(_nombreBowl));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cocinar'));
    await tester.pumpAndSettle();
    expect(llamadas, [true]);
    // Cada paso dice cuánto va, sin volver a la lista.
    expect(find.textContaining(RegExp(r'^1\. Hervir el arroz integral \(\d+ g\)'), skipOffstage: false), findsOneWidget);
    await _tocar(tester, find.byKey(const Key('cocina-i0')));
    // Salir y volver no pierde lo tildado.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(llamadas, [true, false]);
    await tester.tap(find.text('Cocinar'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('en el diario se elige el día en un calendario', (tester) async {
    await _abrir(
      tester,
      PerfilEnMemoria(_mujer, null, null, {
        '2026-11-05': [const EntradaAlimento(alimentoId: 'banana', cantidad: 118)],
      }),
    );
    await _miDia(tester);
    await tester.tap(find.byTooltip('Diario'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hoy').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mes anterior'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dia-2026-11-05')));
    await tester.pumpAndSettle();
    expect(find.text('jue 5 nov'), findsOneWidget);
    expect(find.text('Banana'), findsOneWidget);
  });

  group('un alimento propio', () {
    testWidgets('se carga por porción, se anota y se borra sin romper lo anotado', (tester) async {
      final repo = PerfilEnMemoria(_mujer);
      final c = await _abrir(tester, repo);
      await _miDia(tester);
      await _tocar(tester, find.text('Agregar alimento'));
      await tester.enterText(find.byType(SearchBar), 'zzbarrita');
      await tester.pumpAndSettle();
      await tester.tap(find.text('¿No está? Cargalo vos'));
      await tester.pumpAndSettle();
      expect(find.text('Zzbarrita'), findsOneWidget);
      await tester.tap(find.text('Guardar alimento'));
      await tester.pumpAndSettle();
      expect(find.text('Copialo del paquete; si no tiene, poné 0'), findsWidgets);

      Future<void> poner(String campo, String valor) async {
        await tester.ensureVisible(find.byKey(Key('propio-$campo')));
        await tester.enterText(find.byKey(Key('propio-$campo')), valor);
        await tester.pumpAndSettle();
      }

      await poner('para', '40');
      await poner('energia', '640'); // los kJ
      await poner('proteina', '8');
      await poner('carbohidratos', '16');
      await poner('grasa', '6');
      expect(find.textContaining('darían unas 150 kcal'), findsOneWidget);
      await poner('energia', '150');
      expect(find.textContaining('darían unas'), findsNothing);
      await tester.tap(find.text('Guardar alimento'));
      await tester.pumpAndSettle();

      // Queda abierto para anotar una porción.
      expect(find.text('En 1 porción (40 g).'), findsOneWidget);
      await tester.tap(find.text('Agregar al día'));
      await tester.pumpAndSettle();
      final propio = repo.alimentosPropios.single;
      expect(propio['kcalPor100'], closeTo(375, 0.01));
      expect((await c.read(comidoHoyProvider.future)).kcal, closeTo(150, 0.01));

      await c.read(alimentosPropiosProvider.notifier)
          .guardar(AlimentoPropio(c.read(alimentosPropiosProvider).value!.single.alimento, oculto: true));
      await tester.pumpAndSettle();
      await _arriba(tester);
      expect(find.text('Zzbarrita'), findsOneWidget); // en el día sigue
      expect(repo.alimentosPropios.single['oculto'], isTrue);
      await _tocar(tester, find.text('Agregar alimento'));
      await tester.enterText(find.byType(SearchBar), 'zzbarrita');
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, 'Zzbarrita'), findsNothing);
    });

    test('se guarda y se lee igual', () {
      final a = AlimentoPropio.nuevo(
          id: 'propio-1', nombre: 'Yogur de coco', unidad: 'ml', kcal: 80, proteina: 3, carbohidratos: 9, grasa: 3, porcion: 200);
      final b = AlimentoPropio.fromJson(a.toJson());
      expect(b.toJson(), a.toJson());
      expect(b.alimento.esPropio, isTrue);
      expect(b.alimento.medidaInicial!.gramos, 200);
    });
  });
}
