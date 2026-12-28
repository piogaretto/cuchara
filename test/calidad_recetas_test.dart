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
  'carbonada-zapallo-choclo',
  'locro-liviano-cerdo',
  'feijoada-liviana-kale-naranja',
  'nalga-ensalada-tibia-lentejas',
  'tabule-burgol-pollo-garbanzos',
  'milanesas-nalga-avena-ensalada',
  'wok-cerdo-fideos-integrales',
  'ensalada-sardinas-papa-chauchas',
  'bowl-carne-porotos-negros-palta',
  'cazuela-mondongo-garbanzos',
  'curry-pollo-coliflor-yogur',
  'pescadilla-horno-papas-tomate-porotos',
  'moqueca-liviana-tilapia',
  'arroz-integral-caballa-arvejas',
  'pastel-carne-lentejas-pure-coliflor',
  'berenjenas-rellenas-carne-burgol',
  'crema-brocoli-arvejas-partidas',
  'pita-integral-pollo-pepino-yogur',
  'cuadril-chimichurri-ensalada-porotos',
  'albondigas-carne-avena-tuco-zapallitos',
  'caldo-verde-alubias-pollo',
  'arroz-integral-mejillones',
  'tofu-salsa-mani-brocoli-arroz',
  'pejerrey-avena-boniato-ensalada',
  'cebada-lentejas-champinones-huevo',
  'avena-pera-nueces-canela',
  'tostadas-palta-huevo-tomate',
  'yogur-kiwi-salvado-semillas',
  'panqueques-integrales-requeson-frutillas',
  'licuado-verde-kiwi-espinaca',
  'tostadas-garbanzos-tomate-pepino',
  'muffins-avena-arandanos-yogur',
  'yogur-ciruelas-almendras-avena',
  'budin-integral-manzana-nueces',
  'faina-horno-tomate',
  'muffins-huevo-brocoli-avena',
  'bolitas-datiles-mani-cacao',
  'fideos-integrales-acelga-mani-porotos',
  'tortitas-arvejas-avena-repollo',
  'galletas-saladas-integrales-lino',
  'puchero-magro-garbanzos',
  'guiso-arroz-integral-porotos-soja',
  'ensalada-garbanzos-remolacha-huevo',
  'fideos-integrales-coliflor-sardinas',
  'sopa-lentejas-rojas-zanahoria-jengibre',
  'zapallo-asado-garbanzos-yogur',
  'croquetas-caballa-papa-avena',
  'avena-remojada-zanahoria-pasas',
  'revuelto-porotos-morron-pan',
  'pan-integral-avena-semillas',
  'licuado-frutillas-soja-lino',
  'mousse-requeson-cacao-banana',
  'galletas-avena-manzana-pasas',
  'dip-porotos-negros-morron-bastones',
  'bocaditos-pepino-atun-porotos',
  'bowl-acai-yogur-banana',
  'quinoa-cremosa-manzana-nueces',
  'omelette-avena-verduras',
  'pita-integral-huevo-espinaca',
  'yogur-mango-coco-chia',
  'panqueques-espinaca-ricota',
  'avena-horno-arandanos',
  'pollo-mostaza-burgol-brocoli',
  'wok-pollo-brocoli-mani',
  'fideos-integrales-lentejas-champinones',
  'ensalada-quinoa-porotos-negros-choclo',
  'merluza-tomate-garbanzos-espinaca',
  'cerdo-repollo-colorado-manzana-lentejas',
  'bife-criolla-papas-porotos',
  'morrones-rellenos-carne-quinoa',
  'arroz-integral-calamares-arvejas',
  'porotos-tropeiro-liviano',
  'garbanzos-especiados-arroz-integral',
  'ensalada-pollo-lentejas-naranja',
  'hamburguesas-merluza-avena-ensalada',
  'zapallitos-rellenos-atun-arroz',
  'pastel-atun-pure-coliflor-papa',
  'crema-arvejas-puerro-huevo',
  'sopa-porotos-negros-huevo',
  'pizza-integral-verduras-atun',
  'tarta-integral-puerro-espinaca-ricota',
  'tofu-pomarola-pure-brocoli',
  'chupin-pescado-papas-garbanzos',
  'guiso-porotos-acelga-calabaza',
  'ensalada-tibia-cebada-pollo-remolacha',
  'hummus-remolacha-bastones',
  'muffins-manzana-salvado',
  'helado-yogur-frutillas',
  'edamame-sesamo',
  'tostadas-centeno-ricota-pera',
  'licuado-mango-avena-yogur',
  'galletas-garbanzo-mani-cacao',
  'mousse-palta-cacao',
  'rollitos-lechuga-pollo-zanahoria',
  'copa-yogur-papaya-lino',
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
  'burgol',
  'pan-pita-integral',
  'cebada-integral',
};
const _pescados = {
  'merluza',
  'bacalao',
  'salmon',
  'atun-al-agua',
  'pescadilla',
  'tilapia',
  'pejerrey',
  'caballa-lata',
  'sardinas-lata',
};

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
