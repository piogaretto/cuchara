import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/logic/a_gusto.dart';
import 'package:recetas/logic/ajustador_receta.dart';
import 'package:recetas/logic/calculo_calorico.dart';
import 'package:recetas/logic/necesidades.dart';
import 'package:recetas/logic/nutrientes.dart';
import 'package:recetas/logic/personalizador.dart';
import 'package:recetas/logic/peso.dart';
import 'package:recetas/models/necesidad.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/models/preferencias.dart';
import 'package:recetas/models/receta.dart';

import 'ayuda.dart';

Perfil _perfil({
  Set<Necesidad> necesidades = const {},
  Objetivo objetivo = Objetivo.mantener,
  Ritmo ritmo = Ritmo.normal,
  Sexo sexo = Sexo.mujer,
  double peso = 65,
  double ajuste = 0,
}) =>
    Perfil(
      gastoBase: 2000,
      objetivo: objetivo,
      ritmo: ritmo,
      sexo: sexo,
      edad: 32,
      pesoKg: peso,
      alturaCm: 165,
      ajusteKcal: ajuste,
      necesidades: necesidades,
    );

void main() {
  final catalogo = catalogoDelArchivo();
  final recetas = parsearRecetas(File('assets/recetas.json').readAsStringSync(), catalogo);
  double meta(Perfil p, String clave) => nutrientes.firstWhere((n) => n.clave == clave).meta(p).valor!;

  group('contiene.json', () {
    final datos = jsonDecode(File('assets/contiene.json').readAsStringSync()) as Map<String, dynamic>;

    test('dice de todos los alimentos qué llevan, y de ninguno que no exista', () {
      expect(datos.keys.toSet(), {for (final a in catalogo.todos) a.id},
          reason: 'sumá el alimento en tool/generar_contiene.py y correlo');
    });

    test('todo rasgo lo usa alguna necesidad', () {
      final usados = {for (final n in Necesidad.values) ...n.evita, 'lactosa'};
      expect({for (final v in datos.values) ...v as List}.difference(usados), isEmpty);
    });

    test('un alimento que lo dice en el nombre, lo lleva', () {
      const dicen = {
        'gluten': r'\b(pan (?!de maíz)|galletitas (?!de arroz)|avena|cebada|cerveza|centeno|sémola)\b',
        'leche': r'\b(yogur (?!de soja)|queso (?!de cerdo)|ricota|muzzarella|dulce de leche|manteca (?!de (maní|cacao)))',
        'huevo': r'\b(huevos?|mayonesa)\b',
        'mani': r'\bmaní\b',
        'soja': r'\b(soja|tofu)\b',
        'fruto-seco': r'\b(almendras?|nueces|avellanas?|pistachos?)\b',
        'pescado': r'\b(atún|salmón|merluza|sardinas?|trucha)\b',
        'marisco': r'\b(camarones|langosta|mejillones|calamar)\b',
        'cerdo': r'\b(cerdo|jamón|salame)\b',
      };
      // Los brotes "de soja" son de poroto mung.
      const salvo = {'brotes-soja'};
      final faltan = [
        for (final a in catalogo.todos)
          for (final e in dicen.entries)
            if (RegExp(e.value).hasMatch(a.nombre.toLowerCase()) && !a.contiene.contains(e.key) && !salvo.contains(a.id))
              '${a.id}: ${e.key}',
      ];
      expect(faltan, isEmpty);
    });
  });

  test('las etiquetas de las recetas dicen la verdad', () {
    final reglas = {
      'vegana': Necesidad.vegana,
      'vegetariana': Necesidad.vegetariana,
      'vegetariano': Necesidad.vegetariana,
      'sin gluten': Necesidad.sinGluten,
      'sin lactosa': Necesidad.sinLactosa,
    };
    for (final r in recetas) {
      for (final e in r.etiquetas) {
        final n = reglas[e];
        if (n == null) continue;
        expect([for (final i in r.ingredientes) if (i.alimento.contiene.any(n.evita.contains)) i.alimento.id], isEmpty,
            reason: '${r.id} dice "$e"');
      }
    }
  });

  group('la salsa de soja que solo está en los pasos', () {
    final receta = recetas.firstWhere((r) => r.id == 'arroz-salteado-huevo');

    test('lleva lo que dice el catálogo, y ningún otro condimento suelto esconde algo', () {
      expect(rasgosAGusto(receta), catalogo.obtener('salsa-soja').contiene);
      const sueltos = ['mostaza', 'polvo-hornear', 'levadura-seca', 'curry', 'nuez-moscada', 'vinagre-vino'];
      for (final id in sueltos) {
        expect(catalogo.obtener(id).contiene, isEmpty, reason: id);
      }
    });

    test('no se ofrece a quien no puede comer gluten o soja, y dice por qué', () {
      for (final n in [Necesidad.sinGluten, Necesidad.sinSoja]) {
        final p = personalizar(receta, preferenciasCon(const {}, {n}, catalogo), catalogo);
        expect(p.disponible, isFalse, reason: n.name);
        expect(p.bloqueadaPorNecesidad, isTrue);
        expect(p.bloqueantes.single.alimento.id, 'salsa-soja');
        expect(FiltrosReceta(necesidades: {n}).admite(receta), isFalse);
      }
      expect(personalizar(receta, preferenciasCon(const {}, {Necesidad.vegetariana}, catalogo), catalogo).disponible, isTrue);
    });

    test('ninguna receta que la pide pasa, y son las que esperamos', () {
      final piden = recetas.where(nombraAlergenoAGusto).toList();
      expect(piden, hasLength(17));
      final prefs = preferenciasCon(const {}, {Necesidad.sinSoja}, catalogo);
      for (final r in piden) {
        expect(personalizar(r, prefs, catalogo).disponible, isFalse, reason: r.id);
        expect(r.etiquetas, isNot(contains('sin gluten')), reason: r.id);
      }
      // "Salsa de soja o sal": se puede hacer sin ella.
      expect(piden.map((r) => r.id), isNot(contains('arroz-integral-lentejas-repollo-huevo')));
    });

    test('a quien solo no le gusta no le saca la receta', () {
      const prefs = {'salsa-soja': PreferenciaAlimento(motivo: Motivo.noMeGusta)};
      expect(personalizar(receta, prefs, catalogo).disponible, isTrue);
    });
  });

  group('lo que evita', () {
    for (final n in Necesidad.values.where((n) => n.evita.isNotEmpty)) {
      test('${n.name}: nada prohibido, y opciones en cada comida', () {
        final p = _perfil(necesidades: {n});
        final prefs = preferenciasCon(const {}, p.necesidades, catalogo);
        final porComida = <TipoComida, int>{};
        for (final r in recetas) {
          if (!personalizar(r, prefs, catalogo).disponible) continue;
          final a = adaptarParaPerfil(r, p, preferencias: prefs, catalogo: catalogo);
          final malos = [
            for (final i in a.ingredientes)
              if (i.cantidad > 0 && i.ingrediente.alimento.contiene.any(n.evita.contains)) i.ingrediente.alimento.id,
          ];
          expect(malos, isEmpty, reason: r.id);
          porComida.update(r.tipoComida, (v) => v + 1, ifAbsent: () => 1);
        }
        for (final t in TipoComida.values) {
          expect(porComida[t] ?? 0, greaterThanOrEqualTo(10), reason: '${n.name} en ${t.name}');
        }
      });
    }

    test('también con poco presupuesto, que cambia ingredientes', () {
      final p = _perfil(necesidades: {Necesidad.sinSoja, Necesidad.sinGluten}).conPresupuesto(3500);
      final prefs = preferenciasCon(const {}, p.necesidades, catalogo);
      for (final r in recetas) {
        final a = adaptarParaPerfil(r, p, preferencias: prefs, catalogo: catalogo);
        if (!a.personalizacion!.disponible) continue;
        for (final i in a.ingredientes.where((i) => i.cantidad > 0)) {
          expect(i.ingrediente.alimento.contiene.intersection({'soja', 'gluten'}), isEmpty, reason: r.id);
        }
      }
    });

    test('a quien es vegetariano no se le cambia la carne por tofu: la receta no se ofrece', () {
      final prefs = preferenciasCon(const {}, {Necesidad.vegetariana}, catalogo);
      final bowl = personalizar(recetas.firstWhere((r) => r.id == 'bowl-pollo-arroz'), prefs, catalogo);
      expect(bowl.disponible, isFalse);
      expect(bowl.bloqueadaPorNecesidad, isTrue);
    });

    test('lo que marcó la persona no afloja una necesidad', () {
      const propias = {
        'pechuga-pollo': PreferenciaAlimento(motivo: Motivo.noMeGusta),
        'miel': PreferenciaAlimento(motivo: Motivo.noMeGusta, sinReemplazo: true),
      };
      final prefs = preferenciasCon(propias, {Necesidad.vegetariana}, catalogo);
      expect(prefs['pechuga-pollo']!.motivo, Motivo.necesidad);
      expect(prefs['miel'], propias['miel']);
      expect(preferenciasCon(propias, {Necesidad.presionAlta}, catalogo), same(propias));
    });
  });

  group('lo que ordena', () {
    /// Promedio de [f] en las 5 primeras de cada comida.
    double primeras(Set<Necesidad> n, double Function(RecetaAjustada) f) {
      final p = _perfil(necesidades: n);
      var suma = 0.0;
      for (final t in TipoComida.values) {
        final todas = [
          for (final r in recetas.where((r) => r.tipoComida == t))
            adaptarParaPerfil(r, p, preferencias: const {}, catalogo: catalogo),
        ]..sort((a, b) => a.puntaje.compareTo(b.puntaje));
        suma += todas.take(5).fold(0.0, (s, a) => s + f(a)) / 5;
      }
      return suma / TipoComida.values.length;
    }

    double por1000(RecetaAjustada a, String clave) =>
        a.ingredientes.fold(0.0, (s, i) => s + (i.ingrediente.alimento.nutrientes[clave] ?? 0) * i.cantidad / 100) / a.kcal * 1000;

    for (final (n, clave, mas) in [
      (Necesidad.presionAlta, 'sodio', false),
      (Necesidad.colesterol, 'saturadas', false),
      (Necesidad.hierro, 'hierro', true),
      (Necesidad.huesos, 'calcio', true),
      (Necesidad.embarazo2, 'folato', true),
    ]) {
      test('${n.name} trae primero las que tienen ${mas ? 'más' : 'menos'} $clave', () {
        final sin = primeras(const {}, (a) => por1000(a, clave));
        final con = primeras({n}, (a) => por1000(a, clave));
        expect(con, mas ? greaterThan(sin) : lessThan(sin));
      });
    }

    test('con poco tiempo, primero las rápidas', () {
      double minutos(RecetaAjustada a) => (a.receta.tiempoMinutos ?? 30).toDouble();
      expect(primeras({Necesidad.pocoTiempo}, minutos), lessThan(primeras(const {}, minutos)));
    });

    test('sin necesidades el orden no cambia', () {
      for (final r in recetas.take(40)) {
        expect(adaptarParaPerfil(r, _perfil(), preferencias: const {}, catalogo: catalogo).desajuste, 0);
      }
    });
  });

  group('metas', () {
    test('el ritmo cambia cuánto se suma o se resta', () {
      double m(Objetivo o, Ritmo r) => metaDiaria(_perfil(objetivo: o, ritmo: r));
      expect(m(Objetivo.subir, Ritmo.tranquilo), 2120);
      expect(m(Objetivo.subir, Ritmo.normal), closeTo(2240, 0.01));
      expect(m(Objetivo.subir, Ritmo.rapido), 2400);
      expect(m(Objetivo.bajar, Ritmo.normal), 1600);
      expect(m(Objetivo.bajar, Ritmo.rapido), 1500);
      expect(ritmoBuscado(Objetivo.subir, 60, Ritmo.rapido), closeTo(0.3, 0.001));
      expect(ritmoBuscado(Objetivo.mantener, 60, Ritmo.rapido), 0);
    });

    test('en el embarazo no se baja de peso ni manda la balanza', () {
      final p = _perfil(objetivo: Objetivo.bajar, ajuste: -200, necesidades: {Necesidad.embarazo2});
      expect(metaDiaria(p), 2340);
      expect(p.proteinaGPorKg, 1.1);
      expect(meta(p, 'hierro'), 27);
      expect(meta(p, 'folato'), 600);
      expect(meta(p, 'magnesio'), 360);
      expect(meta(_perfil(necesidades: {Necesidad.lactancia}), 'vitA'), 1300);
    });

    test('presión, colesterol y dieta sin carne mueven su límite', () {
      expect(meta(_perfil(), 'sodio'), 2300);
      expect(meta(_perfil(necesidades: {Necesidad.presionAlta}), 'sodio'), 1500);
      expect(meta(_perfil(necesidades: {Necesidad.colesterol}), 'saturadas'), closeTo(2000 * 0.06 / 9, 0.01));
      expect(meta(_perfil(necesidades: {Necesidad.vegana}), 'hierro'), closeTo(32.4, 0.01));
    });

    test('avisa si quiere bajar con un peso ya bajo', () {
      expect(_perfil(objetivo: Objetivo.bajar, peso: 48).noConvieneBajar, isTrue);
      expect(_perfil(objetivo: Objetivo.bajar).noConvieneBajar, isFalse);
      expect(_perfil(objetivo: Objetivo.subir, peso: 48).noConvieneBajar, isFalse);
    });
  });

  test('el perfil se guarda con sus necesidades y uno viejo se sigue leyendo', () {
    final p = _perfil(necesidades: {Necesidad.sinGluten, Necesidad.vegetariana}, ritmo: Ritmo.rapido);
    final leido = Perfil.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
    expect(leido.necesidades, p.necesidades);
    expect(leido.ritmo, Ritmo.rapido);
    expect(Perfil.fromJson(const {'gastoBase': 2000}).necesidades, isEmpty);
    expect(Perfil.fromJson(const {'gastoBase': 2000, 'necesidades': ['algo-nuevo']}).necesidades, isEmpty);
  });

  test('las que no van juntas se sacan solas', () {
    expect(alternarNecesidad({Necesidad.vegana, Necesidad.sinSoja}, Necesidad.pescetariana),
        {Necesidad.pescetariana, Necesidad.sinSoja});
    expect(alternarNecesidad({Necesidad.embarazo1}, Necesidad.embarazo2), {Necesidad.embarazo2});
    expect(alternarNecesidad({Necesidad.vegana}, Necesidad.vegana), isEmpty);
  });

  test('cada filtro de Explorar encuentra recetas', () {
    for (final o in FiltroReceta.values) {
      expect(recetas.where(FiltrosReceta(objetivos: {o}).admite).length, greaterThan(40), reason: o.name);
    }
    for (final n in FiltrosReceta.necesidadesFiltrables) {
      expect(recetas.where(FiltrosReceta(necesidades: {n}).admite).length, greaterThan(40), reason: n.name);
    }
  });
}
