import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/logic/analisis_dia.dart';
import 'package:recetas/logic/informe_semanal.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/dia.dart';
import 'package:recetas/models/diario.dart';
import 'package:recetas/state/providers.dart';

import 'ayuda.dart';

void main() {
  test('fechas: clave, lunes de la semana y texto', () {
    final mie = DateTime(2026, 12, 17);
    expect(claveFecha(mie), '2026-12-17');
    expect(fechaDeClave('2026-12-17'), mie);
    expect(inicioDeSemana(mie), DateTime(2026, 12, 14));
    expect(inicioDeSemana(DateTime(2026, 12, 14)), DateTime(2026, 12, 14));
    expect(inicioDeSemana(DateTime(2026, 12, 20)), DateTime(2026, 12, 14));
    expect(fechaLegible(mie, mie), 'Hoy');
    expect(fechaLegible(DateTime(2026, 12, 16), mie), 'Ayer');
    expect(fechaLegible(DateTime(2026, 12, 10), mie), 'jue 10 dic');
    expect(semanaLegible(DateTime(2026, 12, 28)), '28 dic al 3 ene');
  });

  test('el informe promedia solo los días anotados', () {
    final catalogo = catalogoDelArchivo();
    final pollo = catalogo.buscar('pechuga-pollo')!;
    final fechas = diasDeSemana(DateTime(2026, 12, 14));
    final porDia = [
      [Consumo(pollo, 200)],
      <Consumo>[],
      [Consumo(pollo, 400)],
      for (var i = 0; i < 4; i++) <Consumo>[],
    ];
    final i = armarInforme(fechas, porDia, perfilEjemplo, 2000);
    expect(i.diasRegistrados, 2);
    expect(i.kcalPromedio, closeTo(pollo.kcalPor100 * 3, 0.01));
    final proteina = i.promedios.firstWhere((r) => r.nutriente.clave == 'proteina');
    expect(proteina.total, closeTo(pollo.nutrientes['proteina']! * 3, 0.01));
    // Con solo pollo falta casi todo: la vitamina C está entre lo que faltó.
    expect(i.faltantes(cuantos: 50).map((r) => r.nutriente.clave), contains('vitC'));
  });

  testWidgets('en el diario se anota por día y sale el informe de la semana', (tester) async {
    final datos = PerfilEnMemoria(perfilEjemplo, null, const [EntradaReceta(recetaId: 'avena-banana')], {
      '2026-12-15': const [EntradaAlimento(alimentoId: 'pechuga-pollo', cantidad: 200)],
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...datosDePrueba(perfilEjemplo).skip(1),
        repositorioPerfilProvider.overrideWithValue(datos),
        hoyProvider.overrideWithValue(DateTime(2026, 12, 16)),
      ],
      child: const RecetasApp(),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mi día'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Diario'));
    await tester.pumpAndSettle();

    expect(find.text('Hoy'), findsOneWidget);
    // Hoy está vacío: se puede anotar el plan de Mi día de un toque.
    await tester.tap(find.text('Anotar lo de Mi día'));
    await tester.pumpAndSettle();
    expect(find.text('Avena con banana y mantequilla de maní'), findsOneWidget);
    expect(datos.diario['2026-12-16'], hasLength(1));

    await tester.tap(find.byTooltip('Día anterior'));
    await tester.pumpAndSettle();
    expect(find.text('Ayer'), findsOneWidget);
    expect(find.text('Pechuga de pollo'), findsOneWidget);

    await tester.tap(find.text('Informe semanal'));
    await tester.pumpAndSettle();
    expect(find.text('14 al 20 dic'), findsOneWidget);
    expect(find.text('2 de 7'), findsOneWidget);
    expect(find.text('Te faltó'), findsOneWidget);
  });
}
