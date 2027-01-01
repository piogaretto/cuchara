import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/logic/pasos.dart';
import 'package:recetas/logic/personalizador.dart';
import 'package:recetas/logic/texto.dart';
import 'package:recetas/models/alimento.dart';
import 'package:recetas/models/ingrediente.dart';
import 'package:recetas/models/pais.dart';
import 'package:recetas/models/preferencias.dart';
import 'package:recetas/models/receta.dart';

import 'ayuda.dart';

Catalogo _catalogo(String idioma) => parsearCatalogo(
      File('assets/alimentos.json').readAsStringSync(),
      File('assets/precios.json').readAsStringSync(),
      idioma == 'pt' ? File('assets/contenido_pt.json').readAsStringSync() : null,
    );

List<Receta> _recetas(Catalogo catalogo, String idioma) => parsearRecetas(
      File('assets/recetas.json').readAsStringSync(),
      catalogo,
      idioma == 'pt' ? File('assets/contenido_pt.json').readAsStringSync() : null,
    );

String _paso(String paso, List<Ingrediente> ings, {List<Ingrediente> quitados = const [], String idioma = 'es'}) {
  final tramos = resolverPaso(paso, ings, quitados: quitados, idioma: idioma);
  return tramos == null ? '(oculto)' : textoDePaso(tramos);
}

/// Lo que los pasos nombran suelto porque se pone a gusto y no se pesa: sal y
/// especias, ajo y hierbas (también la de verdeo), levadura, limón y azúcar.
const _gruposAGusto = {'agua', 'condimento', 'aromatico', 'leudante'};
const _aGusto = {'limon', 'jugo-limon', 'azucar', 'azucar-mascabo', 'cebolla-verdeo'};

/// Alimentos que se llaman como un plato o como otra palabra: "servir el
/// hummus", "un molde de budín" (en España, de bizcocho), "hasta que quede lisa".
const _seConfunden = {'hummus', 'budin', 'bizcochuelo', 'lisa'};

/// Cortes que en España se llaman como otra cosa: "un molde redondo" (el
/// peceto), "la tapa" de la tarta o de la olla (la nalga).
const _otrosSentidos = {'redondo', 'tapa'};

/// Palabras que, sueltas en un paso, nombran un alimento del catálogo. De los
/// que usa alguna receta, la primera de su nombre (o el nombre entero si es
/// genérica, como "bebida"); de los demás, el nombre entero: "crema" o "masa"
/// solas no son la crema de avellanas ni la masa filo. Y algunas más que se
/// usan solas.
Set<String> _palabrasDeAlimentos(Catalogo catalogo, List<Receta> recetas, String idioma) {
  // 'punta trasera', 'pulpa negra', 'chile dulce'… en Venezuela, Panamá y Costa Rica.
  // 'mezcla de verduras congeladas': "incorporar a la mezcla" es otra cosa. Y 'filete de cerdo' en Chile y México: "en filetes finos".
  const genericas = {
    'punta', 'pulpa', 'vuelta', 'mano', 'chile', 'centro', 'tortitas', 'crema', //
    'galletas', 'bebida', 'copos', 'semillas', 'pasta', 'mezcla', 'mistura', 'filete', 'biscoitos', 'flocos', 'sementes', //
  };
  final usados = {for (final r in recetas) for (final i in r.ingredientes) i.alimento.id};
  return {
    for (final a in catalogo.todos)
      // Las comidas listas no: en un paso, "la omelette" es lo que se cocina.
      if (a.grupo != 'plato-listo' && !_gruposAGusto.contains(a.grupo) && !_aGusto.contains(a.id) && !_seConfunden.contains(a.id))
        switch (minuscula(a.nombre)) {
          final n when !usados.contains(a.id) || genericas.contains(n.split(' ').first) => n,
          final n => n.split(' ').first,
        },
    ...(idioma == 'pt'
        ? const ['frango', 'seitan', 'ovo', 'leite', 'queijo', 'soja', 'amendoim']
        : const ['pollo', 'seitán', 'huevo', 'leche', 'queso', 'soja']),
  }.difference(_otrosSentidos);
}

/// Palabras que solo valen para el alimento original: un paso que las usa
/// tiene que ser `{si id}` o el ingrediente, no reemplazable.
const _palabrasDelOriginal = {
  'pollo-entero': ['hueso', 'piel', 'presa', 'espuma', 'osso', 'pele'],
  'huevos': ['pelar', 'plancha', 'yema', 'pochad', 'hueco', 'cuartos', 'descasque', 'chapa', 'gema', 'buraco'],
  'polenta': ['lluvia', 'chuva'],
  'soja-texturizada': ['hidrat'],
  'gluten-trigo': ['amas', 'sove', 'levadura', 'fermento'],
};

