import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recetas/logic/calculo_calorico.dart';
import 'package:recetas/logic/gasto_real.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/dia.dart';
import 'package:recetas/models/diario.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/models/peso.dart';
import 'package:recetas/models/receta.dart';
import 'package:recetas/state/providers.dart';

import 'ayuda.dart';

final hoy = DateTime(2026, 12, 21);
DateTime dia(int hace) => DateTime(hoy.year, hoy.month, hoy.day - hace);

/// Tres semanas de pesadas diarias, a [porSemana] kg por semana.
List<RegistroPeso> pesadas(double porSemana, {double desde = 75}) =>
    [for (var i = 21; i >= 0; i--) RegistroPeso(fecha: dia(i), kg: desde + porSemana * (21 - i) / 7)];

List<EntradaDia> comio(double kcal, {Set<TipoComida> sin = const {}}) => [
      for (final t in [TipoComida.desayuno, TipoComida.almuerzo, TipoComida.cena])
        if (!sin.contains(t)) EntradaAlimento(alimentoId: 'arroz-blanco', cantidad: 100, comida: t, kcal: kcal / (3 - sin.length)),
    ];

Diario diarioDe(int dias, double kcal) => {for (var i = 1; i <= dias; i++) claveFecha(dia(i)): comio(kcal)};

GastoReal calcular(Diario d, List<RegistroPeso> p, {Map<String, bool> respuestas = const {}, Perfil perfil = perfilEjemplo}) =>
    calcularGastoReal(diario: d, respuestas: respuestas, tipos: const {}, pesadas: p, perfil: perfil, hoy: hoy);

