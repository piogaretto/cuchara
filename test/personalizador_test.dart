import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/logic/personalizador.dart';
import 'package:recetas/models/preferencias.dart';
import 'package:recetas/models/receta.dart';

import 'ayuda.dart';

void main() {
  final catalogo = catalogoDelArchivo();
  final recetas = parsearRecetas(File('assets/recetas.json').readAsStringSync(), catalogo);
  Receta receta(String id) => recetas.firstWhere((r) => r.id == id);

  test('las alternativas son del mismo grupo y unidad, la más parecida primero', () {
    final alt = catalogo.alternativas('leche-descremada');
    expect(alt.map((a) => a.grupo).toSet(), {'leche'});
    expect(alt.every((a) => a.unidad == 'ml'), isTrue);
    expect(alt.first.id, 'leche-sin-lactosa');
    expect(catalogo.alternativas('pechuga-pollo').map((a) => a.id), isNot(contains('leche-descremada')));
  });

  test('solo unos pocos alimentos no tienen reemplazo posible', () {
    final sinReemplazo = {
      for (final a in catalogo.todos)
        if (catalogo.alternativas(a.id).isEmpty) a.id,
    };
    expect(sinReemplazo, {
      'palta', 'cacao-amargo', 'maicena', 'gelatina-sin-sabor', 'esencia-vainilla', 'agua',
      // Se cocinan distinto que el resto de su grupo.
      'pollo-entero', 'polenta', 'pan-rallado', 'fecula-mandioca', 'tofu-blando',
      'hamburguesa-vegetal', 'huevos-codorniz', 'hummus', 'maiz-pisingallo', 'harina-centeno', 'semola-trigo',
      'membrillo', 'queso-parmesano', 'kefir', 'sal', 'salsa-soja', 'vino-tinto',
    });
  });

  test('reemplazo: conserva cantidad y márgenes, cambia los valores', () {
    final p = personalizar(receta('avena-banana'), {
      'leche-descremada': const PreferenciaAlimento(motivo: Motivo.meCaeMal, reemplazoId: 'bebida-almendras'),
    }, catalogo);
    expect(p.disponible, isTrue);
    final leche = p.receta.ingredientes.firstWhere((i) => i.alimento.id == 'bebida-almendras');
    expect(leche.cantidad, 200);
    expect(p.receta.kcal, lessThan(receta('avena-banana').kcal));
    expect(p.resumen, 'bebida de almendras sin azúcar en vez de leche descremada');
  });

  test('evitar un opcional lo saca; uno necesario bloquea la receta', () {
    final sinMiel = personalizar(receta('yogur-granola'), {
      'miel': const PreferenciaAlimento(motivo: Motivo.noMeGusta, sinReemplazo: true),
    }, catalogo);
    expect(sinMiel.disponible, isTrue);
    expect(sinMiel.receta.ingredientes.any((i) => i.alimento.id == 'miel'), isFalse);
    expect(sinMiel.resumen, 'sin miel');

    final sinYogur = personalizar(receta('yogur-granola'), {
      'yogur-descremado': const PreferenciaAlimento(motivo: Motivo.meCaeMal, sinReemplazo: true),
    }, catalogo);
    expect(sinYogur.disponible, isFalse);
    expect(sinYogur.bloqueantes.single.alimento.id, 'yogur-descremado');
  });

  test('con solo "no me gusta", la app elige un reemplazo del mismo grupo', () {
    final auto = personalizar(receta('yogur-granola'), {
      'yogur-descremado': const PreferenciaAlimento(motivo: Motivo.meCaeMal),
    }, catalogo);
    expect(auto.disponible, isTrue);
    final cambio = auto.cambios.single;
    expect(cambio.nuevo!.alimento.grupo, 'yogur');
    expect(cambio.nuevo!.alimento.id, isNot('yogur-descremado'));

    // Las proteínas se cambian por otra parecida en proteína, no por la más
    // parecida en nombre: el pollo no pasa a ser algo sin proteína.
    final sinPollo = personalizar(receta('bowl-pollo-arroz'), {
      'pechuga-pollo': const PreferenciaAlimento(motivo: Motivo.noMeGusta),
    }, catalogo);
    expect(sinPollo.disponible, isTrue);
    final pollo = receta('bowl-pollo-arroz').ingredientes.firstWhere((i) => i.alimento.id == 'pechuga-pollo');
    final nuevo = sinPollo.cambioDe(pollo)!.nuevo!;
    expect(nuevo.alimento.grupo, 'proteina-principal');
    expect(nuevo.cantidad * nuevo.proteinaPor100 / 100, closeTo(pollo.cantidad * pollo.proteinaPor100 / 100, 8));

    // Nunca usa otro alimento que la persona también evita.
    final todos = {
      for (final a in catalogo.alternativas('yogur-descremado')) a.id: const PreferenciaAlimento(motivo: Motivo.noMeGusta),
      'yogur-descremado': const PreferenciaAlimento(motivo: Motivo.noMeGusta),
    };
    expect(personalizar(receta('yogur-granola'), todos, catalogo).disponible, isFalse);
  });

  test('un reemplazo de otro grupo o que también se evita no se usa', () {
    final otroGrupo = personalizar(receta('avena-banana'), {
      'leche-descremada': const PreferenciaAlimento(motivo: Motivo.noMeGusta, reemplazoId: 'pechuga-pollo'),
    }, catalogo);
    // El elegido no sirve: la app pone uno del mismo grupo.
    expect(otroGrupo.cambios.single.nuevo!.alimento.grupo, 'leche');

    final ambos = personalizar(receta('avena-banana'), {
      'leche-descremada': const PreferenciaAlimento(motivo: Motivo.noMeGusta, reemplazoId: 'bebida-soja'),
      'bebida-soja': const PreferenciaAlimento(motivo: Motivo.meCaeMal),
    }, catalogo);
    expect(ambos.cambios.single.nuevo!.alimento.id, isNot(anyOf('bebida-soja', 'pechuga-pollo')));
    expect(ambos.cambios.single.nuevo!.alimento.grupo, 'leche');
  });
}
