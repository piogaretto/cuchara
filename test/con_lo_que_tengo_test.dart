import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/logic/analisis_dia.dart';
import 'package:recetas/logic/con_lo_que_tengo.dart';
import 'package:recetas/logic/personalizador.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/dia.dart';
import 'package:recetas/models/preferencias.dart';
import 'package:recetas/models/receta.dart';

import 'ayuda.dart';

void main() {
  final catalogo = catalogoDelArchivo();
  final recetas = parsearRecetas(File('assets/recetas.json').readAsStringSync(), catalogo);
  const noMeGusta = PreferenciaAlimento(motivo: Motivo.noMeGusta);

  Map<String, RecetaConLoQueTengo> con(Set<String> tengo, [Preferencias preferencias = const {}]) => {
        for (final r in recetasConLoQueTengo(
            [for (final r in recetas) personalizar(r, preferencias, catalogo)], tengo, preferencias, catalogo))
          r.receta.id: r,
      };

  const bowl = {'pechuga-pollo', 'arroz-integral', 'brocoli', 'aceite-oliva'};

  test('con todo lo de la receta se puede hacer ya; sin algo, dice qué falta', () {
    expect(con(bowl)['bowl-pollo-arroz']!.sePuedeYa, isTrue);
    final sin = con({...bowl}..remove('brocoli'))['bowl-pollo-arroz']!;
    expect(sin.faltan.map((a) => a.id), ['brocoli']);
    // Con dos cosas menos todavía está cerca; con tres, no aparece.
    expect(con({'pechuga-pollo', 'aceite-oliva'})['bowl-pollo-arroz']!.faltan, hasLength(2));
    expect(con({'pechuga-pollo'}), isNot(contains('bowl-pollo-arroz')));
  });

  test('con el aceite solo no aparece ninguna', () {
    expect(con(enCasaDeEntrada), isEmpty);
  });

  test('lo que hay entra en lugar de lo que falta, si la receta lo admite', () {
    final r = con({...bowl, 'arroz-blanco'}..remove('arroz-integral'))['bowl-pollo-arroz']!;
    expect(r.sePuedeYa, isTrue);
    expect(r.enCasa, {'arroz-integral': 'arroz-blanco'});
    // Lo que da nombre al plato no se cambia por otra cosa.
    final tofu = con({...bowl, 'tofu-firme'}..remove('pechuga-pollo'))['bowl-pollo-arroz']!;
    expect(tofu.faltan.map((a) => a.id), ['pechuga-pollo']);
  });

  test('respeta lo que la persona no come', () {
    const prefs = {'brocoli': noMeGusta};
    final p = personalizar(recetas.firstWhere((r) => r.id == 'bowl-pollo-arroz'), prefs, catalogo);
    final reemplazo = p.cambios.single.nuevo!.alimento.id;
    // Tener brócoli no sirve: tiene que haber el reemplazo.
    expect(con(bowl, prefs)['bowl-pollo-arroz']!.sePuedeYa, isFalse);
    expect(con({...bowl, reemplazo}, prefs)['bowl-pollo-arroz']!.sePuedeYa, isTrue);
    // Lo que no come tampoco entra en lugar de otra cosa.
    final r = con({...bowl, 'arroz-blanco'}..remove('arroz-integral'), {'arroz-blanco': noMeGusta})['bowl-pollo-arroz']!;
    expect(r.cambios, isEmpty);
    expect(r.sePuedeYa, isFalse);
  });

  test('todo lo que se propone es lo que después muestra la receta', () {
    final tengo = {...enCasaDeEntrada, 'huevos', 'arroz-blanco', 'cebolla', 'tomate', 'zanahoria', 'lentejas', 'papa', 'avena', 'banana', 'pechuga-pollo'};
    final halladas = con(tengo).values;
    expect(halladas.where((r) => r.sePuedeYa), isNotEmpty);
    expect(halladas.where((r) => r.cambios.isNotEmpty), isNotEmpty);
    for (final r in halladas) {
      final p = personalizar(r.receta, const {}, catalogo, presupuesto: 1, enCasa: r.enCasa);
      expect(p.cambios.length, r.cambios.length, reason: r.receta.id);
      final usados = [for (final i in p.receta.ingredientes) if (i.cantidad > 0 && !i.opcional && i.alimento.grupo != 'agua') i.alimento.id];
      expect(usados.toSet().length, usados.length, reason: r.receta.id);
      expect(usados.toSet().difference(tengo), {for (final a in r.faltan) a.id}, reason: r.receta.id);
    }
  });

  test('lo guardado en el día recuerda los cambios y no se abarata', () {
    const e = EntradaReceta(recetaId: 'bowl-pollo-arroz', enCasa: {'arroz-integral': 'arroz-blanco'});
    final leida = EntradaDia.fromJson(e.conMetas(600, 30).conComida(TipoComida.cena).toJson()) as EntradaReceta;
    expect(leida.enCasa, e.enCasa);
    expect((EntradaDia.fromJson(const EntradaReceta(recetaId: 'x').toJson()) as EntradaReceta).enCasa, isNull);
    final consumos = consumosDe(
      leida,
      recetas: {for (final r in recetas) r.id: r},
      catalogo: catalogo,
      preferencias: const {},
      perfil: perfilEjemplo,
    );
    final ids = [for (final c in consumos) c.alimento.id];
    expect(ids, contains('arroz-blanco'));
    expect(ids, isNot(contains('arroz-integral')));
  });

  testWidgets('desde Explorar: se marca, aparece la receta y se abre con lo que hay', (tester) async {
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = PerfilEnMemoria(perfilEjemplo)..enCasa = {...bowl, 'arroz-blanco'}..enCasa!.removeAll({'arroz-integral', 'brocoli'});
    await tester.pumpWidget(ProviderScope(
      overrides: datosDePrueba(null, null, null, null, null, null, null, repo),
      child: const RecetasApp(),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explorar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Con lo que tengo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(SearchBar).last, 'brocoli');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Brócoli'));
    await tester.pumpAndSettle();
    expect(repo.enCasa, contains('brocoli'));
    expect(find.byKey(const Key('en-casa-brocoli')), findsOneWidget);
    final fila = find.text('Bowl de pollo con arroz integral');
    await tester.scrollUntilVisible(fila, 200, scrollable: find.byType(Scrollable).last);
    await tester.ensureVisible(fila);
    await tester.pumpAndSettle();
    expect(find.text('Con arroz blanco en vez de arroz integral'), findsWidgets);
    await tester.tap(fila);
    await tester.pumpAndSettle();
    expect(find.textContaining('Hervir el arroz integral', skipOffstage: false), findsNothing);
    expect(find.textContaining(RegExp(r'^Hervir el arroz blanco \(\d+ g\)'), skipOffstage: false), findsOneWidget);
  });
}
