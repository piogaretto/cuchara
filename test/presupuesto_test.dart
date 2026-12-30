import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/logic/ajustador_receta.dart';
import 'package:recetas/logic/calculo_calorico.dart';
import 'package:recetas/logic/pasos.dart';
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
    expect(pesosDetalle(4.46), '\$\u00A04,5');
    expect(pesosDetalle(2), '\$\u00A02');
    expect(pesosDetalle(65.7), '\$\u00A066');
  });

  test('sin presupuesto, o con uno holgado, la receta queda igual', () {
    expect(para('bowl-pollo-arroz', null).fuePersonalizada, isFalse);
    expect(para('bowl-pollo-arroz', 20000).fuePersonalizada, isFalse);
  });

  test('con presupuesto bajo, el pollo pasa a soja texturizada con la misma proteína y sus pasos', () {
    final p = para('bowl-pollo-arroz', 4000);
    final cambio = p.cambios.firstWhere((c) => c.original.alimento.id == 'pechuga-pollo');
    expect(cambio.porPrecio, isTrue);
    expect(cambio.nuevo!.alimento.id, 'soja-texturizada');
    final protOriginal = cambio.original.cantidad * cambio.original.proteinaPor100;
    final protNueva = cambio.nuevo!.cantidad * cambio.nuevo!.proteinaPor100;
    expect(protNueva, closeTo(protOriginal, protOriginal * 0.05));
    expect(p.receta.costo, lessThanOrEqualTo(p.presupuesto!));
    // Los pasos ya no la hacen a la plancha: se hidrata y se dora suelta.
    final pasos = resolverPasos(p.receta.pasos, p.receta.ingredientes, idioma: 'es').map(textoDePaso).join(' ');
    expect(pasos, contains('Hidratar la soja texturizada'));
    expect(pasos, contains('desgranándola'));
    expect(pasos, isNot(contains('plancha')));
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

  test('las recetas baratas entran en \$ 4.000 al mes tal como están', () {
    const baratas = [
      'fideos-bolognesa-soja', 'arroz-jardinera-soja', 'empanadas-soja', 'albondigas-soja-arroz',
      'polenta-tuco-soja', 'milanesas-seitan', 'guiso-seitan-porotos', 'salteado-seitan-repollo',
      'tarta-acelga', 'arroz-salteado-huevo', 'panqueques-avena-banana', 'galletas-avena-banana',
      'hamburguesas-lentejas', 'arroz-lentejas-cebolla', 'sopa-verduras-soja', 'guiso-arvejas-soja',
      'arroz-con-leche-banana', 'avena-cacao-banana', 'pan-casero-mandarina',
      'pan-proteico-gluten', 'seitan-curry-zapallo', 'fajitas-seitan', 'noquis-tuco-lentejas', 'porotos-arroz-criollo',
      'fideos-lentejas-bolognesa', 'avena-manzana-lino', 'budin-banana-avena', 'garbanzos-tostados', 'torta-zapallitos',
      'tarta-soja-zapallo', 'chili-soja-porotos', 'hamburguesas-soja-arroz', 'estofado-soja-papas',
      'seitan-arroz-primavera', 'tortitas-avena-zanahoria', 'lentejas-guisadas-arroz',
      // Las 50 de 2026-12-30.
      'higado-repollo-arroz-integral', 'cerdo-porotos-negros-arroz-integral', 'guiso-garbanzos-soja-acelga',
      'fideos-lentejas-repollo-dorado', 'trigo-lentejas-remolacha-huevo', 'porotos-soja-guisados-calabacin',
      'polenta-pollo-lentejas-repollo', 'albondigas-lentejas-avena-salsa', 'fideos-integrales-porotos-acelga',
      'cazuela-cerdo-garbanzos-repollo', 'berenjenas-rellenas-soja-arroz', 'ensalada-porotos-colorados-arroz-huevo',
      'fideos-bolonesa-porotos-soja', 'sopa-guisera-arvejas-fideos', 'croquetas-soja-zanahoria-ensalada',
      'crema-arvejas-acelga-pan-sarten', 'empanadas-integrales-lentejas', 'higado-criolla-porotos-repollo',
      'minestrone-porotos-repollo', 'arroz-integral-cerdo-repollo-huevo', 'budin-lentejas-zanahoria-repollo',
      'polenta-plancha-porotos-acelga', 'croquetas-garbanzos-ensalada-remolacha', 'sopa-pollo-arroz-integral-repollo',
      'pastel-polenta-lentejas', 'fideos-crema-zanahoria-garbanzos', 'tarta-integral-repollo-cebolla',
      'tortillas-caseras-cerdo-repollo', 'avena-leche-naranja', 'pan-sarten-integral-huevo',
      'polenta-leche-mandarina-lino', 'panqueques-integrales-zanahoria', 'arroz-integral-leche-manzana',
      'pan-integral-pate-lentejas', 'muffins-integrales-acelga-huevo', 'bollitos-integrales-naranja',
      'porotos-tomate-huevo-pan-sarten', 'granola-girasol-leche', 'trigo-leche-pasas-canela',
      'torta-sarten-manzana-integral', 'budin-integral-naranja-soja', 'galletas-avena-zanahoria-lino',
      'scons-integrales-calabacin', 'pan-molde-integral-pasta-porotos', 'barritas-avena-mani-banana',
      'arvejas-partidas-crocantes', 'faina-cebolla', 'bastones-zanahoria-dip-lentejas',
      'bunuelos-horno-acelga-integral', 'chips-tortilla-integral-garbanzos',
    ];
    for (final base in [1800.0, 2200.0]) {
      final perfil = Perfil(gastoBase: base, presupuestoMensual: 4000);
      for (final id in baratas) {
        final r = receta(id);
        final presupuesto = presupuestoPorComida(perfil, r.tipoComida)!;
        final meta = metaPorComida(perfil, r.tipoComida);
        final p = personalizar(r, const {}, catalogo, presupuesto: presupuesto);
        final a = ajustarReceta(p.receta, meta, personalizacion: p);
        expect(p.fuePersonalizada, isFalse, reason: '$id: ${p.resumen}');
        expect(a.costo, lessThanOrEqualTo(presupuesto), reason: '$id con $base kcal');
        expect(a.kcal, closeTo(meta, meta * 0.05), reason: id);
      }
    }
  });

  test('un día entero de recetas baratas entra en \$ 4.000 al mes', () {
    final perfil = Perfil(gastoBase: 2200, presupuestoMensual: 4000);
    var total = 0.0;
    for (final id in ['panqueques-avena-banana', 'fideos-bolognesa-soja', 'galletas-avena-banana', 'empanadas-soja']) {
      final r = receta(id);
      total += ajustarReceta(r, metaPorComida(perfil, r.tipoComida)).costo;
    }
    expect(total, lessThanOrEqualTo(presupuestoDiario(perfil)!));
  });

  test('cada precio dice de dónde sale', () {
    expect(catalogo.obtener('pechuga-pollo').fuentePrecio, 'Supermercados Disco, 15/12/2026');
    expect(catalogo.obtener('soja-texturizada').fuentePrecio, startsWith('Precio que pasó j'));
    expect(catalogo.obtener('gluten-trigo').fuentePrecio, startsWith('El Naranjo'));
    expect(catalogo.obtener('yogur-soja').fuentePrecio, startsWith('estimado'));
  });
}
