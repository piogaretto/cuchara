import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/logic/analisis_dia.dart';
import 'package:recetas/logic/nutrientes.dart';
import 'package:recetas/models/perfil.dart';

import 'ayuda.dart';

ResultadoNutriente _de(List<ResultadoNutriente> r, String clave) =>
    r.firstWhere((x) => x.nutriente.clave == clave);

void main() {
  final catalogo = catalogoDelArchivo();

  test('todos los alimentos tienen datos USDA de los nutrientes principales', () {
    for (final a in catalogo.todos) {
      for (final clave in ['energia', 'proteina', 'carbohidratos', 'grasa', 'calcio', 'hierro', 'sodio']) {
        expect(a.nutrientes.containsKey(clave), isTrue, reason: '${a.nombre} sin $clave');
      }
    }
  });

  test('los ml se convierten con la densidad: 100 ml de aceite pesan 92 g', () {
    expect(catalogo.obtener('aceite-oliva').kcalPor100, closeTo(813, 1));
  });

  test('requerimientos según sexo, edad y peso (DRI)', () {
    const hombre30 = Perfil(gastoBase: 2000, sexo: Sexo.hombre, edad: 30, pesoKg: 75);
    const mujer30 = Perfil(gastoBase: 2000, sexo: Sexo.mujer, edad: 30, pesoKg: 60);
    const mujer60 = Perfil(gastoBase: 2000, sexo: Sexo.mujer, edad: 60, pesoKg: 60);
    double meta(Perfil p, String clave) => nutrientes.firstWhere((n) => n.clave == clave).meta(p).valor!;

    expect(meta(hombre30, 'proteina'), 60); // 0,8 g/kg
    expect(meta(hombre30, 'hierro'), 8);
    expect(meta(mujer30, 'hierro'), 18);
    expect(meta(mujer60, 'hierro'), 8);
    expect(meta(mujer30, 'magnesio'), 310);
    expect(meta(hombre30, 'vitC'), 90);
    expect(meta(mujer60, 'calcio'), 1200);
    expect(meta(hombre30, 'leucina'), closeTo(3.15, 0.001)); // 42 mg/kg
  });

  test('el ejemplo: licuado de banana + tofu + pollo', () {
    const p = Perfil(gastoBase: 2000, sexo: Sexo.hombre, edad: 30, pesoKg: 75);
    final consumos = [
      Consumo(catalogo.obtener('banana'), 120),
      Consumo(catalogo.obtener('leche-descremada'), 250),
      Consumo(catalogo.obtener('tofu-firme'), 300),
      Consumo(catalogo.obtener('pechuga-pollo'), 200),
    ];
    final r = analizarDia(consumos, p);
    final prote = _de(r, 'proteina');
    // 1,09·1,2 + 3,47·2,5 + 17,3·3 + 22,5·2 ≈ 106 g, contra 60 g.
    expect(prote.total, closeTo(106, 3));
    expect(prote.fraccion, greaterThan(1));
    expect(_de(r, 'magnesio').fraccion, greaterThan(0.3));
    expect(_de(r, 'metCis').total, greaterThan(0)); // suma de dos claves
    expect(_de(r, 'sodio').meta.tipo, TipoMeta.limitar);
  });

  test('marca cuando falta un dato y avisa si se pasa el máximo', () {
    const p = Perfil(gastoBase: 2000, sexo: Sexo.mujer, edad: 30, pesoKg: 60);
    final sinAminoacidos = catalogo.todos.firstWhere((a) => !a.nutrientes.containsKey('lisina'));
    final r = analizarDia([Consumo(sinAminoacidos, 100)], p);
    expect(_de(r, 'lisina').sinDato, contains(sinAminoacidos.nombre));

    final mucho = analizarDia([Consumo(catalogo.obtener('cacao-amargo'), 400)], p);
    expect(_de(mucho, 'hierro').pasaMaximo, isTrue);
  });
}
