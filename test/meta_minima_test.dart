import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recetas/logic/calculo_calorico.dart';
import 'package:recetas/logic/peso.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/state/providers.dart';

import 'ayuda.dart';

Perfil _con(Sexo sexo, int edad, double kg, double cm,
    {Objetivo objetivo = Objetivo.bajar, Ritmo ritmo = Ritmo.normal, double? gasto, double? extra, double ajuste = 0}) {
  final p = Perfil(gastoBase: 0, sexo: sexo, edad: edad, pesoKg: kg, alturaCm: cm);
  return Perfil(
    gastoBase: gasto ?? p.gastoBaseEstimado!.roundToDouble(),
    gastoExtraPuesto: extra,
    objetivo: objetivo,
    ritmo: ritmo,
    sexo: sexo,
    edad: edad,
    pesoKg: kg,
    alturaCm: cm,
    ajusteKcal: ajuste,
  );
}

Future<ProviderContainer> _abrir(WidgetTester tester, Perfil? perfil) async {
  tester.view.physicalSize = const Size(500, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: datosDePrueba(perfil), child: const RecetasApp()));
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(RecetasApp)));
}

Future<void> _tocar(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => eleccionesDePrueba = {});

  group('mínimo de la meta', () {
    test('mujer de 60 años y 50 kg: 1200 y no 967', () {
      final p = _con(Sexo.mujer, 60, 50, 155);
      expect(p.gastoBase * p.factor, closeTo(967, 1));
      expect(metaDiaria(p), 1200);
      expect(metaEnElMinimo(p), isTrue);
    });

    test('hombres, 1500', () {
      expect(metaDiaria(_con(Sexo.hombre, 60, 60, 165, ritmo: Ritmo.rapido)), 1500);
    });

    test('quien gasta menos que el piso come lo que gasta', () {
      final p = _con(Sexo.mujer, 80, 40, 145);
      expect(p.gastoBase, lessThan(1200));
      expect(metaDiaria(p), closeTo(p.gastoBase, 1));
      expect(metaDiaria(_con(Sexo.mujer, 80, 40, 145, objetivo: Objetivo.mantener)), closeTo(p.gastoBase, 1));
    });

    test('un gasto puesto a mano muy bajo no saltea el mínimo', () {
      expect(metaDiaria(_con(Sexo.hombre, 30, 90, 180, gasto: 900)), 1500);
    });

    test('lo entrenado se suma aparte', () {
      expect(metaDiaria(_con(Sexo.mujer, 60, 50, 155, extra: 300)), closeTo(1200 + 300 * 0.8, 0.01));
    });

    test('sin el mínimo de por medio nada cambia', () {
      final p = _con(Sexo.mujer, 32, 68, 165);
      expect(metaDiaria(p), closeTo(1668 * 0.8, 0.01));
      expect(metaEnElMinimo(p), isFalse);
    });

    test('la balanza no baja del mínimo, pero sí suma desde ahí', () {
      final p = _con(Sexo.mujer, 60, 50, 155);
      expect(nuevoAjuste(perfil: p, ritmo: 0, pesoKg: 50), 0);
      final a = nuevoAjuste(perfil: p, ritmo: -0.8, pesoKg: 50);
      expect(a, greaterThan(0));
      expect(metaDiaria(p.conPeso(ajusteKcal: a)), 1200 + a);
      expect(metaEnElMinimo(p.conPeso(ajusteKcal: a)), isFalse);
    });

    test('ninguna combinación queda por debajo', () {
      for (final sexo in Sexo.values) {
        for (var edad = 14; edad <= 100; edad += 2) {
          for (var kg = 30.0; kg <= 150; kg += 10) {
            for (var cm = 120.0; cm <= 200; cm += 20) {
              for (final r in Ritmo.values) {
                final p = _con(sexo, edad, kg, cm, ritmo: r, ajuste: -500);
                final piso = sexo == Sexo.mujer ? 1200 : 1500;
                expect(metaDiaria(p) >= piso || metaDiaria(p) >= p.gastoBase - 1, isTrue);
              }
            }
          }
        }
      }
    });
  });

  group('antes de los 18', () {
    test('no se baja de peso ni ajusta la balanza', () {
      final p = _con(Sexo.hombre, 15, 60, 170, ajuste: -300);
      expect(p.objetivo, Objetivo.mantener);
      expect(metaDiaria(p), p.gastoBase);
      expect(_con(Sexo.hombre, 18, 60, 170).objetivo, Objetivo.bajar);
    });

    test('el gasto sale de la fórmula de su edad', () {
      expect(_con(Sexo.hombre, 15, 60, 170).gastoBase, 2628);
      expect(_con(Sexo.mujer, 15, 55, 162).gastoBase, 2046);
    });

    test('uno guardado con la fórmula de adultos se corrige; uno puesto a mano, no', () {
      final json = _con(Sexo.hombre, 15, 60, 170).toJson();
      final leido = Perfil.fromJson({...json, 'gastoBase': 1911});
      expect(leido.gastoBase, 2628);
      expect(leido.bajarSiendoMenor, isTrue); // todavía hay que contarle
      expect(Perfil.fromJson({...json, 'gastoBase': 2300}).gastoBase, 2300);
      expect(Perfil.fromJson({...json, 'gastoBase': 1911, 'edad': 30}).gastoBase, 1911);
    });
  });

  testWidgets('a un menor que tenía Bajar se le cuenta el cambio una vez', (tester) async {
    final c = await _abrir(tester, _con(Sexo.mujer, 15, 55, 162));
    expect(find.text('Tu objetivo ahora es mantener'), findsOneWidget);
    await _tocar(tester, find.text('Entendido'));
    expect(find.text('Tu objetivo ahora es mantener'), findsNothing);
    expect(c.read(perfilProvider).value!.objetivoElegido, Objetivo.mantener);

    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    await _tocar(tester, find.text('Bajar')); // apagado
    await tester.pump(const Duration(seconds: 1));
    expect(c.read(perfilProvider).value!.objetivoElegido, Objetivo.mantener);
    expect(find.textContaining('Hasta los 18'), findsOneWidget);
  });

  testWidgets('Perfil explica el mínimo', (tester) async {
    await _abrir(tester, _con(Sexo.mujer, 60, 50, 155));
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tu meta no baja de 1200 kcal'), findsOneWidget);
    expect(find.textContaining('Tu meta está en el mínimo.'), findsOneWidget);
  });

  testWidgets('para elegir Bajar hace falta la edad', (tester) async {
    final c = await _abrir(tester, const Perfil(gastoBase: 2000));
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    await _tocar(tester, find.text('Bajar'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('necesitamos tu edad'), findsOneWidget);
    expect(c.read(perfilProvider).value!.objetivo, Objetivo.mantener);
    await tester.enterText(find.widgetWithText(TextFormField, 'Edad'), '40');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(c.read(perfilProvider).value!.objetivo, Objetivo.bajar);
  });

  testWidgets('la bienvenida no arma un perfil para bajar a los 16', (tester) async {
    final c = await _abrir(tester, null);
    await _tocar(tester, find.text('Empezar'));
    final seguir = find.widgetWithText(FilledButton, 'Seguir');
    await _tocar(tester, find.text('Bajar de peso'));
    await _tocar(tester, seguir);
    await _tocar(tester, find.text('Mujer'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Edad'), '16');
    await tester.enterText(find.widgetWithText(TextFormField, 'Peso'), '60');
    await tester.enterText(find.widgetWithText(TextFormField, 'Altura'), '165');
    await tester.pumpAndSettle();
    expect(find.textContaining('Hasta los 18'), findsOneWidget);
    await _tocar(tester, seguir);
    await _tocar(tester, find.text('Poca'));
    await _tocar(tester, seguir);
    await _tocar(tester, find.text('Ver mis recetas'));
    expect(c.read(perfilProvider).value!.objetivoElegido, Objetivo.mantener);
    expect(find.text('Tu objetivo ahora es mantener'), findsNothing);
  });
}
