import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/logic/ajustador_receta.dart';
import 'package:recetas/logic/calculo_calorico.dart';
import 'package:recetas/logic/macros.dart';
import 'package:recetas/logic/texto.dart';
import 'package:recetas/models/alimento.dart';
import 'package:recetas/models/ingrediente.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'dart:io';

import 'ayuda.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/models/receta.dart';

const _pollo = Alimento(id: 'pollo', nombre: 'Pollo', grupo: 'proteina', unidad: 'g', kcalPor100: 120);
const _arroz = Alimento(id: 'arroz', nombre: 'Arroz', grupo: 'cereal', unidad: 'g', kcalPor100: 360);
const _aceite = Alimento(id: 'aceite', nombre: 'Aceite', grupo: 'aceite', unidad: 'ml', kcalPor100: 884);

Receta _receta() => const Receta(
      id: 'r',
      titulo: 'Prueba',
      descripcion: '',
      tipoComida: TipoComida.almuerzo,
      pasos: [],
      ingredientes: [
        // 180 kcal, fijo
        Ingrediente(alimento: _pollo, cantidad: 150),
        // 252 kcal, 30..100 g
        Ingrediente(alimento: _arroz, cantidad: 70,
            ajustable: true, minimo: 30, maximo: 100),
        // 88,4 kcal, 3..15 ml
        Ingrediente(alimento: _aceite, cantidad: 10,
            ajustable: true, minimo: 3, maximo: 15),
      ],
    );

