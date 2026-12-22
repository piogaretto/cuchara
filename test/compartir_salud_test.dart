import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recetas/data/compartir.dart';
import 'package:recetas/data/health_connect.dart';
import 'package:recetas/logic/analisis_dia.dart';
import 'package:recetas/logic/compartir_salud.dart';
import 'package:recetas/logic/receta_como_texto.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/dia.dart';
import 'package:recetas/models/diario.dart';
import 'package:recetas/models/peso.dart';
import 'package:recetas/models/receta.dart';
import 'package:recetas/state/compartir_salud.dart';
import 'package:recetas/state/peso.dart';
import 'package:recetas/state/providers.dart';

import 'ayuda.dart';

void main() {
  final hoy = soloFecha(DateTime.now());
  final clave = claveFecha(hoy);
  final ayer = claveFecha(DateTime(hoy.year, hoy.month, hoy.day - 1));

  (ProviderContainer, HealthConnectFalso, PerfilEnMemoria) armar({
    Diario? diario,
    AjusteCompartir compartir = const AjusteCompartir(comidas: true, peso: true),
    bool permiso = true,
  }) {
    final hc = HealthConnectFalso(estadoInicial: EstadoHealthConnect.conPermiso)
      ..conPermisoComidas = permiso
      ..conPermisoEscribirPeso = permiso;
    final repo = PerfilEnMemoria(perfilEjemplo, null, null, diario)..compartir = compartir;
    final c = ProviderContainer(overrides: [
      ...datosDePrueba(perfilEjemplo, null, null, null, hc).skip(1),
      repositorioPerfilProvider.overrideWithValue(repo),
      hoyProvider.overrideWithValue(hoy),
    ]);
    addTearDown(c.dispose);
    return (c, hc, repo);
  }

  Future<void> sincronizar(ProviderContainer c) => c.read(sincronizadorSaludProvider).sincronizar();

  test('manda cada comida del diario una vez, con sus nutrientes en gramos', () async {
    final (c, hc, _) = armar(diario: {
      ayer: const [EntradaReceta(recetaId: 'avena-banana', paraVos: false), EntradaAlimento(alimentoId: 'banana', cantidad: 100)],
    });
    await sincronizar(c);
    expect(hc.compartido.keys, {idComida(ayer, TipoComida.desayuno), idComida(ayer, null)});
    final banana = hc.compartido[idComida(ayer, null)]! as ComidaCompartida;
    final alimento = catalogoDelArchivo().obtener('banana');
    expect(banana.nombre, alimento.nombre);
    expect(banana.nutrientes['energia'], closeTo(alimento.kcalPor100, 0.001));
    // Potasio en mg y selenio en µg en la base; en gramos para Health Connect.
    expect(banana.nutrientes['potasio'], closeTo(alimento.nutrientes['potasio']! / 1000, 1e-9));
    expect(banana.nutrientes['selenio'], closeTo(alimento.nutrientes['selenio']! / 1e6, 1e-12));
    expect(claveFecha(banana.inicio), ayer);

    final antes = hc.escrituras;
    await sincronizar(c);
    expect(hc.escrituras, antes);
  });

  test('lo que cambia se reemplaza y lo que se saca del diario se borra', () async {
    final (c, hc, _) = armar(diario: {
      ayer: const [EntradaAlimento(alimentoId: 'banana', cantidad: 100)],
    });
    await sincronizar(c);
    await c.read(diarioProvider.notifier).reemplazar(ayer, 0, const EntradaAlimento(alimentoId: 'banana', cantidad: 200));
    await sincronizar(c);
    expect(hc.compartido, hasLength(1));
    expect((hc.compartido.values.single as ComidaCompartida).nutrientes['energia'],
        closeTo(catalogoDelArchivo().obtener('banana').kcalPor100 * 2, 0.001));
    await c.read(diarioProvider.notifier).quitar(ayer, 0);
    await sincronizar(c);
    expect(hc.compartido, isEmpty);
  });

  test('si una receta del día no se puede resolver, no se toca ese día', () async {
    final id = idComida(ayer, TipoComida.cena);
    final (c, hc, repo) = armar(
      diario: {
        ayer: const [EntradaReceta(recetaId: 'de-la-comunidad'), EntradaAlimento(alimentoId: 'banana', cantidad: 100)],
      },
      compartir: AjusteCompartir(comidas: true, enviado: {id: 'x'}),
    );
    await sincronizar(c);
    expect(hc.escrituras, 0);
    expect(repo.compartir.enviado, {id: 'x'});
  });

  test('apagado o sin permiso no manda nada', () async {
    final diario = {ayer: const [EntradaAlimento(alimentoId: 'banana', cantidad: 100)]};
    final (a, hcA, _) = armar(diario: diario, compartir: const AjusteCompartir());
    await sincronizar(a);
    expect(hcA.escrituras, 0);
    final (b, hcB, _) = armar(diario: diario, permiso: false);
    await sincronizar(b);
    expect(hcB.escrituras, 0);
  });

  test('manda las pesadas a mano y borra la que se borró', () async {
    final (c, hc, _) = armar();
    await c.read(pesosManualesProvider.future);
    await c.read(pesosManualesProvider.notifier).anotar(hoy, 74.3);
    await sincronizar(c);
    expect((hc.compartido[idPeso(clave)]! as PesoCompartido).kg, 74.3);
    await c.read(pesosManualesProvider.notifier).borrar(hoy);
    await sincronizar(c);
    expect(hc.compartido, isEmpty);
  });

  test('avisado desde un cambio del diario, manda lo nuevo y no lo de antes', () async {
    final (c, hc, _) = armar();
    await c.read(diarioProvider.future);
    late Future<void> corrida;
    c.listen(diarioProvider, (_, _) => corrida = sincronizar(c));
    await c.read(diarioProvider.notifier).agregar(ayer, const EntradaAlimento(alimentoId: 'banana', cantidad: 100));
    await corrida;
    expect(hc.compartido.keys, {idComida(ayer, null)});
  });

  test('nada queda en el futuro ni se manda lo de hace mucho', () {
    final ahora = DateTime(2026, 12, 22, 9);
    final fechas = fechasCompartidas(ahora);
    expect(fechas, hasLength(diasCompartidos));
    final pesos = pesosCompartidos([
      RegistroPeso(fecha: DateTime(2026, 12, 22), kg: 70),
      RegistroPeso(fecha: DateTime(2026, 11, 1), kg: 72),
      RegistroPeso(fecha: DateTime(2026, 12, 21), kg: 71, origen: 'com.strava'),
    ], fechas, ahora);
    expect(pesos.single.kg, 70);
    final banana = catalogoDelArchivo().obtener('banana');
    final receta = Receta(id: 'r', titulo: 'Cena', descripcion: '', tipoComida: TipoComida.cena, ingredientes: const [], pasos: const []);
    final comidas = comidasCompartidas(
      fecha: '2026-12-22',
      entradas: const [EntradaReceta(recetaId: 'r')],
      consumos: [[Consumo(banana, 100)]],
      recetas: {'r': receta},
      ahora: ahora,
    )!;
    expect(comidas.single.fin, ahora);
  });

  test('dejar de mandar apaga y borra todo lo mandado', () async {
    final (c, hc, repo) = armar(diario: {
      ayer: const [EntradaAlimento(alimentoId: 'banana', cantidad: 100)],
    });
    await c.read(pesosManualesProvider.future);
    await c.read(pesosManualesProvider.notifier).anotar(hoy, 74.3);
    // Con una sincronización a medio hacer.
    final corrida = sincronizar(c);
    expect(await c.read(sincronizadorSaludProvider).dejarDeMandar(), isTrue);
    await corrida;
    expect(hc.compartido, isEmpty);
    expect(repo.compartir.activo, isFalse);
    expect(repo.compartir.enviado, isEmpty);
  });

  test('cada app de la guía tiene su icono', () {
    for (final p in paquetesConocidos) {
      expect(File('assets/apps/$p.png').existsSync(), isTrue, reason: p);
    }
  });

  test('la receta como texto dice cantidades y pasos', () {
    final t = recetaComoTexto(
      titulo: 'Avena',
      porciones: 2,
      kcal: 800,
      proteina: 50,
      ingredientes: [(nombre: 'Leche', cantidad: 1200, unidad: 'ml')],
      pasos: ['Mezclar.', 'Servir.'],
    );
    expect(t, startsWith('*Avena*\n2 porciones\nCada una: 400 kcal y 25 g de proteína'));
    expect(t, contains('• Leche: 1,2 l'));
    expect(t, contains('1. Mezclar.\n2. Servir.'));
  });

  testWidgets('desde Ajustes se activa y se manda lo que ya estaba anotado', (t) async {
    t.view.physicalSize = const Size(1600, 4000);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final hc = HealthConnectFalso(estadoInicial: EstadoHealthConnect.conPermiso);
    await t.pumpWidget(ProviderScope(
      overrides: datosDePrueba(perfilEjemplo, null, null, {
        ayer: const [EntradaAlimento(alimentoId: 'banana', cantidad: 100)],
      }, hc),
      child: const RecetasApp(),
    ));
    await t.pumpAndSettle();
    expect(hc.escrituras, 0);
    await t.tap(find.text('Perfil'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Ajustes'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Mandar mis comidas'), 200, scrollable: find.byType(Scrollable).last);
    await t.ensureVisible(find.text('Mandar mis comidas'));
    await t.pumpAndSettle();
    await t.tap(find.text('Mandar mis comidas'));
    await t.pumpAndSettle();
    expect(hc.conPermisoComidas, isTrue);
    expect(hc.compartido.keys, {idComida(ayer, null)});
    await t.ensureVisible(find.text('Conectar tus apps'));
    await t.pumpAndSettle();
    await t.tap(find.text('Conectar tus apps'));
    await t.pumpAndSettle();
    expect(find.text('En tu teléfono'), findsOneWidget);
    expect(find.text('Abrir Strava'), findsOneWidget);
    expect(find.text('Abrir Garmin'), findsNothing);
    // Health Connect, la universal, va antes que cualquier app.
    expect(t.getTopLeft(find.text('Abrir Health Connect')).dy, lessThan(t.getTopLeft(find.text('Strava')).dy));
  });

  testWidgets('compartir una receta manda lo que se ve', (t) async {
    final mandado = <String>[];
    eleccionesDePrueba = {'desayuno': 'avena-banana'};
    addTearDown(() => eleccionesDePrueba = {});
    await t.pumpWidget(ProviderScope(
      overrides: [
        ...datosDePrueba(perfilEjemplo),
        compartirProvider.overrideWithValue((texto, {asunto}) async => mandado.add(texto)),
      ],
      child: const RecetasApp(),
    ));
    await t.pumpAndSettle();
    final titulo = (await RecetasDelArchivo().todas(catalogoDelArchivo())).firstWhere((r) => r.id == 'avena-banana').titulo;
    await t.scrollUntilVisible(find.text(titulo), 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text(titulo).first);
    await t.pumpAndSettle();
    await t.tap(find.text(titulo).first);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Compartir receta'));
    await t.pump();
    expect(mandado.single, startsWith('*$titulo*'));
    expect(mandado.single, contains('Ingredientes'));
    expect(mandado.single, isNot(contains('{')));
  });
}
