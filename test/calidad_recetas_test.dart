import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/models/receta.dart';

import 'ayuda.dart';

/// Recetas que tienen que pasar la vara de calidad de docs/recetas_calidad.md.
/// Una receta nueva se suma acá.
const _conVara = [
  'fideos-integrales-atun-espinaca',
  'dal-lentejas-espinaca-arroz',
  'ensalada-alubias-atun-morron',
  'pollo-garbanzos-zapallo-asadera',
  'merluza-horno-arroz-chauchas',
  'sopa-merluza-verduras',
  'hamburguesas-atun-avena-boniato',
  'revuelto-claras-espinaca-pan-integral',
  'porotos-soja-tostados',
  'yogur-proteico-frutillas-almendras',
  'arroz-integral-lentejas-repollo-huevo',
  'fideos-integrales-tuco-lentejas-soja',
  'pollo-guisado-lentejas-acelga',
  'ensalada-lentejas-arroz-huevo-tomate',
  'tortillas-integrales-porotos-repollo',
  'sopa-lentejas-fideos-integrales',
  'hamburguesas-porotos-negros-avena',
  'pastel-soja-lentejas-pure-zapallo',
  'merluza-pure-zapallo-ensalada-repollo',
  'tortilla-horno-acelga-papa-porotos',
  'porotos-salsa-tostadas-huevo',
  'huevos-salsa-tomate-acelga-pan',
  'yogur-cacao-banana-avena',
  'licuado-naranja-banana-yogur',
  'hummus-lentejas-bastones',
];

const _verduras = {'verdura-acompanamiento', 'verdura-cruda', 'hoja-verde'};
const _integrales = {
  'arroz-integral',
  'fideos-integrales',
  'avena',
  'salvado-avena',
  'pan-integral',
  'pan-centeno',
  'harina-integral',
  'quinoa',
};
const _pescados = {'merluza', 'bacalao', 'salmon', 'atun-al-agua'};

void main() {
  final catalogo = catalogoDelArchivo();
  final recetas = {for (final r in parsearRecetas(File('assets/recetas.json').readAsStringSync(), catalogo)) r.id: r};

  double total(Receta r, String nutriente) =>
      r.ingredientes.fold(0, (s, i) => s + (i.alimento.nutrientes[nutriente] ?? 0) * i.cantidad / 100);
  double gramos(Receta r, bool Function(String id, String grupo) cumple) =>
      r.ingredientes.where((i) => cumple(i.alimento.id, i.alimento.grupo)).fold(0, (s, i) => s + i.cantidad);

  for (final id in _conVara) {
    test('$id pasa la vara de calidad', () {
      final r = recetas[id];
      expect(r, isNotNull, reason: '$id no está en recetas.json');
      final kcal = total(r!, 'energia');
      // Al menos 20 % de las kcal como proteína (5 g cada 100 kcal).
      expect(total(r, 'proteina') / kcal * 100, greaterThanOrEqualTo(5), reason: '$id: proteína');
      // Fibra: al menos 14 g cada 1000 kcal (la referencia de la DRI).
      expect(total(r, 'fibra') / kcal * 1000, greaterThanOrEqualTo(14), reason: '$id: fibra');
      // Grasa saturada: menos del 10 % de las kcal.
      expect(total(r, 'saturadas') * 9 / kcal, lessThan(0.10), reason: '$id: saturadas');
      if (r.tipoComida == TipoComida.almuerzo || r.tipoComida == TipoComida.cena) {
        expect(
          r.ingredientes.map((i) => i.alimento.id).toSet().intersection(_pescados).isNotEmpty ||
              gramos(r, (id, g) => _integrales.contains(id)) >= 25 ||
              gramos(r, (id, g) => g == 'legumbre') >= 40,
          isTrue,
          reason: '$id: integral, legumbre o pescado',
        );
        expect(
          gramos(r, (id, g) => _verduras.contains(g) || id == 'zapallo'),
          greaterThanOrEqualTo(150),
          reason: '$id: verdura',
        );
      }
    });
  }
}
