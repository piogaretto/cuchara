import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/logic/pasos.dart';
import 'package:recetas/logic/personalizador.dart';
import 'package:recetas/logic/texto.dart';
import 'package:recetas/models/alimento.dart';
import 'package:recetas/models/ingrediente.dart';
import 'package:recetas/models/preferencias.dart';
import 'package:recetas/models/receta.dart';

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

/// Palabras que, sueltas en un paso, nombran un alimento del catálogo: la
/// primera de su nombre (o el nombre entero si la primera es genérica, como
/// "bebida") y algunas más que se usan solas.
Set<String> _palabrasDeAlimentos(Catalogo catalogo, String idioma) {
  const genericas = {'galletas', 'bebida', 'copos', 'semillas', 'pasta', 'biscoitos', 'flocos', 'sementes'};
  return {
    for (final a in catalogo.todos)
      if (a.grupo != 'agua')
        switch (minuscula(a.nombre)) {
          final n when genericas.contains(n.split(' ').first) => n,
          final n => n.split(' ').first,
        },
    ...(idioma == 'pt'
        ? const ['frango', 'seitan', 'ovo', 'leite', 'queijo', 'soja', 'amendoim']
        : const ['pollo', 'seitán', 'huevo', 'leche', 'queso', 'soja']),
  };
}

/// Lo que se puede nombrar suelto: no es un ingrediente de la receta.
const _permitidos = {
  'es': ['salsa de soja', 'cebolla en polvo', 'nuez moscada', 'pan proteico'],
  'pt': ['molho de soja', 'cebola em pó', 'noz-moscada', 'pão proteico'],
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

  for (final idioma in ['es', 'pt']) {
    group('recetas en ${idioma == 'es' ? 'español' : 'portugués'}', () {
      final catalogo = _catalogo(idioma);
      final recetas = _recetas(catalogo, idioma);
      final palabras = _palabrasDeAlimentos(catalogo, idioma);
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
            final texto = textoDePaso(resolverPaso(paso, r.ingredientes, idioma: idioma)!);
            expect(texto, isNot(contains('{')), reason: '${r.id}: $paso');
          }
          // Cada ingrediente cambiado por cada alternativa de su grupo.
          for (final (k, i) in r.ingredientes.indexed) {
            for (final alt in catalogo.alternativas(i.alimento.id)) {
              final ings = [...r.ingredientes]..[k] = i.equivalenteCon(alt);
              for (final paso in r.pasos) {
                final tramos = resolverPaso(paso, ings, idioma: idioma);
                if (tramos == null) continue;
                final texto = textoDePaso(tramos);
                expect(texto, isNot(contains('{')), reason: '${r.id}: $paso');
                final viejo = minuscula(i.alimento.nombre);
                final otros = [for (final o in ings) minuscula(o.alimento.nombre)];
                if (otros.any((o) => o.contains(viejo))) continue;
                expect(texto, isNot(contains(viejo)), reason: '${r.id}: con ${alt.id} sigue diciendo $viejo');
              }
            }
          }
        }
      });
    });
  }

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
