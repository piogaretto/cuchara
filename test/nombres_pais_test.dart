import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/logic/buscar_alimentos.dart';
import 'package:recetas/logic/pasos.dart';
import 'package:recetas/models/alimento.dart';
import 'package:recetas/models/pais.dart';
import 'package:recetas/models/receta.dart';

import 'ayuda.dart';

/// Lo que no se dice en Nicaragua, Honduras, El Salvador ni Guatemala.
const _ajenasCentroamerica = {
  'boniatos?|batatas?': 'camote',
  'bananas?(?! split)': 'banano',
  'refrescos?': 'gaseosa',
  'chauchas?': 'ejotes',
  'morr[oó]n(es)?|locotes?': 'chile dulce',
  'pimentón': 'paprika',
  'anan[aá]s?': 'piña',
  'paltas?': 'aguacate',
  'porotos?|alubias?': 'frijoles',
  'choclos?': 'elote',
  'frutillas?': 'fresas',
  'duraznos?|damascos?': 'melocotón, albaricoque',
  'zapall(it)?os?|calabac[ií]n(es)?': 'ayote, zucchini',
  'pomelos?': 'toronja',
  'soja': 'soya',
  'manteca(?! de (cerdo|cacao))': 'mantequilla',
  'carne picada': 'carne molida',
  'mandioca': 'yuca',
  'galletitas?': 'galletas',
  'frankfurters?|panchos?': 'salchichas, hot dog',
  'muzzarella': 'mozzarella',
  'panceta': 'tocino',
  'heladera|freezer': 'refrigeradora, congelador',
  'asadera|placa|repasador|mesada': 'bandeja, paño, mesa',
  'verdeo': 'cebollín',
  'requesón': 'queso cottage',
  'pop|pochoclo': 'palomitas',
  'tuco': 'salsa de tomate',
  r'\d,\d': 'punto decimal',
};

