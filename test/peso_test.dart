import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recetas/data/health_connect.dart';
import 'package:recetas/logic/calculo_calorico.dart';
import 'package:recetas/logic/peso.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/models/peso.dart';
import 'package:recetas/state/peso.dart';
import 'package:recetas/state/providers.dart';

import 'ayuda.dart';

final hoy = DateTime(2026, 12, 21);
DateTime dia(int haceDias) => DateTime(hoy.year, hoy.month, hoy.day - haceDias);

/// Una pesada por día durante [dias] días, bajando [porSemana] kg por semana.
List<RegistroPeso> serie(int dias, double desde, double porSemana, {String? origen}) => [
      for (var i = dias - 1; i >= 0; i--)
        RegistroPeso(fecha: dia(i), kg: desde + porSemana * (dias - 1 - i) / 7, origen: origen),
    ];

void main() {
  group('una pesada por día', () {
    test('la anotada a mano gana; de Health Connect, la primera del día', () {
      final r = unaPorDia(
        [RegistroPeso(fecha: dia(0), kg: 70)],
        [
          RegistroPeso(fecha: DateTime(2026, 12, 21, 7), kg: 71, origen: 'balanza'),
          RegistroPeso(fecha: DateTime(2026, 12, 20, 20), kg: 72.4, origen: 'balanza'),
          RegistroPeso(fecha: DateTime(2026, 12, 20, 7), kg: 71.8, origen: 'balanza'),
        ],
      );
      expect(r.map((e) => e.kg), [71.8, 70]);
      expect(r.first.origen, 'balanza');
      expect(r.last.aMano, isTrue);
      expect(r.first.fecha, dia(1)); // sin la hora
    });
  });

  group('tendencia', () {
    test('un día con un kilo de más casi no la mueve', () {
      final t = tendencia([
        for (var i = 10; i > 0; i--) RegistroPeso(fecha: dia(i), kg: 70),
        RegistroPeso(fecha: dia(0), kg: 71),
      ]);
      expect(t.last.$2, closeTo(70.1, 0.001));
    });

    test('un hueco de días pesa más que un día', () {
      final seguido = tendencia([RegistroPeso(fecha: dia(1), kg: 70), RegistroPeso(fecha: dia(0), kg: 72)]);
      final conHueco = tendencia([RegistroPeso(fecha: dia(7), kg: 70), RegistroPeso(fecha: dia(0), kg: 72)]);
      expect(conHueco.last.$2, greaterThan(seguido.last.$2));
    });
  });

  group('ritmo semanal', () {
    test('hacen falta 6 pesadas en 14 días o más', () {
      expect(ritmoSemanal(serie(10, 70, -0.5), hoy), isNull);
      expect(ritmoSemanal([for (final i in [20, 15, 10, 0]) RegistroPeso(fecha: dia(i), kg: 70)], hoy), isNull);
      expect(ritmoSemanal(serie(15, 70, -0.5), hoy), closeTo(-0.5, 0.001));
    });

    test('mira solo las últimas tres semanas', () {
      final r = [
        ...serie(60, 80, -1).where((e) => e.fecha.isBefore(dia(21))),
        ...serie(21, 70, 0),
      ];
      expect(ritmoSemanal(r, hoy), closeTo(0, 0.001));
    });
  });

  group('ajuste de la meta', () {
    const bajar = Perfil(gastoBase: 2200, objetivo: Objetivo.bajar, pesoKg: 70);

    test('si no baja, la meta baja la mitad de lo que falta', () {
      // Buscado: −0,35 kg/sem → 0,35 × 7700 / 7 / 2 ≈ 192 kcal.
      expect(nuevoAjuste(perfil: bajar, ritmo: 0, pesoKg: 70), -190);
    });

    test('cerca del ritmo buscado no se toca', () {
      expect(nuevoAjuste(perfil: bajar, ritmo: -0.3, pesoKg: 70), 0);
      expect(nuevoAjuste(perfil: bajar.conPeso(ajusteKcal: -100), ritmo: -0.4, pesoKg: 70), -100);
    });

    test('si baja demasiado rápido, sube; con tope por semana y en total', () {
      expect(nuevoAjuste(perfil: bajar, ritmo: -1.2, pesoKg: 70), 200);
      expect(nuevoAjuste(perfil: bajar.conPeso(ajusteKcal: 450), ritmo: -1.2, pesoKg: 70), 500);
    });

    test('nunca deja la meta por debajo de 1200 kcal', () {
      const chico = Perfil(gastoBase: 1550, objetivo: Objetivo.bajar, pesoKg: 55); // 1240 sin ajuste
      final a = nuevoAjuste(perfil: chico, ritmo: 0.2, pesoKg: 55);
      expect(metaDiaria(chico.conPeso(ajusteKcal: a)), greaterThanOrEqualTo(1200));
    });

    test('mantener: si sube, baja la meta', () {
      const p = Perfil(gastoBase: 2200, pesoKg: 70);
      expect(nuevoAjuste(perfil: p, ritmo: 0.4, pesoKg: 70), lessThan(0));
    });

    test('la meta suma el ajuste y el perfil lo guarda', () {
      final p = bajar.conPeso(ajusteKcal: -150);
      expect(metaDiaria(p), 2200 * 0.8 - 150);
      expect(Perfil.fromJson(p.toJson()).ajusteKcal, -150);
      expect(p.conGastoExtra(300).ajusteKcal, -150);
    });
  });

  group('en la app', () {
    late PerfilEnMemoria repo;

    Future<void> iniciar(WidgetTester tester, Perfil perfil,
        {List<RegistroPeso> pesos = const [], AjustePeso ajuste = const AjustePeso(), FuenteEntrenamientos? hc}) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      repo = PerfilEnMemoria(perfil)
        ..pesos = [...pesos]
        ..ajustePeso = ajuste;
      final overrides = datosDePrueba(perfil, null, null, null, hc)
        ..[0] = repositorioPerfilProvider.overrideWithValue(repo)
        ..add(hoyProvider.overrideWithValue(hoy));
      await tester.pumpWidget(ProviderScope(overrides: overrides, child: const RecetasApp()));
      await tester.pumpAndSettle();
    }

    testWidgets('tres semanas sin bajar: la meta se corrige sola al abrir', (tester) async {
      await iniciar(tester, perfilEjemplo, pesos: serie(21, 75, 0));
      // 75 kg: buscado −0,375 kg/sem → −206, pero sin entrenar la meta
      // (1600) no baja de 1500.
      expect(repo.perfil!.ajusteKcal, -100);
      expect(repo.ajustePeso.revisado, '2026-12-21');
      expect(find.text('1900 kcal'), findsOneWidget); // antes 2000

      // Al otro día no se vuelve a corregir: una vez por semana.
      final c = ProviderScope.containerOf(tester.element(find.byType(RecetasApp)));
      await c.read(pesosManualesProvider.notifier).anotar(hoy, 75);
      expect(repo.perfil!.ajusteKcal, -100);
    });

    testWidgets('anotar el peso en el perfil lo lleva al perfil', (tester) async {
      await iniciar(tester, perfilEjemplo);
      await tester.tap(find.text('Perfil'));
      await tester.pumpAndSettle();
      expect(find.text('Tu peso'), findsOneWidget);
      await tester.tap(find.text('Anotar peso'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '74,2');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(repo.pesos.single.kg, 74.2);
      expect(repo.perfil!.pesoKg, 74.2);
      expect(find.text('74,2 kg'), findsOneWidget);
      // Sin dos semanas de pesadas, la meta no se toca.
      expect(repo.perfil!.ajusteKcal, 0);
    });

    testWidgets('con Health Connect, trae las pesadas de la balanza', (tester) async {
      final hc = HealthConnectFalso(
        estadoInicial: EstadoHealthConnect.conPermiso,
        conPermisoPeso: true,
        pesos: serie(21, 76, -0.4, origen: 'com.sec.android.app.shealth'),
      );
      await iniciar(tester, perfilEjemplo, ajuste: const AjustePeso(healthConnect: true), hc: hc);
      final c = ProviderScope.containerOf(tester.element(find.byType(RecetasApp)));
      final pesadas = await c.read(pesosProvider.future);
      expect(pesadas, hasLength(21));
      // Baja 0,4 por semana, cerca de lo buscado (0,38): la meta no cambia.
      expect(repo.perfil!.ajusteKcal, 0);
      expect(repo.perfil!.pesoKg, closeTo(75, 0.3));
    });

    testWidgets('sin el ajuste activado, la meta vuelve a cero', (tester) async {
      await iniciar(tester, perfilEjemplo.conPeso(ajusteKcal: -150),
          pesos: serie(21, 75, 0), ajuste: const AjustePeso(activo: false));
      expect(repo.perfil!.ajusteKcal, 0);
    });
  });
}
