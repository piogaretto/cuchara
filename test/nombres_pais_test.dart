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

  for (final pais in [Pais.argentina, Pais.chile, Pais.paraguay, Pais.bolivia, Pais.peru, Pais.mexico]) {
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
      (Pais.brasil, 'aipim', 'mandioca'),
      (Pais.brasil, 'mexerica', 'mandarina'),
    ]) {
      final hallados = buscarAlimentos(catalogoDelArchivo(pais).todos, busqueda);
      expect(hallados.map((a) => a.id), contains(id), reason: '$busqueda en ${pais.nombre}');
    }
  });
}