/// Palabras que en ese país no se usan para ese alimento, y cómo se dice.
/// Una receta o un alimento nuevo que las traiga necesita su versión en
/// `assets/contenido_ar.json` (Argentina), `assets/contenido_pt.json`
/// (Brasil) o, si es de Uruguay, corregirse en el original. Los de Chile y
/// Paraguay salen de `tool/generar_contenido_paises.py`: correrlo, y si la
/// palabra no está en sus tablas, sumarla.
const _ajenas = {
  Pais.uruguay: {
    'batatas?': 'boniato',
    'gaseosas?': 'refresco',
    'pochoclo': 'pop',
    'anco': 'calabacín',
    'pasta de maní': 'mantequilla de maní',
  },
  Pais.argentina: {
    'boniatos?': 'batata',
    'refrescos?': 'gaseosa',
    'pop': 'pochoclo',
    'calabac[ií]n(es)?': 'calabaza',
    'mantequilla de': 'pasta de',
    'frankfurters?': 'salchichas',
    'requesón': 'queso cottage',
    'queso magro': 'queso cremoso light',
    'porotos frutilla': 'porotos cranberry',
    'pulpa de tomate': 'puré de tomate',
    'plantillas': 'vainillas',
    'cocoa': 'cacao',
  },
  Pais.chile: {
    'boniatos?|batatas?': 'camote',
    'bananas?(?! split)': 'plátano',
    'refrescos?|gaseosas?': 'bebida',
    'chauchas?': 'porotos verdes',
    'morr[oó]n(es)?|locotes?': 'pimentón',
    'remolachas?': 'betarraga',
    'anan[aá]s?': 'piña',
    'zapallitos?|zucchini': 'zapallo italiano',
    'calabac[ií]n(es)?': 'zapallo butternut',
    'soja': 'soya',
    'manteca(?! de (cerdo|cacao))': 'mantequilla',
    'carne picada': 'carne molida',
    'mandioca': 'yuca',
    'galletitas?': 'galletas',
    'frankfurters?|panchos?': 'vienesas, hot dog',
    'muzzarella': 'mozzarella',
    'panceta': 'tocino',
    'heladera': 'refrigerador',
    'asadera': 'bandeja',
    'meriendas?': 'once',
    'dulce de leche': 'manjar',
    'mejillones|mondongo|cuadril|peceto|nalga': 'choritos, guatitas, asiento, pollo ganso, posta negra',
    'requesón': 'queso cottage',
    'pop|pochoclo': 'cabritas',
    'vos|tenés|querés|podés|usás|hacés': 'tú',
  },
  Pais.paraguay: {
    'boniatos?|camotes?': 'batata',
    'refrescos?': 'gaseosa',
    'morr[oó]n(es)?': 'locote',
    'paltas?': 'aguacate',
    'anan[aá]s?': 'piña',
    'papayas?': 'mamón',
    'maracuy[aá]': 'mburucuyá',
    'calabac[ií]n(es)?': 'calabaza',
    'carne picada': 'carne molida',
    'requesón': 'queso cottage',
    'queso magro': 'queso light',
    'pop|pochoclo': 'pororó',
    'frankfurters?': 'salchichas',
    'nalga': 'carnaza negra',
  },
  Pais.bolivia: {
    'boniatos?|batatas?': 'camote',
    'refrescos?': 'gaseosa',
    'chauchas?': 'vainitas',
    'porotos?': 'frijoles',
    'quinoa': 'quinua',
    'anan[aá]s?': 'piña',
    'calabac[ií]n(es)?|zucchini': 'zapallo butternut, zapallito italiano',
    'soja': 'soya',
    'manteca(?! de (cerdo|cacao))': 'mantequilla',
    'carne picada': 'carne molida',
    'mandioca': 'yuca',
    'galletitas?': 'galletas',
    'frankfurters?|panchos?': 'salchichas, hot dog',
    'muzzarella': 'mozzarella',
    'panceta': 'tocino',
    'heladera': 'refrigerador',
    'asadera': 'bandeja',
    'requesón': 'queso cottage',
    'vos|tenés|querés|podés|usás|hacés': 'tú',
    'morr[oó]n(es)?': 'pimentón o pimiento',
    'mondongo': 'panza',
    'pop|pochoclo': 'pipoca',
  },
  Pais.peru: {
    'boniatos?|batatas?': 'camote',
    'refrescos?': 'gaseosa',
    'chauchas?': 'vainitas',
    'porotos?': 'frijoles',
    'quinoa': 'quinua',
    'anan[aá]s?': 'piña',
    'calabac[ií]n(es)?|zucchini': 'zapallo butternut, zapallito italiano',
    'soja': 'soya',
    'manteca(?! de (cerdo|cacao))': 'mantequilla',
    'carne picada': 'carne molida',
    'mandioca': 'yuca',
    'galletitas?': 'galletas',
    'frankfurters?|panchos?': 'salchichas, hot dog',
    'muzzarella': 'mozzarella',
    'panceta': 'tocino',
    'heladera': 'refrigerador',
    'asadera': 'bandeja',
    'requesón': 'queso cottage',
    'vos|tenés|querés|podés|usás|hacés': 'tú',
    'morr[oó]n(es)?': 'pimentón o pimiento',
    'bananas?(?! split)': 'plátano',
    'frutillas?': 'fresa',
    'remolachas?': 'beterraga',
    'repollos?': 'col',
    'puerros?': 'poro',
    'jengibre': 'kion',
    'cilantro': 'culantro',
    'camar[oó]n(es)?': 'langostinos',
    'mejillones': 'choros',
    'dulce de leche': 'manjar blanco',
    'meriendas?': 'lonche',
    'pop|pochoclo': 'canchita',
  },
  Pais.ecuador: {
    'boniatos?|batatas?': 'camote',
    'bananas?(?! split)|bananos?': 'guineo',
    'refrescos?': 'gaseosa',
    'chauchas?|habichuelas?': 'vainitas',
    'morr[oó]n(es)?|pimentón': 'pimiento, paprika',
    'anan[aá]s?': 'piña',
    'paltas?': 'aguacate',
    'zapallitos?': 'zucchini',
    'calabac[ií]n(es)?': 'zapallo butternut',
    'porotos?|frijoles': 'fréjoles',
    'repollos?': 'col',
    'soja': 'soya',
    'manteca(?! de (cerdo|cacao))': 'mantequilla',
    'carne picada': 'carne molida',
    'mandioca': 'yuca',
    'galletitas?': 'galletas',
    'frankfurters?|panchos?': 'salchichas, hot dog',
    'heladera|freezer|asadera': 'refrigeradora, congelador, bandeja',
    // En Ecuador la merienda es la cena.
    'meriendas?': 'refrigerio',
    'mondongo|cuadril|peceto|nalga': 'guatita, cadera, salón, pulpa negra',
    'requesón|dulce de leche|pop|pochoclo': 'queso cottage, manjar de leche, canguil',
    'vos|tenés|querés|podés|usás|hacés': 'tú',
  },
  Pais.colombia: {
    'boniatos?|camotes?': 'batata',
    'bananas?(?! split)|guineos?': 'banano',
    'refrescos?': 'gaseosa',
    'chauchas?|vainitas?': 'habichuelas',
    'morr[oó]n(es)?': 'pimentón',
    'anan[aá]s?': 'piña',
    'paltas?': 'aguacate',
    'frutillas?': 'fresas',
    'choclos?': 'maíz tierno',
    'zapall(ito|o)s?|zucchini': 'calabacín, ahuyama',
    'porotos?': 'fríjoles',
    'soja': 'soya',
    'manteca(?! de (cerdo|cacao))': 'mantequilla',
    'carne picada': 'carne molida',
    'mandioca': 'yuca',
    'galletitas?': 'galletas',
    'frankfurters?|panchos?': 'salchichas, perro caliente',
    'heladera|freezer|asadera': 'nevera, congelador, bandeja',
    'cuadril|peceto|nalga': 'cadera, muchacho, centro de pierna',
    'requesón|dulce de leche|pop|pochoclo': 'queso cottage, arequipe, crispetas',
    'vos|tenés|querés|podés|usás|hacés': 'tú',
  },
  Pais.nicaragua: {..._ajenasCentroamerica, 'cuadril|nalga|peceto': 'cabeza de lomo, posta de pierna, mano de piedra'},
  Pais.honduras: {..._ajenasCentroamerica, 'ejotes?': 'habichuelas', 'cuadril|nalga|peceto': 'cabeza de lomo, tajo negro, mano de piedra'},
  Pais.elSalvador: {..._ajenasCentroamerica, 'cuadril|nalga|peceto': 'solomo, posta negra, salón'},
  Pais.guatemala: {..._ajenasCentroamerica, 'meriendas?': 'refacción', 'palomitas': 'poporopos', 'cuadril|nalga|peceto': 'rochoy, posta, bolovique'},
  Pais.venezuela: {
    'anan[aá]s?': 'piña',
    'paltas?': 'aguacate',
    'frutillas?': 'fresa',
    'porotos?': 'frijoles',
    'soja': 'soya',
    'manteca(?! de (cerdo|cacao))': 'mantequilla',
    'carne picada': 'carne molida',
    'mandioca': 'yuca',
    'galletitas?': 'galletas',
    'muzzarella': 'mozzarella',
    'heladera': 'nevera o refrigeradora',
    'asadera': 'bandeja',
    'requesón': 'queso cottage',
    'choclos?': 'maíz o elote',
    'morr[oó]n(es)?': 'pimentón o chile dulce',
    'pop|pochoclo': 'cotufas, millo o palomitas',
    'cuadril|peceto|nalga|mondongo a la uruguaya': 'los cortes de allá',
    'panceta': 'tocineta',
    'chauchas?': 'vainitas, habichuelas o vainicas',
    'frankfurters?|panchos?': 'salchichas, perros calientes',
    'boniatos?|camotes?': 'batata',
    'bananas?(?! split)': 'cambur',
    'papayas?': 'lechosa',
    'sand[ií]as?': 'patilla',
    'zapallos?': 'auyama',
    'vos|tenés|querés|podés|usás|hacés': 'tú',
  },
  Pais.panama: {
    'boniatos?|batatas?': 'camote',
    'anan[aá]s?': 'piña',
    'paltas?': 'aguacate',
    'frutillas?': 'fresa',
    'porotos?(?! (rojos|chilenos))': 'frijoles',
    'soja': 'soya',
    'manteca(?! de (cerdo|cacao))': 'mantequilla',
    'carne picada': 'carne molida',
    'mandioca': 'yuca',
    'galletitas?': 'galletas',
    'muzzarella': 'mozzarella',
    'heladera': 'nevera o refrigeradora',
    'asadera': 'bandeja',
    'requesón': 'queso cottage',
    'choclos?': 'maíz o elote',
    'calabac[ií]n(es)?': 'zucchini o ayote',
    'morr[oó]n(es)?': 'pimentón o chile dulce',
    'pop|pochoclo': 'cotufas, millo o palomitas',
    'cuadril|peceto|nalga|mondongo a la uruguaya': 'los cortes de allá',
    'panceta': 'tocineta',
    'chauchas?': 'vainitas, habichuelas o vainicas',
    'frankfurters?|panchos?': 'salchichas, perros calientes',
    'bananas?(?! split)': 'guineo',
    'vos|tenés|querés|podés|usás|hacés': 'tú',
  },
  Pais.costaRica: {
    'boniatos?|batatas?': 'camote',
    'anan[aá]s?': 'piña',
    'paltas?': 'aguacate',
    'frutillas?': 'fresa',
    'porotos?': 'frijoles',
    'soja': 'soya',
    'manteca(?! de (cerdo|cacao))': 'mantequilla',
    'carne picada': 'carne molida',
    'mandioca': 'yuca',
    'galletitas?': 'galletas',
    'muzzarella': 'mozzarella',
    'heladera': 'nevera o refrigeradora',
    'asadera': 'bandeja',
    'requesón': 'queso cottage',
    'choclos?': 'maíz o elote',
    'calabac[ií]n(es)?': 'zucchini o ayote',
    'morr[oó]n(es)?': 'pimentón o chile dulce',
    'pop|pochoclo': 'cotufas, millo o palomitas',
    'cuadril|peceto|nalga|mondongo a la uruguaya': 'los cortes de allá',
    'panceta': 'tocineta',
    'chauchas?': 'vainitas, habichuelas o vainicas',
    'frankfurters?|panchos?': 'salchichas, perros calientes',
    'bananas?(?! split)': 'banano',
    'zapallos?': 'ayote',
  },
  Pais.espana: {
    'acá': 'aquí',
    'batatas?|camotes?': 'boniato',
    'bananas?(?! split)': 'plátano',
    'porotos?|frijoles|chauchas?': 'alubias, judías verdes',
    'arvejas?': 'guisantes',
    'papas?(?! fritas de)': 'patata',
    'paltas?': 'aguacate',
    'choclos?': 'maíz',
    'frutillas?': 'fresa',
    'duraznos?|damascos?|pel[oó]n': 'melocotón, albaricoque, nectarina',
    'anan[aá]s?': 'piña',
    'maní': 'cacahuete',
    'morr[oó]n(es)?': 'pimiento',
    'zapallos?|zapallitos?|zucchini': 'calabaza, calabacín',
    'mandioca': 'yuca',
    'descremad[oa]s?': 'desnatado',
    'crema de leche': 'nata',
    'galletitas?': 'galletas',
    'frankfurters?|panchos?': 'salchichas, perrito',
    'muzzarella': 'mozzarella',
    'panceta': 'beicon',
    'heladera|freezer': 'nevera, congelador',
    'asadera|repasador': 'bandeja, paño',
    'panqueques?|milanesas?|budín': 'tortitas, escalope, bizcocho',
    'cuadril|nalga|peceto|mondongo|vac[ií]o|bondiola': 'cadera, tapa, redondo, callos, falda, cabecero',
    'porci[oó]n(es)?': 'ración',
    'jugos? de (naranja|limón|manzana|uva|tomate|pomelo)': 'zumo',
    'pop|pochoclo': 'palomitas',
    'livian[oa]s?|tibi[oa]s?': 'ligero, templado',
    'vos|tenés|querés|podés|usás|hacés': 'tú',
  },
  Pais.mexico: {
    'boniatos?|batatas?': 'camote',
    'bananas?(?! split)|bananos?': 'plátano',
    'chauchas?|vainitas?': 'ejotes',
    'choclos?': 'elote',
    'tomates?(?! verde| \\(tomatillo)(?<!pasta de tomate|puré de tomate|jugo de tomate)': 'jitomate',
    'arvejas?|guisantes?': 'chícharos',
    'morr[oó]n(es)?|pimentón': 'pimiento, páprika',
    'anan[aá]s?': 'piña',
    'paltas?': 'aguacate',
    'frutillas?': 'fresas',
    'remolachas?': 'betabel',
    'repollos?': 'col',
    'puerros?': 'poro',
    'zapall(ito|o)s?|zucchini|calabac[ií]n(es)?': 'calabacita, calabaza',
    'porotos?': 'frijoles',
    'soja': 'soya',
    'maní|cacahuetes?': 'cacahuate',
    'sésamo': 'ajonjolí',
    'caballa': 'macarela',
    'manteca(?! de (cerdo|cacao))': 'mantequilla',
    'carne picada': 'carne molida',
    'mandioca': 'yuca',
    'galletitas?': 'galletas',
    'ricota': 'requesón',
    'frankfurters?|panchos?': 'salchichas, hot dog',
    'panceta|muzzarella': 'tocino, mozzarella',
    'heladera|freezer|asadera|repasador|ómnibus': 'refrigerador, congelador, charola, trapo, camión',
    'mondongo|cuadril|peceto|nalga|entraña|osobuco': 'panza, aguayón, cuete, pulpa negra, arrachera, chambarete',
    'pop|pochoclo': 'palomitas',
    'pisar(l[oa]s?)?|pisad[oa]s?|rehogar(l[oa]s?)?|rehogad[oa]s?': 'machacar, sofreír',
    'vos|tenés|querés|podés|usás|hacés': 'tú',
  },
  Pais.brasil: {
    'feijão-de-lima': 'feijão-fava',
    'queijo magro': 'queijo minas light',
    // El requesón es cottage; el requeijão cremoso de verdad sí va.
    'requeijão(?! cremoso)': 'cottage',
    'ricota fresca com': 'cottage',
  },
};

