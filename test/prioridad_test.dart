import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/logic/ajustador_receta.dart';
import 'package:recetas/logic/macros.dart';
import 'package:recetas/logic/personalizador.dart';
import 'package:recetas/logic/presupuesto.dart';
import 'package:recetas/logic/texto.dart';
import 'package:recetas/models/diario.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/models/receta.dart';
import 'package:recetas/state/providers.dart';

import 'ayuda.dart';

/// Pedido de j: Para vos y los dados tienen que priorizar las kcal, la
/// proteína y el presupuesto, y con poco presupuesto las recetas se ajustan
/// para llegar a las metas sin pasarse.
void main() {
  final catalogo = catalogoDelArchivo();
  final recetas = parsearRecetas(File('assets/recetas.json').readAsStringSync(), catalogo);
  Receta receta(String id) => recetas.firstWhere((r) => r.id == id);
  Perfil perfil([double? presupuesto]) =>
      Perfil(gastoBase: 2200, pesoKg: 65, actividad: Actividad.fuerza, presupuestoMensual: presupuesto);
  const principales = [TipoComida.desayuno, TipoComida.almuerzo, TipoComida.merienda, TipoComida.cena];

  List<RecetaAjustada> ordenadas(Perfil p, TipoComida t) => [
        for (final r in recetas.where((r) => r.tipoComida == t))
          adaptarParaPerfil(r, p, preferencias: const {}, catalogo: catalogo),
      ]..sort((a, b) => a.puntaje.compareTo(b.puntaje));

  test('la primera de cada comida llega a las kcal y a la proteína, no solo a las kcal', () {
    for (final t in principales) {
      final primera = ordenadas(perfil(), t).first;
      expect(primera.alcanzoMeta, isTrue, reason: '$t: ${primera.receta.id}');
      expect(primera.alcanzoProteina, isTrue, reason: '$t: ${primera.receta.id}');
    }
  });

  test('con poco presupuesto, la primera de cada comida llega a las metas y entra en el presupuesto', () {
    for (final t in principales) {
      final primera = ordenadas(perfil(4500), t).first;
      expect(primera.alcanzoMetas, isTrue, reason: '$t: ${primera.receta.id}');
      expect(primera.excedePresupuesto, isFalse, reason: '$t: ${primera.receta.id} ${primera.costo}');
    }
  });

  test('los dados sortean solo entre las que mejor encajan', () {
    for (final presupuesto in [null, 4500.0]) {
      for (final t in principales) {
        final todas = ordenadas(perfil(presupuesto), t);
        final dados = paraSortear(todas);
        expect(dados.length, greaterThanOrEqualTo(3));
        for (final a in dados.skip(3)) {
          expect(a.puntaje, lessThanOrEqualTo(todas.first.puntaje + 0.10));
        }
        // Una que no llega a la proteína no sale si hay varias que sí.
        if (todas.where((a) => a.alcanzoMetas && !a.excedePresupuesto).length >= 3) {
          for (final a in dados) {
            expect(a.faltaProteina, lessThan(0.15), reason: '$t: ${a.receta.id}');
          }
        }
      }
    }
  });

  test('si al ajustar la receta se pasa del presupuesto, se vuelve a abaratar', () {
    // El pollo pasa a soja en la base, pero al subir la proteína y las kcal
    // la porción se encarecía: ahora se apunta más abajo.
    final p = perfil(4000);
    var mejoradas = 0;
    for (final r in recetas.where((r) => principales.contains(r.tipoComida))) {
      final a = adaptarParaPerfil(r, p, preferencias: const {}, catalogo: catalogo);
      // Como antes: abaratar la receta base y después ajustar.
      final pers = personalizar(r, const {}, catalogo, presupuesto: presupuestoPorComida(p, r.tipoComida));
      final antes = ajustarReceta(pers.receta, a.meta, metaProteina: a.metaProteina, personalizacion: pers);
      // Nunca peor, y nunca a costa de las metas.
      expect(a.puntaje, lessThanOrEqualTo(antes.puntaje + 0.001), reason: r.id);
      expect(a.encaje, lessThanOrEqualTo(antes.encaje + 0.05), reason: r.id);
      if (antes.excedePresupuesto && a.costo < antes.costo - 1) mejoradas++;
    }
    expect(mejoradas, greaterThanOrEqualTo(1));
  });

  test('con poco presupuesto no se cambia lo que le da nombre al plato', () {
    final a = adaptarParaPerfil(receta('fideos-seitan-brocoli'), perfil(3000), preferencias: const {}, catalogo: catalogo);
    final ids = a.ingredientes.map((i) => i.ingrediente.alimento.id);
    expect(ids, contains('fideos-secos'));
    expect(ids, contains('brocoli'));
    // El gluten de la masa no pasa a soja texturizada.
    final pizza = adaptarParaPerfil(receta('pizza-proteica'), perfil(3000), preferencias: const {}, catalogo: catalogo);
    expect(pizza.ingredientes.map((i) => i.ingrediente.alimento.id), contains('gluten-trigo'));
  });

  test('el refuerzo de proteína solo se suma si falta proteína', () {
    final avena = receta('avena-cacao-banana');
    final refuerzo = avena.ingredientes.firstWhere(esRefuerzo);
    expect(refuerzo.alimento.id, 'proteina-soja-50');
    // En la receta base no está: no cuesta ni suma kcal.
    expect(avena.costo, avena.ingredientes.where((i) => !esRefuerzo(i)).fold<double>(0, (s, i) => s + i.costo));

    // Sin meta de proteína, queda en 0 aunque haya que subir las kcal.
    final sinProteina = ajustarReceta(avena, 700);
    expect(sinProteina.ingredientes.firstWhere((i) => esRefuerzo(i.ingrediente)).cantidad, 0);

    // Con la proteína de j (65 kg, fuerza), se suma y la receta llega.
    final p = perfil(4500);
    final a = adaptarParaPerfil(avena, p, preferencias: const {}, catalogo: catalogo);
    final sumado = a.ingredientes.firstWhere((i) => esRefuerzo(i.ingrediente));
    expect(sumado.cantidad, greaterThan(0));
    expect(sumado.cantidad, lessThanOrEqualTo(refuerzo.maximo));
    expect(a.alcanzoProteina, isTrue);
    expect(a.alcanzoMeta, isTrue);
    expect(a.costo, lessThanOrEqualTo(presupuestoPorComida(p, TipoComida.desayuno)!));
    expect(a.resumenCambios, contains('con proteína de soja'));
  });

  test('toda receta con refuerzo explica en el primer paso cómo se suma', () {
    for (final r in recetas) {
      final refuerzos = r.ingredientes.where(esRefuerzo).toList();
      if (refuerzos.isEmpty) continue;
      expect(refuerzos.single.opcional, isTrue, reason: r.id);
      final nombre = minuscula(refuerzos.single.nombre).split(' (').first;
      expect(r.pasos.first.toLowerCase(), contains(nombre), reason: r.id);
    }
  });

  test('lo elegido con los dados vale por el día', () async {
    final ayer = claveFecha(soloFecha(DateTime.now()).subtract(const Duration(days: 1)));
    eleccionesDePrueba = {};
    final overrides = datosDePrueba(perfil());
    final c = ProviderContainer(overrides: overrides);
    final repo = c.read(repositorioPerfilProvider) as PerfilEnMemoria
      ..elecciones = {'desayuno': 'arroz-con-leche-banana', '_fecha': ayer};
    addTearDown(c.dispose);
    expect(await c.read(eleccionesProvider.future), isEmpty);
    await c.read(eleccionesProvider.notifier).elegir(TipoComida.desayuno, 'avena-banana');
    expect(repo.elecciones['_fecha'], claveFecha(soloFecha(DateTime.now())));
  });

  test('las metas por comida usadas en las pruebas son las de j', () {
    expect(macrosDe(perfil()).proteina, closeTo(117, 1));
  });
}