void main() {
  setUp(() => eleccionesDePrueba = {});

  group('gasto real', () {
    test('comer 2000 y bajar 0,25 kg por semana es gastar 2275', () {
      final g = calcular(diarioDe(15, 2000), pesadas(-0.25));
      expect(g.kcal, closeTo(2275, 0.5));
      expect(g.diasCompletos, 15);
    });

    test('hacen falta 12 días completos y las pesadas', () {
      expect(calcular(diarioDe(11, 2000), pesadas(0)).kcal, isNull);
      expect(calcular(diarioDe(12, 2000), pesadas(0)).kcal, closeTo(2000, 0.5));
      expect(calcular(diarioDe(21, 2000), pesadas(0).take(5).toList()).kcal, isNull);
    });

    test('hoy y los días de hace más de tres semanas no cuentan', () {
      final d = {...diarioDe(12, 2000), claveFecha(hoy): comio(9000), claveFecha(dia(22)): comio(9000)};
      expect(calcular(d, pesadas(0)).kcal, closeTo(2000, 0.5));
    });

    test('un día a medio anotar no cuenta hasta que se dice que está todo', () {
      final ayer = claveFecha(dia(1));
      final d = {...diarioDe(14, 2000), ayer: comio(1400, sin: {TipoComida.desayuno})};
      var g = calcular(d, pesadas(0));
      expect(g.dudosos, [dia(1)]);
      expect(g.diasCompletos, 13);
      expect(g.kcal, closeTo(2000, 0.5));
      g = calcular(d, pesadas(0), respuestas: {ayer: true});
      expect(g.dudosos, isEmpty);
      expect(g.diasCompletos, 14);
      g = calcular(d, pesadas(0), respuestas: {ayer: false});
      expect(g.dudosos, isEmpty);
      expect(g.diasCompletos, 13);
    });

    test('las tres comidas con muy pocas kcal también son dudosas', () {
      expect(estadoDelDia(comio(500), tipos: const {}, meta: 2000), DiaAnotado.dudoso);
      expect(estadoDelDia(comio(1000), tipos: const {}, meta: 2000), DiaAnotado.completo);
    });

    test('lo anotado sin kcal guardadas no cuenta ni se pregunta', () {
      const vieja = [EntradaAlimento(alimentoId: 'arroz-blanco', cantidad: 100, comida: TipoComida.almuerzo)];
      expect(estadoDelDia(vieja, tipos: const {}, meta: 2000, respuesta: true), DiaAnotado.noCuenta);
    });

    test('si da menos que el gasto en reposo, no se usa', () {
      final g = calcular(diarioDe(15, 1100), pesadas(0), respuestas: {for (var i = 1; i < 16; i++) claveFecha(dia(i)): true});
      expect(g.noCierra, isTrue);
      expect(g.kcal, isNull);
    });
  });

  group('ajuste de la meta', () {
    // Meta sin ajuste 2000: (2000 + 500) × 0,8. Busca bajar 0,375 kg por semana, 412 kcal.
    double ajuste(double gasto, {Perfil perfil = perfilEjemplo}) =>
        ajusteConGasto(perfil: perfil, gasto: gasto, gastoExtra: perfil.gastoExtra, pesoKg: 75);

    test('deja la meta en el gasto menos lo del ritmo', () {
      expect(ajuste(2550), 140); // 2550 − 412 − 2000
      expect(ajuste(2440), 0); // menos de 50 de diferencia
    });

    test('de a 200 por semana, 500 en total y sin pasar el mínimo', () {
      expect(ajuste(3500), 200);
      expect(ajuste(3500, perfil: perfilEjemplo.conPeso(ajusteKcal: 400)), 500);
      expect(ajuste(1900), -100); // 1600 sin entrenar; no baja de 1500
      expect(metaDiaria(perfilEjemplo.conPeso(ajusteKcal: -100)), 1900);
    });
  });

  test('las kcal anotadas se guardan y siguen a las porciones', () {
    const e = EntradaReceta(recetaId: 'x', porciones: 2, kcal: 800);
    expect(EntradaDia.fromJson(e.toJson()).kcal, 800);
    expect(e.copyWith(porciones: 1).kcal, 400);
    expect(e.conComida(TipoComida.cena).kcal, 800);
    expect(e.copyWith(paraVos: false).kcal, isNull);
  });

  group('en la app', () {
    late PerfilEnMemoria repo;

    Future<ProviderContainer> abrir(WidgetTester tester, Diario diario, List<RegistroPeso> pesos) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      repo = PerfilEnMemoria(perfilEjemplo, null, null, {...diario})..pesos = [...pesos];
      await tester.pumpWidget(ProviderScope(
        overrides: datosDePrueba(perfilEjemplo)
          ..[0] = repositorioPerfilProvider.overrideWithValue(repo)
          ..add(hoyProvider.overrideWithValue(hoy)),
        child: const RecetasApp(),
      ));
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(tester.element(find.byType(RecetasApp)));
    }

    testWidgets('a quien comió más de lo previsto no se le baja la meta', (tester) async {
      // No bajó de peso, pero porque comió 2500. Solo con la balanza, −100.
      await abrir(tester, diarioDe(15, 2500), pesadas(0));
      expect(repo.perfil!.ajusteKcal, 90); // 2500 − 412 − 2000
      expect(find.text('Subimos tu meta 90 kcal por día'), findsOneWidget);
      expect(find.textContaining('gastás unas 2500 kcal'), findsOneWidget);
      await tester.tap(find.text('Entendido'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Subimos tu meta'), findsNothing);
      expect(repo.ajustePeso.aviso, 0);
      expect(repo.ajustePeso.revisado, '2026-12-21');

      await tester.tap(find.text('Perfil'));
      await tester.pumpAndSettle();
      expect(find.text('Gastás unas 2500 kcal por día'), findsOneWidget);
    });

    testWidgets('sin diario, ajusta con la balanza como siempre y avisa', (tester) async {
      await abrir(tester, {}, pesadas(0));
      expect(repo.perfil!.ajusteKcal, -100);
      expect(find.text('Bajamos tu meta 100 kcal por día'), findsOneWidget);
    });

    testWidgets('Mi día pregunta por ayer, y cambiar ese día borra la respuesta', (tester) async {
      final ayer = claveFecha(dia(1));
      final c = await abrir(tester, {ayer: comio(900, sin: {TipoComida.cena})}, [RegistroPeso(fecha: dia(3), kg: 75)]);
      await tester.tap(find.text('Mi día'));
      await tester.pumpAndSettle();
      expect(find.text('¿Anotaste todo?'), findsOneWidget);
      await tester.tap(find.text('Faltó algo'));
      await tester.pumpAndSettle();
      expect(find.text('¿Anotaste todo?'), findsNothing);
      expect(repo.diasCompletos, {ayer: false});

      final cena = await c.read(diarioProvider.notifier).agregar(
          ayer, const EntradaAlimento(alimentoId: 'arroz-blanco', cantidad: 300, comida: TipoComida.cena));
      expect(cena.kcal, greaterThan(200));
      expect(repo.diasCompletos, isEmpty);
    });

    testWidgets('sin pesarse no se pregunta nada', (tester) async {
      await abrir(tester, {claveFecha(dia(1)): comio(900, sin: {TipoComida.cena})}, []);
      await tester.tap(find.text('Mi día'));
      await tester.pumpAndSettle();
      expect(find.text('¿Anotaste todo?'), findsNothing);
    });

    testWidgets('cada comida guarda sus kcal al anotarla y al corregirla', (tester) async {
      final c = await abrir(tester, {}, []);
      final n = c.read(diarioProvider.notifier);
      final clave = claveFecha(hoy);
      final receta = await n.agregar(clave, const EntradaReceta(recetaId: 'bowl-pollo-arroz'));
      expect(receta.kcal, greaterThan(200));
      final arroz = await n.agregar(clave, const EntradaAlimento(alimentoId: 'arroz-blanco', cantidad: 100));
      await n.reemplazar(clave, 1, const EntradaAlimento(alimentoId: 'arroz-blanco', cantidad: 200));
      expect(repo.diario[clave]![1].kcal, closeTo(arroz.kcal! * 2, 1));
    });
  });
}
