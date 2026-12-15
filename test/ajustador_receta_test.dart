import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/logic/ajustador_receta.dart';
import 'package:recetas/logic/calculo_calorico.dart';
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
      const p = Perfil(gastoBase: 2000, gastoExtra: 500, objetivo: Objetivo.bajar);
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
    const p = Perfil(gastoBase: 2000, gastoExtra: 500, objetivo: Objetivo.bajar);
    for (final r in recetas) {
      final a = ajustarReceta(r, metaPorComida(p, r.tipoComida));
      for (final i in a.ingredientes) {
        expect(i.cantidad, inInclusiveRange(i.ingrediente.minimo, i.ingrediente.maximo));
      }
    }
  });
}
