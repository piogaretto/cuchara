import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/logic/ajustador_receta.dart';
import 'package:recetas/logic/analisis_dia.dart';
import 'package:recetas/logic/calculo_calorico.dart';
import 'package:recetas/logic/nutrientes.dart';
import 'package:recetas/models/perfil.dart';

import 'ayuda.dart';

ResultadoNutriente _de(List<ResultadoNutriente> r, String clave) =>
    r.firstWhere((x) => x.nutriente.clave == clave);

void main() {
  final catalogo = catalogoDelArchivo();

  test('las recetas nutritivas cubren su parte de casi todas las vitaminas y minerales', () {
    final catalogo = catalogoDelArchivo();
    final recetas = parsearRecetas(File('assets/recetas.json').readAsStringSync(), catalogo);
    const perfil = Perfil(gastoBase: 2200, sexo: Sexo.hombre, edad: 30, pesoKg: 75, alturaCm: 178);
    final nutritivas = recetas.where((r) => r.etiquetas.contains('nutritiva')).toList();
    expect(nutritivas.length, greaterThanOrEqualTo(7));
    for (final r in nutritivas) {
      final a = ajustarReceta(r, metaPorComida(perfil, r.tipoComida));
      // La parte del día que le toca a esta comida.
      final parte = a.kcal / metaDiaria(perfil);
      final micros = analizarDia([for (final i in a.ingredientes) Consumo(i.ingrediente.alimento, i.cantidad)], perfil)
          .where((x) =>
              (x.nutriente.seccion == Seccion.vitaminas || x.nutriente.seccion == Seccion.minerales) &&
              x.meta.tipo == TipoMeta.alcanzar &&
              x.fraccion != null)
          .toList();
      final cobertura =
          micros.fold<double>(0, (s, x) => s + (x.fraccion! / parte).clamp(0, 1)) / micros.length;
      expect(cobertura, greaterThanOrEqualTo(0.85), reason: r.id);
    }
  });

  test('todos los alimentos tienen datos de los nutrientes principales', () {
    // Salen de BLS, que se consigue solo con macros y sodio.
    const sinMinerales = {'bebida-avena', 'skyr', 'levadura-nutricional', 'seitan-cocido'};
    for (final a in catalogo.todos) {
      for (final clave in [
        'energia',
        'proteina',
        'carbohidratos',
        'grasa',
        'sodio',
        if (!sinMinerales.contains(a.id)) ...['calcio', 'hierro'],
      ]) {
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

  test('la actividad cambia la proteína y el reparto de carbohidratos y grasas', () {
    double meta(Perfil p, String clave) => nutrientes.firstWhere((n) => n.clave == clave).meta(p).valor!;
    // El caso de j: 65 kg, entrena fuerza.
    const fuerza = Perfil(
        gastoBase: 2200, gastoExtraPuesto: 400, sexo: Sexo.hombre, edad: 25, pesoKg: 65, actividad: Actividad.fuerza);
    expect(meta(fuerza, 'proteina'), closeTo(117, 0.01)); // 1,8 g/kg
    const fuerzaBajando = Perfil(
        gastoBase: 2200,
        gastoExtraPuesto: 400,
        objetivo: Objetivo.bajar,
        sexo: Sexo.hombre,
        edad: 25,
        pesoKg: 65,
        actividad: Actividad.fuerza);
    expect(meta(fuerzaBajando, 'proteina'), closeTo(130, 0.01)); // 2,0 g/kg en déficit
    // Elegida a mano gana sobre la sugerida.
    const aMano = Perfil(
        gastoBase: 2200, sexo: Sexo.hombre, edad: 25, pesoKg: 65, actividad: Actividad.fuerza, proteinaPorKg: 2.2);
    expect(meta(aMano, 'proteina'), closeTo(143, 0.01));

    // Las tres metas suman las calorías del día.
    for (final p in [fuerza, fuerzaBajando, aMano, perfilEjemplo]) {
      final kcal = meta(p, 'proteina') * 4 + meta(p, 'carbohidratos') * 4 + meta(p, 'grasa') * 9;
      expect(kcal, closeTo(meta(p, 'energia'), 0.5));
      expect(meta(p, 'carbohidratos'), greaterThanOrEqualTo(130));
    }
    // Los aminoácidos esenciales acompañan a la proteína.
    expect(meta(fuerza, 'leucina'), closeTo(42 * 65 * (1.8 / 0.8) / 1000, 0.001));
    // Con mucha energía, la fibra sube: 14 g cada 1000 kcal.
    expect(meta(fuerza, 'fibra'), 38);
    const mucha = Perfil(gastoBase: 3000, gastoExtraPuesto: 800, sexo: Sexo.hombre, edad: 25, pesoKg: 80);
    expect(meta(mucha, 'fibra'), closeTo(3800 * 14 / 1000, 0.01));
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