void main() {
  final textoRecetas = File('assets/recetas.json').readAsStringSync();
  List<Receta> recetas(Pais p, Catalogo c) => parsearRecetas(textoRecetas, c, contenidoDelArchivo(p));

  for (final pais in Pais.values) {
    group(pais.nombre, () {
      final catalogo = catalogoDelArchivo(pais);
      final suyas = recetas(pais, catalogo);

      test('los alimentos y las recetas no usan palabras de otro país', () {
        final textos = [
          for (final a in catalogo.todos) (a.id, a.nombre),
          for (final r in suyas) ...[
            (r.id, r.titulo),
            (r.id, r.descripcion),
            for (final p in resolverPasos(r.pasos, r.ingredientes, idioma: pais.idioma)) (r.id, textoDePaso(p)),
          ],
        ];
        for (final e in _ajenas[pais]!.entries) {
          final patron = RegExp('(?<![\\p{L}])(${e.key})(?![\\p{L}])', caseSensitive: false, unicode: true);
          expect([for (final (id, t) in textos) if (patron.hasMatch(t)) '$id: $t'], isEmpty,
              reason: 'En ${pais.nombre} se dice ${e.value}');
        }
      });

      test('no hay nombres repetidos', () {
        expect({for (final a in catalogo.todos) a.nombre.toLowerCase()}, hasLength(catalogo.todos.length));
      });
    });
  }

  for (final pais in Pais.values.where((p) => p.idioma == 'es' && p != Pais.uruguay)) {
  test('${pais.nombre}: el contenido solo trae lo que cambia, y de cosas que existen', () {
    final ar = jsonDecode(contenidoDelArchivo(pais)!) as Map<String, dynamic>;
    final uy = catalogoDelArchivo();
    final porId = {for (final r in recetas(Pais.uruguay, uy)) r.id: r};
    (ar['alimentos'] as Map).forEach((id, nombre) => expect(uy.obtener(id).nombre, isNot(nombre), reason: '$id'));
    for (final id in (ar['generos'] as Map).keys) {
      expect(ar['alimentos'], contains(id));
    }
    (ar['recetas'] as Map).forEach((id, t) {
      final r = porId[id];
      expect(r, isNotNull, reason: '$id no existe');
      expect((t as Map).keys.toSet().difference({'titulo', 'descripcion', 'pasos'}), isEmpty, reason: '$id');
      if (t['titulo'] != null) expect(t['titulo'], isNot(r!.titulo), reason: '$id');
      if (t['descripcion'] != null) expect(t['descripcion'], isNot(r!.descripcion), reason: '$id');
      if (t['pasos'] != null) expect(t['pasos'], hasLength(r!.pasos.length), reason: '$id');
    });
  });

  }

  test('en Chile y Paraguay los textos concuerdan con el nombre de allá', () {
    Receta receta(Pais p, String id) => recetas(p, catalogoDelArchivo(p)).firstWhere((r) => r.id == id);
    String pasos(Receta r) => resolverPasos(r.pasos, r.ingredientes, idioma: 'es').map(textoDePaso).join(' ');
    expect(receta(Pais.chile, 'budin-banana-avena').descripcion,
        'Budín húmedo sin azúcar: lo endulzan los plátanos maduros. Diez porciones.');
    expect(receta(Pais.paraguay, 'chili-carne-boniato').titulo, 'Chili de carne con batata asada');
    expect(pasos(receta(Pais.chile, 'merluza-pure-brocoli')), contains('Hervir el camote 15 minutos y pisarlo'));
    expect(pasos(receta(Pais.paraguay, 'merluza-pure-brocoli')), contains('Hervir la batata 15 minutos y pisarla'));
    expect(receta(Pais.bolivia, 'quinoa-cremosa-manzana-nueces').titulo, startsWith('Quinua'));
    // En España las alubias son femeninas y el plátano, masculino.
    final porotos = pasos(receta(Pais.espana, 'hamburguesas-porotos-negros-avena'));
    expect(porotos, contains('remojadas la noche anterior y hervidas'));
    expect(porotos, contains('dejando algunas enteras'));
    expect(pasos(receta(Pais.espana, 'arroz-cubana')), contains('cortarlo a lo largo en dos. Dorarlo'));
    expect(pasos(receta(Pais.espana, 'noquis-zapallo-soja')), contains('hornearla'));
  });

  test('en Ecuador y Colombia los textos concuerdan con el nombre de allá', () {
    Receta receta(Pais p, String id) => recetas(p, catalogoDelArchivo(p)).firstWhere((r) => r.id == id);
    String pasos(Receta r) => resolverPasos(r.pasos, r.ingredientes, idioma: 'es').map(textoDePaso).join(' ');
    expect(receta(Pais.ecuador, 'budin-banana-avena').descripcion,
        'Budín húmedo sin azúcar: lo endulzan los guineos maduros. Diez porciones.');
    expect(receta(Pais.colombia, 'chili-carne-boniato').titulo, 'Chili de carne con batata asada');
    expect(pasos(receta(Pais.ecuador, 'merluza-pure-brocoli')), contains('Hervir el camote 15 minutos y pisarlo'));
    expect(pasos(receta(Pais.colombia, 'merluza-pure-brocoli')), contains('Hervir la batata 15 minutos y pisarla'));
  });

  test('en México los textos concuerdan con el nombre de allá', () {
    final catalogo = catalogoDelArchivo(Pais.mexico);
    final todas = {for (final r in recetas(Pais.mexico, catalogo)) r.id: r};
    String pasos(String id) =>
        resolverPasos(todas[id]!.pasos, todas[id]!.ingredientes, idioma: 'es').map(textoDePaso).join(' ');
    expect(todas['zapallitos-rellenos-soja']!.descripcion, startsWith('Calabacitas ahuecadas y rellenas con soya'));
    expect(todas['torta-invertida-anana']!.titulo, 'Pastel invertido de piña');
    expect(pasos('merluza-pure-brocoli'), contains('Hervir el camote 15 minutos y machacarlo'));
    expect(pasos('ensalada-papa-remolacha-lentejas'), contains('Lavar el betabel sin pelarlo'));
    expect(pasos('sopa-arvejas-huevo'), contains('No hace falta remojarlos'));
    expect(pasos('fideos-salsa-coliflor-soja'), contains('Hervir la pasta seca al dente, escurrirla'));
  });

  test('en Argentina los pasos concuerdan con el nombre de allá', () {
    final ar = catalogoDelArchivo(Pais.argentina);
    final r = recetas(Pais.argentina, ar).firstWhere((r) => r.id == 'merluza-pure-brocoli');
    expect(r.titulo, 'Merluza al limón con puré de batata y brócoli');
    final pasos = resolverPasos(r.pasos, r.ingredientes, idioma: 'es').map(textoDePaso).join(' ');
    expect(pasos, contains('Hervir la batata 15 minutos y pisarla'));
  });

  test('se encuentra un alimento por como se llama en cada país', () {
    for (final (pais, busqueda, id) in [
      (Pais.uruguay, 'batata', 'boniato'),
      (Pais.argentina, 'boniato', 'boniato'),
      (Pais.argentina, 'batata', 'boniato'),
      (Pais.uruguay, 'gaseosa', 'bebida-cola'),
      (Pais.argentina, 'refresco', 'bebida-cola'),
      (Pais.uruguay, 'pochoclo', 'pochoclo'),
      (Pais.argentina, 'requesón', 'requeson'),
      (Pais.argentina, 'pita', 'pan-pita'),
      (Pais.chile, 'morrón', 'morron-rojo'),
      (Pais.chile, 'banana', 'banana'),
      (Pais.chile, 'camote', 'boniato'),
      (Pais.chile, 'trutro', 'pollo-garron'),
      (Pais.paraguay, 'palta', 'palta'),
      (Pais.paraguay, 'locote', 'morron-rojo'),
      (Pais.bolivia, 'locoto', 'aji-picante'),
      (Pais.bolivia, 'papa', 'papa'),
      (Pais.bolivia, 'sillao', 'salsa-soja'),
      (Pais.peru, 'fresa', 'frutillas'),
      (Pais.peru, 'jengibre', 'jengibre'),
      (Pais.peru, 'cilantro', 'cilantro'),
      (Pais.peru, 'arverjita', 'arvejas-frescas'),
      (Pais.venezuela, 'cambur', 'banana'),
      (Pais.venezuela, 'banana', 'banana'),
      (Pais.venezuela, 'caraotas', 'porotos-negros'),
      (Pais.venezuela, 'auyama', 'zapallo'),
      (Pais.venezuela, 'cotufas', 'pochoclo'),
      (Pais.venezuela, 'morrón', 'morron-rojo'),
      (Pais.panama, 'guineo', 'banana'),
      (Pais.panama, 'frutilla', 'frutillas'),
      (Pais.panama, 'habichuela', 'chauchas'),
      (Pais.costaRica, 'elote', 'choclo'),
      (Pais.costaRica, 'chile dulce', 'morron-rojo'),
      (Pais.costaRica, 'palta', 'palta'),
      (Pais.costaRica, 'natilla', 'crema-acida'),
      (Pais.espana, 'patata', 'papa'),
      (Pais.espana, 'zumo', 'jugo-naranja'),
      (Pais.espana, 'solomillo', 'lomo-vacuno'),
      (Pais.espana, 'palta', 'palta'),
      (Pais.espana, 'poroto', 'porotos-negros'),
      (Pais.uruguay, 'cacahuete', 'mani'),
      (Pais.uruguay, 'patata', 'papa'),
      (Pais.mexico, 'jitomate', 'tomate'),
      (Pais.mexico, 'tomate', 'tomate'),
      (Pais.mexico, 'elote', 'choclo'),
      (Pais.mexico, 'ejote', 'chauchas'),
      (Pais.mexico, 'chícharo', 'arvejas-frescas'),
      (Pais.mexico, 'banana', 'banana'),
      (Pais.mexico, 'aguayón', 'cuadril'),
      (Pais.mexico, 'fideos', 'fideos-secos'),
      (Pais.uruguay, 'jitomate', 'tomate'),
      (Pais.uruguay, 'aguacate', 'palta'),
      (Pais.ecuador, 'verde', 'platano-macho'),
      (Pais.ecuador, 'guineo', 'banana'),
      (Pais.ecuador, 'frejol', 'porotos-negros'),
      (Pais.ecuador, 'canguil', 'pochoclo'),
      (Pais.colombia, 'habichuela', 'chauchas'),
      (Pais.colombia, 'banano', 'banana'),
      (Pais.colombia, 'mazorca', 'choclo'),
      (Pais.colombia, 'frijol', 'porotos-negros'),
      (Pais.colombia, 'sobrebarriga', 'falda'),
      (Pais.nicaragua, 'chiltoma', 'morron-rojo'),
      (Pais.honduras, 'pataste', 'chayote'),
      (Pais.elSalvador, 'güisquil', 'chayote'),
      (Pais.elSalvador, 'chile verde', 'morron-verde'),
      (Pais.guatemala, 'banana', 'banana'),
      (Pais.guatemala, 'güicoy', 'zapallo'),
      (Pais.brasil, 'aipim', 'mandioca'),
      (Pais.brasil, 'mexerica', 'mandarina'),
    ]) {
      final hallados = buscarAlimentos(catalogoDelArchivo(pais).todos, busqueda);
      expect(hallados.map((a) => a.id), contains(id), reason: '$busqueda en ${pais.nombre}');
    }
  });
}
