import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/logic/busqueda.dart';
import 'package:recetas/models/pais.dart';

import 'ayuda.dart';

void main() {
  test('el buscador de Mi día encuentra por título, ingrediente y sin tildes', () async {
    final repo = RecetasDelArchivo();
    final catalogo = await repo.catalogo();
    final recetas = await repo.todas(catalogo);

    List<String> buscar(String q) => [
      for (final r in recetas)
        if (recetaCoincide(r, q)) r.id,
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
  });

  test('en Brasil busca en portugués', () async {
    final repo = RecetasDelArchivo();
    final catalogo = await repo.catalogo(Pais.brasil);
    final recetas = await repo.todas(catalogo, Pais.brasil);
    expect(recetas.where((r) => recetaCoincide(r, 'feijao')), isNotEmpty);
  });
}
