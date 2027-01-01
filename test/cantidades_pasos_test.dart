import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/logic/pasos.dart';
import 'package:recetas/models/ingrediente.dart';
import 'package:recetas/models/pais.dart';

import 'ayuda.dart';

void main() {
  final catalogo = catalogoDelArchivo(Pais.uruguay);
  Ingrediente ing(String id, double cantidad) => Ingrediente(alimento: catalogo.obtener(id), cantidad: cantidad);

  List<String> pasos(List<String> texto, List<Ingrediente> ings, {double porciones = 1, String idioma = 'es'}) => [
        for (final p in resolverPasos(texto, ings, idioma: idioma, cantidadDe: (i) => i.cantidad * porciones)) textoDePaso(p),
      ];

  test('cada ingrediente dice su cantidad la primera vez, para todas las porciones', () {
    final ings = [ing('lentejas', 80), ing('huevos', 44)];
    const texto = ['Hervir {el lentejas}.', 'Batir {el huevos} y sumar {el lentejas}.'];
    expect(pasos(texto, ings), ['Hervir las lentejas (80 g).', 'Batir los huevos (1 mediano) y sumar las lentejas.']);
    expect(pasos(texto, ings, porciones: 2).first, 'Hervir las lentejas (160 g).');
    // Sin cantidades, el texto de siempre.
    expect(textoDePaso(resolverPasos(texto, ings, idioma: 'es').first), 'Hervir las lentejas.');
  });

  test('las partes se reparten y el resto es lo que queda', () {
    final aceite = [ing('pechuga-pollo', 90)];
    expect(
      pasos(['Dorar la mitad {del pechuga-pollo}.', 'Sumar el resto {del pechuga-pollo}.', 'Servir {el pechuga-pollo}.'], aceite),
      ['Dorar la mitad de la pechuga de pollo (45 g).', 'Sumar el resto de la pechuga de pollo (45 g).', 'Servir la pechuga de pollo.'],
    );
    expect(
      pasos(['Un tercio {del pechuga-pollo}.', 'Otro tercio {del pechuga-pollo} y el resto {del pechuga-pollo}.'], aceite),
      ['Un tercio de la pechuga de pollo (30 g).', 'Otro tercio de la pechuga de pollo (30 g) y el resto de la pechuga de pollo (30 g).'],
    );
  });

  test('lo escrito en el paso va a las mismas porciones que los ingredientes', () {
    final p = resolverPasos(
      ['Hervir {el lentejas} en 1 litro de agua.'],
      [ing('lentejas', 80)],
      idioma: 'es',
      cantidadDe: (i) => i.cantidad * 2,
      factor: 2 / 4,
    );
    expect(textoDePaso(p.single), 'Hervir las lentejas (160 g) en 500 ml de agua.');
  });

  test('donde no se sabe cuánto va, no hay número', () {
    final ings = [ing('lentejas', 80)];
    expect(pasos(['Un poco {del lentejas}.', 'El resto {del lentejas}.', 'Servir {el lentejas}.'], ings),
        ['Un poco de las lentejas.', 'El resto de las lentejas.', 'Servir las lentejas.']);
    expect(pasos(['Con 40 g de {lentejas}.'], ings), ['Con 40 g de lentejas.']);
    expect(pasos(['Sumar {el lentejas} (40 g por persona).'], ings), ['Sumar las lentejas (40 g por persona).']);
  });

  test('la cantidad va después de las palabras que siguen al nombre', () {
    final ings = [ing('porotos-negros', 60)];
    expect(pasos(['Usar {el porotos-negros} {porotos-negros:hervido} (remojo de una noche).'], ings),
        ['Usar los porotos negros hervidos (60 g secos, remojo de una noche).']);
  });

  test('con un reemplazo, la cantidad es la del que entró y el seitán no lleva la del gluten', () {
    final pollo = ing('pechuga-pollo', 150);
    final soja = pollo.equivalenteCon(catalogo.obtener('soja-texturizada'));
    expect(pasos(['Dorar {el pechuga-pollo}.'], [soja]).first,
        startsWith('Hidratar la soja texturizada (${soja.cantidad.round()} g) 10 minutos'));
    final gluten = pollo.equivalenteCon(catalogo.obtener('gluten-trigo'));
    expect(pasos(['Dorar {el pechuga-pollo}.'], [gluten]).last, 'Dorar el seitán.');
  });

  for (final pais in Pais.values) {
    test('en ${pais.nombre}, solo se suman cantidades y nunca sobre algo vago', () {
      final anterior = paisActual;
      paisActual = pais;
      addTearDown(() => paisActual = anterior);
      final recetas = parsearRecetas(
          File('assets/recetas.json').readAsStringSync(), catalogoDelArchivo(pais), contenidoDelArchivo(pais));
      final vago = RegExp(r'(un poco|unas gotas|um pouco|umas gotas|un hilo|um fio) (de|do|da)((?! y | e | con | com )[^.,;()])*$');
      var conCantidad = 0;
      for (final r in recetas) {
        final sin = resolverPasos(r.pasos, r.ingredientes);
        final con = resolverPasos(r.pasos, r.ingredientes, cantidadDe: (i) => i.cantidad * r.rinde);
        expect(con.length, sin.length, reason: r.id);
        for (final (k, paso) in con.indexed) {
          var antes = '';
          for (final t in paso) {
            if (t.estado == EstadoTramo.cantidad) {
              conCantidad++;
              expect(t.texto, matches(r'^ \([\d¼½¾]'), reason: r.id);
              expect(vago.hasMatch(antes), isFalse, reason: '${r.id}: $antes${t.texto}');
            }
            antes += t.texto;
          }
          expect('('.allMatches(antes).length, ')'.allMatches(antes).length, reason: '${r.id}: $antes');
          expect(antes, isNot(contains(') (')), reason: r.id);
          
          expect(antes.length, greaterThanOrEqualTo(textoDePaso(sin[k]).length), reason: r.id);
        }
      }
      expect(conCantidad, greaterThan(recetas.length * 4));
    });
  }
}