/// Si [paso] se ve con los ingredientes originales de [r].
bool _vaConElOriginal(String paso, Receta r) {
  final m = RegExp(r'^\{(si|sino) ([a-z0-9-]+)(?::([a-z,-]+))?\}').firstMatch(paso);
  if (m == null) return true;
  if (m.group(1) == 'sino') return false;
  final formas = m.group(3)?.split(',');
  if (formas == null) return true;
  final ing = r.ingredientes.firstWhere((i) => i.alimento.id == m.group(2));
  return formas.contains(ing.alimento.forma);
}

/// Lo que se puede nombrar suelto: no es un ingrediente de la receta.
const _permitidos = {
  'es': ['tamaño de una nuez', 'salsa de soja', 'salsa de soya', 'salsa de tomate', 'chile molido', 'las manos', 'la mano', 'a mano', 'papel mantequilla', 'saca almidón', 'cebolla verde', 'cebolla en polvo', 'nuez moscada', 'pan proteico'],
  'pt': ['xícara de café', 'como cream cheese', 'molho de soja', 'cebola em pó', 'noz-moscada', 'pão proteico'],
};

void main() {
  final es = _catalogo('es');
  Ingrediente ing(String id, [Catalogo? c]) => Ingrediente(alimento: (c ?? es).obtener(id), cantidad: 100);

  group('referencias en los pasos', () {
    test('artículo, nombre y palabras concuerdan con el alimento', () {
      final ings = [ing('pechuga-pollo'), ing('cebolla'), ing('huevos'), ing('agua')];
      expect(_paso('Dorar {el pechuga-pollo} y {pechuga-pollo:cortarlo}.', ings), 'Dorar la pechuga de pollo y cortarla.');
      expect(_paso('{El cebolla picado} va al final.', ings), 'La cebolla picada va al final.');
      expect(_paso('Batir {el huevos batido}.', ings), 'Batir los huevos batidos.');
      expect(_paso('Hervir {el huevos=huevo/m} y {huevos:pelarlo/m}.', ings), 'Hervir el huevo y pelarlo.');
      expect(_paso('Un poco {del cebolla} y {al pechuga-pollo}.', ings), 'Un poco de la cebolla y a la pechuga de pollo.');
      expect(_paso('Licuar con {el agua=agua/m}.', ings), 'Licuar con el agua.');
    });

    test('un reemplazo cambia el nombre, el género y lo que concuerda', () {
      final pollo = ing('pechuga-pollo');
      final tofu = pollo.conAlimento(es.obtener('tofu-firme'));
      expect(tofu.reemplazado, isTrue);
      expect(tofu.origen.id, 'pechuga-pollo');
      final tramos = resolverPaso('Dorar {el pechuga-pollo=pechuga} y {pechuga-pollo:cortarlo}.', [tofu], idioma: 'es')!;
      expect(textoDePaso(tramos), 'Dorar el tofu firme y cortarlo.');
      expect(tramos.where((t) => t.estado == EstadoTramo.reemplazado).single.texto, 'el tofu firme');
      final claras = ing('huevos').equivalenteCon(es.obtener('claras'));
      expect(_paso('Hervir {el huevos=huevo/m} y {huevos:pelarlo/m}.', [claras]), 'Hervir las claras de huevo y pelarlas.');
    });

    test('un ingrediente que se sacó queda nombrado, para tacharlo', () {
      final miel = ing('miel');
      final tramos = resolverPaso('Terminar con un hilo de {miel}.', const [], quitados: [miel], idioma: 'es')!;
      expect(textoDePaso(tramos), 'Terminar con un hilo de miel.');
      expect(tramos.singleWhere((t) => t.texto == 'miel').estado, EstadoTramo.quitado);
    });

    test('{si …} esconde la preparación propia de un alimento que se cambió', () {
      const paso = '{si soja-texturizada} Hidratar {el soja-texturizada=soja} 10 minutos.';
      final soja = ing('soja-texturizada');
      expect(_paso(paso, [soja]), 'Hidratar la soja 10 minutos.');
      expect(_paso(paso, [soja.equivalenteCon(es.obtener('carne-picada-magra'))]), '(oculto)');
      expect(_paso(paso, const [], quitados: [soja]), '(oculto)');
    });

    test('en portugués, con sus artículos y géneros', () {
      final pt = _catalogo('pt');
      final ings = [ing('pechuga-pollo', pt), ing('aceite-oliva', pt), ing('cebolla', pt)];
      expect(
        _paso('Doure {o pechuga-pollo} {no aceite-oliva} com {o cebolla picado}.', ings, idioma: 'pt'),
        'Doure o peito de frango no azeite de oliva com a cebola picada.',
      );
      final abobrinha = ing('cebolla', pt).conAlimento(pt.obtener('tomate'));
      expect(_paso('Junte {o cebolla picado}.', [abobrinha], idioma: 'pt'), 'Junte o tomate picado.');
    });

    test('las llaves que no nombran un ingrediente quedan como están', () {
      expect(_paso('Servir {a gusto} con {el limon}.', [ing('cebolla')]), 'Servir {a gusto} con {el limon}.');
    });
  });

  for (final pais in Pais.values) {
    group('recetas en ${pais.nombre}', () {
      final idioma = pais.idioma;
      final catalogo = catalogoDelArchivo(pais);
      final recetas =
          parsearRecetas(File('assets/recetas.json').readAsStringSync(), catalogo, contenidoDelArchivo(pais));
      final palabras = _palabrasDeAlimentos(catalogo, recetas, idioma);
      final patron = RegExp(
        '(?<![\\p{L}-])(${[for (final p in palabras) ...{p, '${p}s', '${p}es'}].map(RegExp.escape).join('|')})(?![\\p{L}-])',
        caseSensitive: false,
        unicode: true,
      );

      test('cada paso nombra sus ingredientes con referencias, y todas existen', () {
        for (final r in recetas) {
          final ids = {for (final i in r.ingredientes) i.alimento.id};
          final usados = <String>{};
          for (final paso in r.pasos) {
            for (final m in referenciaEnPaso.allMatches(paso)) {
              final ref = ReferenciaPaso.leer(m.group(1)!, idioma);
              expect(ref, isNotNull, reason: '${r.id}: referencia mal escrita ${m.group(0)}');
              expect(ids, contains(ref!.id), reason: '${r.id}: ${m.group(0)} no es un ingrediente de la receta');
              usados.add(ref.id);
            }
            var suelto = paso.replaceAll(referenciaEnPaso, ' ');
            for (final p in _permitidos[idioma]!) {
              suelto = suelto.replaceAll(p, ' ');
            }
            final nombrados = [for (final m in patron.allMatches(suelto)) m.group(0)];
            expect(nombrados, isEmpty, reason: '${r.id}: "$paso" nombra alimentos sin referencia');
          }
          expect(ids.difference(usados), isEmpty, reason: '${r.id}: ingredientes que ningún paso usa');
        }
      });

      test('se leen bien con los alimentos de la receta y con cualquier reemplazo', () {
        for (final r in recetas) {
          for (final paso in r.pasos) {
            final tramos = resolverPaso(paso, r.ingredientes, idioma: idioma);
            expect(tramos == null, !_vaConElOriginal(paso, r), reason: '${r.id}: $paso');
            if (tramos != null) expect(textoDePaso(tramos), isNot(contains('{')), reason: '${r.id}: $paso');
          }
          // Cada ingrediente cambiado por cada reemplazo que admite ahí.
          final lugar = LugarEnReceta(r);
          for (final (k, i) in r.ingredientes.indexed) {
            if (i.fijo) continue;
            final aca = lugar.de(i);
            for (final alt in catalogo.alternativas(i.alimento.id, cualquierForma: aca.cualquierForma, formas: aca.formas)) {
              if (aca.ocupados.contains(alt.id)) continue;
              final ings = [...r.ingredientes]..[k] = i.equivalenteCon(alt);
              for (final paso in r.pasos) {
                final tramos = resolverPaso(paso, ings, idioma: idioma);
                if (tramos == null) continue;
                final texto = textoDePaso(tramos);
                expect(texto, isNot(contains('{')), reason: '${r.id}: $paso');
                final viejo = minuscula(i.alimento.nombre);
                final otros = [for (final o in ings) minuscula(o.alimento.nombre)];
                if (otros.any((o) => o.contains(viejo))) continue;
                // La palabra entera: "col" no está en "colado".
                var suelto = texto;
                for (final p in _permitidos[idioma]!) {
                  suelto = suelto.replaceAll(p, ' ');
                }
                final entero = RegExp('(?<!\\p{L})${RegExp.escape(viejo)}(?!\\p{L})', unicode: true);
                expect(suelto, isNot(contains(entero)), reason: '${r.id}: con ${alt.id} sigue diciendo $viejo');
              }
            }
          }
        }
      });

      test('los pasos que siguen con un reemplazo no hablan de la técnica del original', () {
        for (final r in recetas) {
          final lugar = LugarEnReceta(r);
          for (final i in r.ingredientes) {
            final id = i.alimento.id;
            final palabras = _palabrasDelOriginal[id];
            if (palabras == null || i.fijo) continue;
            final aca = lugar.de(i);
            if (catalogo.alternativas(id, cualquierForma: aca.cualquierForma, formas: aca.formas).every((a) => aca.ocupados.contains(a.id))) {
              continue;
            }
            for (final paso in r.pasos) {
              // Los pasos propios del original no se ven con un reemplazo.
              if (paso.startsWith('{si $id}') || paso.startsWith('{si $id:${i.alimento.forma}}')) continue;
              if (!paso.contains(RegExp('[{ :]$id[}: =]'))) continue;
              for (final p in palabras) {
                expect(paso.toLowerCase(), isNot(contains(p)), reason: '${r.id}: "$paso" con otro alimento');
              }
            }
          }
        }
      });
    });
  }

  test('los condicionales de los pasos coinciden entre español y portugués', () {
    final es = _recetas(_catalogo('es'), 'es');
    final pt = {for (final r in _recetas(_catalogo('pt'), 'pt')) r.id: r};
    final cond = referenciaCondicional;
    for (final r in es) {
      expect([for (final p in pt[r.id]!.pasos) cond.stringMatch(p)], [for (final p in r.pasos) cond.stringMatch(p)],
          reason: r.id);
    }
  });

  group('reemplazos que la receta admite', () {
    final recetas = {for (final r in _recetas(es, 'es')) r.id: r};
    Preferencias noMeGusta(String id) => {id: const PreferenciaAlimento(motivo: Motivo.noMeGusta)};

    test('nunca repiten un alimento que la receta ya trae', () {
      for (final r in recetas.values) {
        for (final i in r.ingredientes) {
          for (final presupuesto in [null, 1.0]) {
            final p = personalizar(r, noMeGusta(i.alimento.id), es, presupuesto: presupuesto);
            final ids = [for (final x in p.receta.ingredientes) x.alimento.id];
            expect(ids.toSet().length, ids.length, reason: '${r.id} sin ${i.alimento.id}: $ids');
          }
        }
      }
    });

    test('en la sopa, el zapallo no se cambia por la papa que ya está', () {
      final p = personalizar(recetas['sopa-pollo-fideos']!, {...noMeGusta('zapallo'), ...noMeGusta('calabaza')}, es);
      expect(p.cambios.single.nuevo!.alimento.id, 'boniato');
    });

    test('con otra forma de alimento, la receta trae sus propios pasos', () {
      List<String> pasosDe(String receta, String id, String otro) {
        final p = personalizar(
          recetas[receta]!,
          {id: PreferenciaAlimento(motivo: Motivo.noMeGusta, reemplazoId: otro)},
          es,
        );
        expect(p.cambios.single.nuevo!.alimento.id, otro, reason: '$receta con $otro');
        return resolverPasos(p.receta.pasos, p.receta.ingredientes, idioma: 'es').map(textoDePaso).toList();
      }

      // La pechuga a la plancha, cambiada por soja: se hidrata y se dora suelta.
      final soja = pasosDe('bowl-pollo-arroz', 'pechuga-pollo', 'soja-texturizada');
      expect(soja, contains('Hidratar la soja texturizada 10 minutos en caldo caliente y escurrirla apretando bien.'));
      expect(soja.join(' '), allOf(contains('desgranándola'), isNot(contains('plancha'))));
      // Al revés, una pieza donde iba carne picada se pica antes.
      final pollo = pasosDe('picadillo-soja-arroz', 'soja-texturizada', 'pechuga-pollo');
      expect(pollo, contains('Picar la pechuga de pollo bien chico con cuchillo o procesadora antes de empezar.'));
      expect(pollo.join(' '), isNot(contains('Hidratar')));
      // El seitán que entra en lugar de una pieza se prepara y se llama seitán.
      final seitan = pasosDe('bowl-pollo-arroz', 'pechuga-pollo', 'gluten-trigo');
      expect(seitan, contains(startsWith('Para el seitán:')));
      expect(seitan, contains('Dorar el seitán en la plancha con el aceite de oliva, 3 minutos por lado.'));
      // Sin pasos para carne picada (brochetas), queda una pieza.
      final brochetas = personalizar(recetas['brochetas-seitan']!, noMeGusta('gluten-trigo'), es);
      expect(brochetas.cambios.single.nuevo!.alimento.forma, 'pieza');
      // Los huevos de un plato con huevo duro o a la plancha no pasan a claras.
      expect(personalizar(recetas['huevos-duros-tomate']!, noMeGusta('huevos'), es).disponible, isFalse);
      expect(es.alternativas('arroz-blanco').map((a) => a.id), isNot(contains('polenta')));
      // El pollo entero también se cambia, sin presas, huesos ni piel.
      for (final id in ['pollo-ajillo-papas', 'pollo-guisado-papas-zanahoria', 'polenta-estofado-pollo', 'pollo-horno-papas-boniato']) {
        for (final otro in ['pechuga-pollo', 'soja-texturizada']) {
          final pasos = pasosDe(id, 'pollo-entero', otro).join(' ');
          for (final palabra in ['presa', 'hueso', 'piel']) {
            expect(pasos, isNot(contains(palabra)), reason: '$id con $otro');
          }
        }
      }
    });

    test('el tiempo de cocción sigue al reemplazo', () {
      final p = personalizar(
        recetas['bowl-pollo-arroz']!,
        {'arroz-integral': const PreferenciaAlimento(motivo: Motivo.noMeGusta, reemplazoId: 'arroz-blanco')},
        es,
      );
      final pasos = resolverPasos(p.receta.pasos, p.receta.ingredientes, idioma: 'es').map(textoDePaso);
      expect(pasos.first, 'Hervir el arroz blanco unos 15 minutos.');
    });

    test('con pasos propios ({sino}), la sopa admite soja y deja de hablar de huesos', () {
      final p = personalizar(
        recetas['sopa-pollo-fideos']!,
        {'pollo-entero': const PreferenciaAlimento(motivo: Motivo.noMeGusta, reemplazoId: 'soja-texturizada')},
        es,
      );
      expect(p.cambios.single.nuevo!.alimento.id, 'soja-texturizada');
      final pasos = resolverPasos(p.receta.pasos, p.receta.ingredientes, idioma: 'es').map(textoDePaso).join(' ');
      expect(pasos, isNot(contains('huesos')));
      expect(pasos, contains('Hidratar la soja texturizada'));
      expect(pasos, contains('Agregar los fideos secos comunes y la soja texturizada y cocinar'));
    });

    test('lo fijo no se reemplaza: sin gluten no hay pan proteico', () {
      final p = personalizar(recetas['pan-proteico-gluten']!, noMeGusta('gluten-trigo'), es, presupuesto: 1);
      expect(p.disponible, isFalse);
      final nuggets = personalizar(recetas['nuggets-caseros']!, const {}, es, presupuesto: 1);
      expect(nuggets.cambios.map((c) => c.original.alimento.id), isNot(contains('soja-texturizada')));
    });
  });

  test('todos los alimentos tienen género en español y en portugués', () {
    final alimentos = jsonDecode(File('assets/alimentos.json').readAsStringSync()) as List;
    final pt = (jsonDecode(File('assets/contenido_pt.json').readAsStringSync()) as Map)['generos'] as Map;
    final generos = Genero.values.map((g) => g.name).toSet();
    for (final a in alimentos.cast<Map<String, dynamic>>()) {
      expect(generos, contains(a['genero']), reason: 'Falta el género de ${a['id']}');
      expect(generos, contains(pt[a['id']]), reason: 'Falta el género en portugués de ${a['id']}');
    }
  });

  test('en la receta para vos, los pasos dicen el reemplazo', () {
    final receta = _recetas(es, 'es').firstWhere((r) => r.id == 'bowl-pollo-arroz');
    final pers = personalizar(
      receta,
      {'pechuga-pollo': const PreferenciaAlimento(motivo: Motivo.noMeGusta, reemplazoId: 'tofu-firme')},
      es,
    );
    final pasos = resolverPasos(pers.receta.pasos, pers.receta.ingredientes, idioma: 'es').map(textoDePaso);
    expect(pasos, contains(startsWith('Dorar el tofu firme en la plancha')));
    expect(pasos.join(' '), isNot(contains('pechuga')));
  });
}
