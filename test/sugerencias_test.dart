import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/logic/nutrientes.dart';
import 'package:recetas/logic/sugerencias.dart';
import 'package:recetas/models/alimento.dart';

import 'ayuda.dart';

Nutriente _n(String clave) => nutrientes.firstWhere((n) => n.clave == clave);

void main() {
  final catalogo = catalogoDelArchivo();
  double meta(String clave) => _n(clave).meta(perfilEjemplo).valor!;
  List<String> ids(List<Sugerencia> l) => [for (final s in l) s.alimento.id];

  test('cada nutriente que hay que alcanzar tiene sugerencias, de mayor a menor aporte', () {
    for (final n in nutrientes) {
      final m = n.meta(perfilEjemplo);
      if (m.tipo != TipoMeta.alcanzar) continue;
      final l = sugerirAlimentos(n, catalogo, meta: m.valor);
      expect(l.length, greaterThanOrEqualTo(3), reason: n.clave);
      for (var i = 1; i < l.length; i++) {
        expect(l[i].aporte, lessThanOrEqualTo(l[i - 1].aporte), reason: n.clave);
      }
    }
  });

  test('compara porciones, no 100 g', () {
    final s = sugerirAlimentos(_n('vitC'), catalogo, meta: meta('vitC')).first;
    expect(s.aporte, closeTo(s.alimento.nutrientes['vitC']! * s.porcion / 100, 0.001));
    // 100 g de lino traen más magnesio que 100 g de almendras; una porción no.
    final magnesio = ids(sugerirAlimentos(_n('magnesio'), catalogo, meta: meta('magnesio'), maximo: 200));
    expect(magnesio.indexOf('almendras'), lessThan(magnesio.indexOf('semillas-lino')));
  });

  test('buscar muestra cuánto trae cualquier alimento, aunque no se recomiende', () {
    final soja = buscarSugerencias(_n('proteina'), catalogo, 'soja texturizada').first;
    expect(soja.alimento.id, 'soja-texturizada');
    expect(soja.aporte, closeTo(soja.alimento.nutrientes['proteina']! * soja.porcion / 100, 0.001));
    expect(ids(buscarSugerencias(_n('calcio'), catalogo, 'dulce de leche')), contains('dulce-leche'));
  });

  test('suma las claves de un nutriente compuesto', () {
    final s = sugerirAlimentos(_n('epaDha'), catalogo).first;
    expect(s.alimento.id, 'salmon');
    final n = s.alimento.nutrientes;
    expect(s.aporte, closeTo((n['epa']! + n['dha']!) * 1.5, 0.001));
  });

  test('no sugiere lo que la persona evita ni ingredientes de cocina', () {
    final sin = ids(sugerirAlimentos(_n('b12'), catalogo, meta: meta('b12'), evitados: {'salmon'}, maximo: 200));
    expect(sin, isNot(contains('salmon')));
    final carbos = ids(sugerirAlimentos(_n('carbohidratos'), catalogo, meta: meta('carbohidratos'), maximo: 200));
    for (final id in ['harina-trigo', 'maicena', 'pan-rallado', 'agua']) {
      expect(carbos, isNot(contains(id)));
    }
  });

  test('por precio y por calorías ordena por lo que cuesta cada unidad, sin aportes mínimos', () {
    final m = meta('hierro');
    final barato = sugerirAlimentos(_n('hierro'), catalogo, meta: m, orden: OrdenSugerencias.masBarato);
    final liviano = sugerirAlimentos(_n('hierro'), catalogo, meta: m, orden: OrdenSugerencias.menosKcal);
    expect(barato, isNotEmpty);
    expect(liviano, isNotEmpty);
    for (var i = 1; i < barato.length; i++) {
      expect(barato[i].costo! / barato[i].aporte,
          greaterThanOrEqualTo(barato[i - 1].costo! / barato[i - 1].aporte));
    }
    for (final s in [...barato, ...liviano]) {
      expect(s.aporte, greaterThanOrEqualTo(m * 0.1));
    }
  });

  test('un alimento de un grupo nuevo entra solo, con una porción prudente; sin precio no va en Más barato', () {
    const nuevo = Alimento(
        id: 'higado', nombre: 'Hígado', grupo: 'grupo-nuevo', unidad: 'g', kcalPor100: 135, nutrientes: {'hierro': 20});
    final con = Catalogo([...catalogo.todos, nuevo]);
    final l = sugerirAlimentos(_n('hierro'), con, meta: meta('hierro'));
    expect(l.firstWhere((s) => s.alimento.id == 'higado').porcion, 30);
    expect(ids(sugerirAlimentos(_n('hierro'), con, meta: meta('hierro'), orden: OrdenSugerencias.masBarato, maximo: 200)),
        isNot(contains('higado')));
  });

  test('las especias y el hígado no se recomiendan, pero la sal aparece al cuidar el sodio', () {
    const sal = Alimento(
        id: 'sal', nombre: 'Sal', grupo: 'condimento', unidad: 'g', kcalPor100: 0, nutrientes: {'sodio': 38758, 'hierro': 90});
    const higado = Alimento(
        id: 'higado-vacuno', nombre: 'Hígado', grupo: 'achura', unidad: 'g', kcalPor100: 135,
        nutrientes: {'vitA': 4968, 'hierro': 4.9});
    final con = Catalogo([...catalogo.todos, sal, higado]);
    List<String> para(String clave) => ids(sugerirAlimentos(_n(clave), con, meta: meta(clave), maximo: 200));
    expect(para('hierro'), contains('higado-vacuno'));
    expect(para('hierro'), isNot(contains('sal')));
    expect(para('vitA'), isNot(contains('higado-vacuno')));
    expect(ids(sugerirAlimentos(_n('sodio'), con, paraSumar: false)), contains('sal'));
  });

  test('ninguna porción recomendada pasa sola el máximo diario', () {
    for (final n in nutrientes) {
      final m = n.meta(perfilEjemplo);
      if (m.maximo == null) continue;
      for (final s in sugerirAlimentos(n, catalogo, meta: m.valor, tope: m.maximo, maximo: 1000)) {
        expect(s.aporte, lessThanOrEqualTo(m.maximo!), reason: '${n.clave}: ${s.alimento.id}');
      }
    }
  });
}
