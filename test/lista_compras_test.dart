import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/logic/analisis_dia.dart';
import 'package:recetas/logic/lista_compras.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/dia.dart';
import 'package:recetas/state/providers.dart';

import 'ayuda.dart';

void main() {
  test('junta cada alimento de todas las comidas, por pasillo, y multiplica por días', () {
    final c = catalogoDelArchivo();
    final pollo = c.obtener('pechuga-pollo');
    final arroz = c.obtener('arroz-blanco');
    final huevos = c.obtener('huevos');
    final agua = c.obtener('agua');
    final comidas = [
      [Consumo(pollo, 150), Consumo(arroz, 80), Consumo(agua, 200)],
      [Consumo(pollo, 120), Consumo(huevos, 110)],
    ];

    final hoy = armarListaCompras(comidas);
    // El agua no se compra.
    expect(hoy.map((i) => i.alimento.id), ['huevos', 'pechuga-pollo', 'arroz-blanco']);
    expect(hoy[1].cantidad, 270);
    expect(hoy[1].pasillo, Pasillo.carnes);
    expect(hoy.first.cantidadTexto, '3 huevos');
    expect(hoy.last.pasillo, Pasillo.almacen);

    final semana = armarListaCompras(comidas, dias: 7);
    expect(semana[1].cantidad, 1900); // 1890 g redondeado a 50 g
    expect(semana[1].cantidadTexto, '1,9 kg');
    expect(semana[1].costo, closeTo(pollo.costoPara(1900), 0.01));

    final texto = listaComoTexto(semana, tengo: {'arroz-blanco'});
    expect(texto, contains('Pechuga de pollo: 1,9 kg'));
    expect(texto, isNot(contains('Arroz')));
  });

  test('para un mes avisa lo que vence antes y cómo comprarlo', () {
    final c = catalogoDelArchivo();
    final comidas = [
      [Consumo(c.obtener('pechuga-pollo'), 150), Consumo(c.obtener('brocoli'), 100), Consumo(c.obtener('avena'), 50)],
    ];
    final mes = {for (final i in armarListaCompras(comidas, dias: 30)) i.alimento.id: i};
    expect(mes['avena']!.aviso, isNull);
    expect(mes['pechuga-pollo']!.aviso, 'Dura unos 2 días. Freezá lo que no uses enseguida.');
    // 3 kg de brócoli que dura 5 días: seis compras de 500 g.
    expect(mes['brocoli']!.veces, 6);
    expect(mes['brocoli']!.aviso, 'Dura unos 5 días. Comprá 500 g cada 5 días.');
    // Para hoy nada vence antes.
    expect(armarListaCompras(comidas).where((i) => i.venceAntes), isEmpty);
    // Todo el catálogo tiene una duración.
    for (final a in c.todos) {
      expect(duracionDe(a).dias, greaterThan(0));
    }
  });

  test('redondea hacia arriba a algo que se pueda pedir', () {
    expect(redondearCompra(12), 15);
    expect(redondearCompra(100), 100);
    expect(redondearCompra(101), 110);
    expect(redondearCompra(1001), 1050);
    expect(medida(1500, 'ml'), '1,5 l');
  });

  testWidgets('desde Mi día se arma la lista de lo guardado y se tilda lo que se tiene', (tester) async {
    final datos = PerfilEnMemoria(perfilEjemplo, null, const [EntradaReceta(recetaId: 'avena-banana')]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...datosDePrueba(perfilEjemplo).skip(1),
          repositorioPerfilProvider.overrideWithValue(datos),
          hoyProvider.overrideWithValue(DateTime(2026, 12, 16)),
        ],
        child: const RecetasApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mi día'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Lista de compras'));
    await tester.pumpAndSettle();

    expect(find.text('Banana'), findsOneWidget);
    expect(find.text('Total aproximado'), findsOneWidget);
    final todas = find.textContaining('cosas para comprar');
    expect(todas, findsOneWidget);

    await tester.tap(find.text('Banana'));
    await tester.pumpAndSettle();
    expect(datos.tengo, {'banana'});
    expect(find.textContaining('Te faltan'), findsOneWidget);

    await tester.tap(find.text('Semana'));
    await tester.pumpAndSettle();
    expect(find.text('Para comer lo mismo 7 días.'), findsOneWidget);

    await tester.tap(find.text('Mes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('antes. Abajo'), findsOneWidget);
  });
}
