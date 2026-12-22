import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/logic/lista_compras.dart';
import 'package:recetas/logic/personalizador.dart';
import 'package:recetas/models/preferencias.dart';
import 'package:recetas/models/receta.dart';

import 'ayuda.dart';

void main() {
  final catalogo = catalogoDelArchivo();

  test('el catálogo tiene más de 550 alimentos, sin ids ni nombres repetidos', () {
    expect(catalogo.todos.length, greaterThan(550));
    expect({for (final a in catalogo.todos) a.id}, hasLength(catalogo.todos.length));
    expect({for (final a in catalogo.todos) a.nombre.toLowerCase()}, hasLength(catalogo.todos.length));
  });

  test('en portugués tampoco hay nombres repetidos, y todos están traducidos', () {
    final pt = parsearCatalogo(
      File('assets/alimentos.json').readAsStringSync(),
      File('assets/precios_br.json').readAsStringSync(),
      File('assets/contenido_pt.json').readAsStringSync(),
    );
    expect({for (final a in pt.todos) a.nombre.toLowerCase()}, hasLength(pt.todos.length));
  });

  test('los macros no pasan de 100 g cada 100 g', () {
    for (final a in catalogo.todos) {
      expect(a.proteinaPor100 + a.carbohidratosPor100 + a.grasaPor100, lessThanOrEqualTo(101), reason: a.id);
    }
  });

  test('todo grupo tiene su pasillo en la lista de compras', () {
    for (final a in catalogo.todos) {
      // El suplemento y el agua van en Otros a propósito.
      if (a.grupo == 'proteina-en-polvo' || a.grupo == 'agua') continue;
      expect(Pasillo.de(a.grupo), isNot(Pasillo.otros), reason: '${a.id}: ${a.grupo}');
    }
  });

  test('un pescado se cambia por otro, y el zapallo por calabaza', () {
    final recetas = parsearRecetas(File('assets/recetas.json').readAsStringSync(), catalogo);
    String? cambio(String receta, String id) => personalizar(
          recetas.firstWhere((Receta r) => r.id == receta),
          {id: const PreferenciaAlimento(motivo: Motivo.noMeGusta)},
          catalogo,
        ).cambios.single.nuevo?.alimento.id;
    expect(cambio('merluza-pure-brocoli', 'merluza'), 'tilapia');
    expect(cambio('sopa-pollo-fideos', 'zapallo'), 'calabaza');
  });
}
