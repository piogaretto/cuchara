import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/logic/ajustador_receta.dart';
import 'package:recetas/logic/calculo_calorico.dart';
import 'package:recetas/logic/personalizador.dart';
import 'package:recetas/logic/presupuesto.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/models/preferencias.dart';
import 'package:recetas/models/receta.dart';

import 'ayuda.dart';

void main() {
  final catalogo = catalogoDelArchivo();
  final recetas = parsearRecetas(File('assets/recetas.json').readAsStringSync(), catalogo);
  Receta receta(String id) => recetas.firstWhere((r) => r.id == id);
  Perfil conPresupuesto(double? mensual) => Perfil(gastoBase: 2200, presupuestoMensual: mensual);
  RecetaPersonalizada para(String id, double? mensual, [Preferencias pref = const {}]) {
    final r = receta(id);
    return personalizar(r, pref, catalogo, presupuesto: presupuestoPorComida(conPresupuesto(mensual), r.tipoComida));
  }

  test('todos los alimentos tienen precio, con una fuente conocida y detalle', () {
    final datos = jsonDecode(File('assets/precios.json').readAsStringSync()) as Map<String, dynamic>;
    final fuentes = (datos['fuentes'] as Map<String, dynamic>).keys.toSet();
    final precios = datos['precios'] as Map<String, dynamic>;
    for (final a in catalogo.todos) {
      expect(a.precioPorKg, isNotNull, reason: a.id);
      final p = precios[a.id] as Map<String, dynamic>;
      expect(fuentes, contains(p['fuente']), reason: a.id);
      expect(p['detalle'], isNotEmpty, reason: a.id);
    }
  });

  test('el presupuesto mensual se reparte por día y por comida como las calorías', () {
    final p = conPresupuesto(6080);
    expect(presupuestoDiario(p), closeTo(200, 0.01));
    expect(presupuestoPorComida(p, TipoComida.almuerzo), closeTo(70, 0.01));
    expect(presupuestoPorComida(conPresupuesto(null), TipoComida.almuerzo), isNull);
    expect(pesos(1250.4), '\$\u00A01.250');
  });

  test('sin presupuesto, o con uno holgado, la receta queda igual', () {
    expect(para('bowl-pollo-arroz', null).fuePersonalizada, isFalse);
    expect(para('bowl-pollo-arroz', 20000).fuePersonalizada, isFalse);
  });

  test('con presupuesto bajo, el pollo pasa a soja texturizada con la misma proteína', () {
    final p = para('bowl-pollo-arroz', 4000);
    final cambio = p.cambios.firstWhere((c) => c.original.alimento.id == 'pechuga-pollo');
    expect(cambio.porPrecio, isTrue);
    expect(cambio.nuevo!.alimento.id, 'soja-texturizada');
    final protOriginal = cambio.original.cantidad * cambio.original.proteinaPor100;
    final protNueva = cambio.nuevo!.cantidad * cambio.nuevo!.proteinaPor100;
    expect(protNueva, closeTo(protOriginal, protOriginal * 0.05));
    expect(p.receta.costo, lessThanOrEqualTo(p.presupuesto!));
  });

  test('con presupuesto medio elige el cambio que menos se aleja de la receta', () {
    final p = para('bowl-pollo-arroz', 8000);
    expect(p.cambios.single.nuevo!.alimento.grupo, 'proteina-principal');
    expect(p.cambios.single.nuevo!.alimento.id, isNot('soja-texturizada'));
    expect(p.receta.costo, lessThanOrEqualTo(p.presupuesto!));
  });

  test('no cambia por algo más pesado ni por lo que la persona evita', () {
    for (final r in recetas) {
      final p = para(r.id, 3000, {'soja-texturizada': const PreferenciaAlimento(motivo: Motivo.noMeGusta)});
      for (final c in p.cambios.where((c) => c.porPrecio)) {
        expect(c.nuevo!.alimento.id, isNot('soja-texturizada'));
        expect(c.nuevo!.kcal, lessThanOrEqualTo(c.original.kcal * 1.25 + 5), reason: '${r.id}: ${c.nuevo!.nombre}');
      }
    }
  });

  test('respeta el reemplazo que eligió la persona', () {
    final p = para('bowl-pollo-arroz', 3000, {
      'pechuga-pollo': const PreferenciaAlimento(motivo: Motivo.noMeGusta, reemplazoId: 'merluza'),
    });
    final cambio = p.cambios.firstWhere((c) => c.original.alimento.id == 'pechuga-pollo');
    expect(cambio.porPrecio, isFalse);
    expect(cambio.nuevo!.alimento.id, 'merluza');
  });

  test('las recetas económicas entran en un presupuesto bajo sin cambios', () {
    final perfil = conPresupuesto(5000);
    for (final id in ['picadillo-soja-arroz', 'seitan-pure', 'guiso-lentejas']) {
      final r = receta(id);
      final p = personalizar(r, const {}, catalogo, presupuesto: presupuestoPorComida(perfil, r.tipoComida));
      final a = ajustarReceta(p.receta, metaPorComida(perfil, r.tipoComida), personalizacion: p);
      expect(p.fuePersonalizada, isFalse, reason: '$id: ${p.resumen}');
      expect(a.excedePresupuesto, isFalse, reason: id);
    }
  });

  test('cada precio dice de dónde sale', () {
    expect(catalogo.obtener('pechuga-pollo').fuentePrecio, 'Supermercados Disco, 15/12/2026');
    expect(catalogo.obtener('soja-texturizada').fuentePrecio, startsWith('El Naranjo'));
    expect(catalogo.obtener('tempeh').fuentePrecio, startsWith('estimado'));
  });
}