void main() {
  group('calculo calórico', () {
    test('ejemplo: 2000 + 500 bajando de peso da 2000 kcal', () {
      const p = Perfil(gastoBase: 2000, gastoExtraPuesto: 500, objetivo: Objetivo.bajar);
      expect(metaDiaria(p), 2000);
      expect(metaPorComida(p, TipoComida.almuerzo), 700);
    });
  });

  group('ajustarReceta', () {
    test('si ya está en la meta no cambia nada', () {
      final r = ajustarReceta(_receta(), 520);
      expect(r.fueAjustada, isFalse);
      expect(r.alcanzoMeta, isTrue);
    });

    test('para bajar recorta primero el más denso (aceite) y respeta fijos', () {
      final r = ajustarReceta(_receta(), 470);
      expect(r.ingredientes[0].cantidad, 150);
      expect(r.ingredientes[2].cantidad, lessThan(10));
      expect(r.ingredientes[1].cantidad, 70);
      expect(r.alcanzoMeta, isTrue);
    });

    test('para bajar mucho llega a los mínimos y avisa si no alcanza', () {
      final r = ajustarReceta(_receta(), 200);
      expect(r.ingredientes[1].cantidad, 30);
      expect(r.ingredientes[2].cantidad, 3);
      expect(r.alcanzoMeta, isFalse);
      expect(r.kcal, lessThan(_receta().kcal));
    });

    test('para subir agranda los ajustables sin pasar el máximo', () {
      final r = ajustarReceta(_receta(), 650);
      expect(r.ingredientes[1].cantidad, greaterThan(70));
      expect(r.ingredientes[2].cantidad, greaterThan(10));
      expect(r.alcanzoMeta, isTrue);

      final tope = ajustarReceta(_receta(), 2000);
      expect(tope.ingredientes[1].cantidad, 100);
      expect(tope.ingredientes[2].cantidad, 15);
    });
  });

  test('resumen de cambios en palabras', () {
    expect(ajustarReceta(_receta(), 200).resumenCambios, 'menos arroz y menos aceite');
    expect(ajustarReceta(_receta(), 650).resumenCambios, 'más arroz y más aceite');
  });

  test('textos', () {
    expect(normalizar('Limón y Ñandú'), 'limon y nandu');
    expect(enumerar(['a', 'b', 'c']), 'a, b y c');
    expect(cantidadLegible(2.5), '2,5');
    expect(cantidadLegible(40.0), '40');
  });

  test('las recetas de ejemplo se leen bien y se pueden ajustar', () {
    final recetas = parsearRecetas(File('assets/recetas.json').readAsStringSync(), catalogoDelArchivo());
    expect(recetas, isNotEmpty);
    const p = Perfil(gastoBase: 2000, gastoExtraPuesto: 500, objetivo: Objetivo.bajar);
    for (final r in recetas) {
      final a = ajustarReceta(r, metaPorComida(p, r.tipoComida));
      for (final i in a.ingredientes) {
        expect(i.cantidad, inInclusiveRange(i.ingrediente.minimo, i.ingrediente.maximo));
      }
    }
  });

  group('proteína', () {
    const proteico = Alimento(
        id: 'pollo', nombre: 'Pollo', grupo: 'proteina-principal', unidad: 'g', kcalPor100: 120, proteinaPor100: 22.5);
    const arroz = Alimento(
        id: 'arroz', nombre: 'Arroz', grupo: 'cereal', unidad: 'g', kcalPor100: 360, proteinaPor100: 7);
    const aceite = Alimento(id: 'aceite', nombre: 'Aceite', grupo: 'aceite', unidad: 'ml', kcalPor100: 884);
    Receta receta() => const Receta(
          id: 'r',
          titulo: 'Prueba',
          descripcion: '',
          tipoComida: TipoComida.almuerzo,
          pasos: [],
          ingredientes: [
            Ingrediente(alimento: proteico, cantidad: 100), // 22,5 g, fijo
            Ingrediente(alimento: arroz, cantidad: 70, ajustable: true, minimo: 30, maximo: 100),
            Ingrediente(alimento: aceite, cantidad: 10, ajustable: true, minimo: 3, maximo: 15),
          ],
        );

    test('si falta proteína agranda la fuente de proteína y saca kcal de lo demás', () {
      final sin = ajustarReceta(receta(), 500);
      final con = ajustarReceta(receta(), 500, metaProteina: 32);
      expect(sin.proteina, lessThan(30));
      expect(con.alcanzoProteina, isTrue);
      expect(con.proteina, greaterThanOrEqualTo(32 * 0.9));
      expect(con.ingredientes[0].cantidad, greaterThan(100));
      // El pollo no pasa de la mitad más.
      expect(con.ingredientes[0].cantidad, lessThanOrEqualTo(150));
      // Las kcal siguen en la meta: bajaron el aceite o el arroz.
      expect(con.alcanzoMeta, isTrue);
      expect(con.ingredientes[2].cantidad + con.ingredientes[1].cantidad,
          lessThan(sin.ingredientes[2].cantidad + sin.ingredientes[1].cantidad));
      expect(con.resumenCambios, contains('más pollo'));
    });

    test('si ya llega a la proteína no cambia nada por ella', () {
      final a = ajustarReceta(receta(), 500);
      final b = ajustarReceta(receta(), 500, metaProteina: 20);
      expect([for (final i in b.ingredientes) i.cantidad], [for (final i in a.ingredientes) i.cantidad]);
      expect(b.faltaProteina, 0);
    });

    test('hay un tope: no se duplica el plato para llegar', () {
      final a = ajustarReceta(receta(), 500, metaProteina: 80);
      expect(a.ingredientes[0].cantidad, 150);
      expect(a.alcanzoProteina, isFalse);
      expect(a.faltaProteina, greaterThan(0));
    });

    test('la proteína del día se reparte entre las comidas', () {
      const p = Perfil(gastoBase: 2200, pesoKg: 65, actividad: Actividad.fuerza);
      final total = macrosDe(p).proteina;
      expect(total, closeTo(117, 0.1)); // 1,8 g/kg
      final dia = [TipoComida.desayuno, TipoComida.almuerzo, TipoComida.merienda, TipoComida.cena]
          .fold<double>(0, (s, t) => s + metaProteinaPorComida(p, t)!);
      expect(dia, closeTo(total, 0.1));
      expect(metaProteinaPorComida(const Perfil(gastoBase: 2000), TipoComida.cena), isNull);
    });

    test('con las recetas de verdad, Para vos llega a la proteína de cada comida', () {
      final recetas = parsearRecetas(File('assets/recetas.json').readAsStringSync(), catalogoDelArchivo());
      const p = Perfil(gastoBase: 2200, gastoExtraPuesto: 300, pesoKg: 65, actividad: Actividad.fuerza);
      for (final tipo in [TipoComida.desayuno, TipoComida.almuerzo, TipoComida.merienda, TipoComida.cena]) {
        final opciones = [for (final r in recetas.where((r) => r.tipoComida == tipo)) ajustarParaPerfil(r, p)]
          ..sort((a, b) => a.encaje.compareTo(b.encaje));
        final mejor = opciones.first;
        expect(mejor.alcanzoProteina, isTrue, reason: '$tipo: ${mejor.receta.id} ${mejor.proteina}/${mejor.metaProteina}');
        expect(mejor.desvio, lessThan(0.15), reason: '$tipo: ${mejor.receta.id} ${mejor.kcal}/${mejor.meta}');
        for (final i in mejor.ingredientes) {
          expect(i.cantidad, greaterThanOrEqualTo(i.ingrediente.minimo));
        }
      }
    });
  });

  group('metas de hoy', () {
    const p = Perfil(gastoBase: 2000, pesoKg: 65, actividad: Actividad.fuerza);
    test('sin nada comido son las de siempre', () {
      final m = metasDeHoy(p);
      expect(m[TipoComida.almuerzo]!.kcal, metaPorComida(p, TipoComida.almuerzo));
      expect(m[TipoComida.cena]!.proteina, metaProteinaPorComida(p, TipoComida.cena));
    });

    test('lo que falta del día se reparte entre lo que no se comió', () {
      // Desayuno de 500 kcal y 30 g; después entrenó 600 kcal.
      final m = metasDeHoy(p.conGastoExtra(600),
          hechas: {TipoComida.desayuno}, kcalComidas: 500, proteinaComida: 30);
      // Quedan 2100 kcal para el 75 % del día: almuerzo 35/75.
      expect(m[TipoComida.almuerzo]!.kcal, closeTo(2100 * 0.35 / 0.75, 0.01));
      expect(m[TipoComida.desayuno]!.kcal, metaPorComida(p.conGastoExtra(600), TipoComida.desayuno));
      final total = [TipoComida.almuerzo, TipoComida.merienda, TipoComida.cena]
          .fold<double>(0, (s, t) => s + m[t]!.kcal);
      expect(total, closeTo(2100, 0.01));
      expect(m[TipoComida.snack]!.kcal, m[TipoComida.merienda]!.kcal);
    });

    test('si se comió de más, achica pero no menos de la mitad', () {
      final m = metasDeHoy(p, hechas: {TipoComida.desayuno}, kcalComidas: 1900);
      expect(m[TipoComida.cena]!.kcal, metaPorComida(p, TipoComida.cena) * 0.5);
    });
  });
}
