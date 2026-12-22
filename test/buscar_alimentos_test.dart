import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/logic/buscar_alimentos.dart';

import 'ayuda.dart';

void main() {
  final todos = catalogoDelArchivo().todos;
  List<String> ids(String q, {CategoriaAlimento? categoria}) =>
      [for (final a in buscarAlimentos(todos, q, categoria: categoria)) a.id];

  test('lo que se llama igual va primero', () {
    expect(ids('sal').first, 'sal');
    expect(ids('ajo').first, 'ajo');
    expect(ids('pan').first, startsWith('pan-'));
    expect(ids('comino').first, 'comino');
  });

  test('sin importar tildes, mayúsculas ni el orden de las palabras', () {
    expect(ids('LIMON').first, 'limon');
    expect(ids('soja salsa').first, 'salsa-soja');
    expect(ids('zzz'), isEmpty);
  });

  test('encuentra por el nombre de otro país', () {
    expect(ids('batata'), contains('boniato'));
    expect(ids('aguacate'), ['palta']);
    expect(ids('mozzarella'), ['muzzarella']);
    expect(ids('nutella'), ['crema-avellanas']);
  });

  test('en plural, con faltas y sin estorbos', () {
    for (final (escrito, id) in [
      ('huevo', 'huevos'),
      ('bananas', 'banana'),
      ('naranjas', 'naranja'),
      ('zanaoria', 'zanahoria'),
      ('muzarela', 'muzzarella'),
      ('kinoa', 'quinoa'),
      ('ricotta', 'ricota-entera'),
      ('cocacola', 'bebida-cola'),
      ('atún en lata', 'atun-al-agua'),
      ('leche deslactosada', 'leche-sin-lactosa'),
      ('queso.', 'queso-azul'),
    ]) {
      expect(ids(escrito).firstOrNull, id, reason: escrito);
    }
    // "te" es té, no todo lo que lleva esas letras.
    expect(ids('te').length, lessThan(20));
  });

  test('sin búsqueda están todos, y cada uno tiene su categoría', () {
    expect(ids(''), hasLength(todos.length));
    final porCategoria = {for (final c in CategoriaAlimento.values) c: ids('', categoria: c).length};
    expect(porCategoria.values.reduce((a, b) => a + b), todos.length);
    expect(porCategoria.values.every((n) => n > 0), isTrue);
    // En Otros, solo suplementos y lo que se usa para cocinar.
    expect(
      {for (final a in todos) if (CategoriaAlimento.de(a.grupo) == CategoriaAlimento.otros) a.grupo},
      {'proteina-en-polvo', 'harina-proteica', 'cacao', 'espesante', 'gelificante', 'saborizante', 'leudante'},
    );
  });
}
