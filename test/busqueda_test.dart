import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/logic/busqueda.dart';
import 'package:recetas/models/pais.dart';
import 'package:recetas/models/receta.dart';

import 'ayuda.dart';

void main() {
  test('el buscador de Mi día encuentra por título, ingrediente y sin tildes', () async {
    final repo = RecetasDelArchivo();
    final catalogo = await repo.catalogo();
    final recetas = await repo.todas(catalogo);

    List<String> buscar(String q) => [
      for (final r in buscarRecetas(recetas, q)) r.id,
    ];

    expect(buscar(''), hasLength(recetas.length));
    expect(buscar('  '), hasLength(recetas.length));
    expect(buscar('merluza'), contains('merluza-horno-arroz-chauchas'));
    expect(buscar('MERLUZA'), buscar('merluza'));
    // Sin tilde encuentra lo que tiene tilde, y al revés.
    expect(buscar('limon'), buscar('limón'));
    // Todo lo que encuentra tiene lo buscado en algún lado.
    final conLentejas = buscar('lenteja');
    expect(conLentejas, contains('dal-lentejas-espinaca-arroz'));
    for (final id in conLentejas) {
      final r = recetas.firstWhere((r) => r.id == id);
      expect(
        r.titulo.toLowerCase().contains('lenteja') ||
            r.descripcion.toLowerCase().contains('lenteja') ||
            r.etiquetas.any((e) => e.toLowerCase().contains('lenteja')) ||
            r.ingredientes.any((i) => i.nombre.toLowerCase().contains('lenteja')),
        isTrue,
      );
    }
    expect(buscar('zzzz no existe'), isEmpty);

    // Palabras sueltas, en cualquier orden y en plural.
    expect(buscar('pollo arroz'), contains('bowl-pollo-arroz'));
    expect(buscar('arroz con pollo'), buscar('pollo arroz'));
    expect(buscar('lentejas'), buscar('lenteja'));
    // Primero las que lo dicen en el título.
    expect(recetas.firstWhere((r) => r.id == buscar('banana').first).titulo.toLowerCase(), contains('banana'));
    // Con faltas, y con el nombre de otro país.
    expect(buscar('zanaoria'), buscar('zanahoria'));
    expect(buscar('aguacate'), isNotEmpty);
    // La comida cuenta: "desayuno" trae todos los desayunos.
    final desayunos = [for (final r in recetas) if (r.tipoComida == TipoComida.desayuno) r.id];
    expect(buscar('desayuno').toSet(), containsAll(desayunos));
    // "te" no es "tomate".
    expect(buscar('mate'), isEmpty);
  });

  test('"sin gluten" y "sin tacc" no traen recetas con gluten', () async {
    final repo = RecetasDelArchivo();
    final recetas = await repo.todas(await repo.catalogo());
    final hallados = buscarRecetas(recetas, 'sin tacc');
    expect(hallados, isNotEmpty);
    expect(hallados, buscarRecetas(recetas, 'sin gluten'));
    for (final r in hallados) {
      expect(r.ingredientes.any((i) => i.alimento.id == 'gluten-trigo'), isFalse, reason: r.id);
    }
  });

  test('en Brasil busca en portugués', () async {
    final repo = RecetasDelArchivo();
    final catalogo = await repo.catalogo(Pais.brasil);
    final recetas = await repo.todas(catalogo, Pais.brasil);
    expect(buscarRecetas(recetas, 'feijao'), isNotEmpty);
  });
}
