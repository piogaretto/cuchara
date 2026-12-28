import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/logic/medidas.dart';
import 'package:recetas/models/dia.dart';
import 'package:recetas/models/medida.dart';
import 'package:recetas/models/pais.dart';
import 'package:recetas/ui/widgets/selector_cantidad.dart';

import 'ayuda.dart';

void main() {
  final catalogo = catalogoDelArchivo();

  test('cada medida existe, pesa algo y es de un alimento del catálogo', () {
    final datos = jsonDecode(File('assets/medidas.json').readAsStringSync()) as Map<String, dynamic>;
    for (final MapEntry(:key, :value) in datos.entries) {
      final a = catalogo.buscar(key);
      expect(a, isNotNull, reason: key);
      expect(a!.medidas, isNotEmpty, reason: key);
      if ((value as Map)['inicial'] != null) expect(a.medidaInicial, isNotNull, reason: key);
      for (final m in a.medidas) {
        expect(Medida.existe(m.clave), isTrue, reason: '$key: ${m.clave}');
        expect(m.gramos, greaterThan(0), reason: '$key: ${m.clave}');
      }
      final tamanos = [
        for (final c in ['chico', 'mediano', 'grande', 'extra-grande']) ?a.medida(c)?.gramos,
      ];
      expect(tamanos, [...tamanos]..sort(), reason: key);
    }
  });

  test('2 huevos medianos se calculan solos', () {
    final huevos = catalogo.obtener('huevos');
    final c = ControlCantidad(huevos);
    expect(c.medida!.clave, 'mediano');
    c.texto.text = '2';
    expect(c.cantidad, 88);
    expect(c.legible, '2 medianos (88 g)');
    c.medirEn(huevos.medida('grande'));
    expect(c.legible, '2 grandes (100 g)');
    c.medirEn(null);
    expect(c.legible, '100 g');
    c.medirEn(huevos.medida('mediano'));
    expect(c.legible, '2½ medianos (110 g)');
  });

  test('los nombres concuerdan con el alimento y el país', () {
    String di(String id, String medida, double n) {
      final a = catalogoDelArchivo(paisActual).obtener(id);
      return unidadesDe(a, a.medida(medida)!, n);
    }

    expect(di('banana', 'mediano', 1), '1 mediana');
    expect(di('banana', 'chico', 0.5), '½ chica');
    expect(di('huevos', 'chico', 3), '3 chicos');
    expect(di('arroz-blanco', 'taza', 1.5), '1½ tazas');
    paisActual = Pais.brasil;
    addTearDown(() => paisActual = Pais.uruguay);
    expect(di('banana', 'mediano', 2), '2 médias');
    expect(di('aceite-oliva', 'cucharada', 2), '2 colheres de sopa');
  });

  test('una cantidad por peso se dice en medidas solo si se parece', () {
    String? di(String id, double g) {
      final a = catalogo.obtener(id);
      final m = enMedidas(a, g);
      return m == null ? null : unidadesDe(a, m.medida, m.unidades);
    }

    expect(di('huevos', 100), '2 grandes');
    expect(di('banana', 120), '1 mediana');
    expect(di('aceite-oliva', 15), '1 cucharada');
    expect(di('pechuga-pollo', 272), isNull);
    expect(di('huevos', 0), isNull);
  });

  test('la medida se guarda con la entrada y lo viejo se sigue leyendo', () {
    const e = EntradaAlimento(alimentoId: 'huevos', cantidad: 88, medida: 'mediano', unidades: 2);
    final leida = EntradaDia.fromJson(jsonDecode(jsonEncode(e.toJson())) as Map<String, dynamic>) as EntradaAlimento;
    expect((leida.cantidad, leida.medida, leida.unidades), (88, 'mediano', 2));
    final vieja = EntradaDia.fromJson({'tipo': 'alimento', 'alimento': 'huevos', 'cantidad': 88}) as EntradaAlimento;
    expect(ControlCantidad.de(catalogo.obtener('huevos'), vieja).legible, '88 g');
    expect(ControlCantidad.de(catalogo.obtener('huevos'), leida).legible, '2 medianos (88 g)');
  });
}
