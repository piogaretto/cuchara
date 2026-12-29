import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/logic/ajustador_receta.dart';
import 'package:recetas/logic/calculo_calorico.dart';
import 'package:recetas/logic/pasos.dart';
import 'package:recetas/logic/personalizador.dart';
import 'package:recetas/logic/presupuesto.dart';
import 'package:recetas/logic/texto.dart';
import 'package:recetas/models/pais.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/models/receta.dart';

import 'ayuda.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => paisActual = Pais.uruguay);

  test('el país sale de la región del teléfono, y si no del idioma', () {
    expect(Pais.detectar(const [Locale('es', 'AR')]), Pais.argentina);
    expect(Pais.detectar(const [Locale('pt', 'BR')]), Pais.brasil);
    expect(Pais.detectar(const [Locale('es', 'UY')]), Pais.uruguay);
    expect(Pais.detectar(const [Locale('es', 'CL')]), Pais.chile);
    expect(Pais.detectar(const [Locale('es', 'PY')]), Pais.paraguay);
    expect(Pais.detectar(const [Locale('es', 'BO')]), Pais.bolivia);
    expect(Pais.detectar(const [Locale('es', 'PE')]), Pais.peru);
    expect(Pais.detectar(const [Locale('es', 'EC')]), Pais.ecuador);
    expect(Pais.detectar(const [Locale('es', 'CO')]), Pais.colombia);
    expect(Pais.detectar(const [Locale('es', 'NI')]), Pais.nicaragua);
    expect(Pais.detectar(const [Locale('es', 'HN')]), Pais.honduras);
    expect(Pais.detectar(const [Locale('es', 'SV')]), Pais.elSalvador);
    expect(Pais.detectar(const [Locale('es', 'GT')]), Pais.guatemala);
    expect(Pais.detectar(const [Locale('es', 'VE')]), Pais.venezuela);
    expect(Pais.detectar(const [Locale('es', 'PA')]), Pais.panama);
    expect(Pais.detectar(const [Locale('es', 'CR')]), Pais.costaRica);
    expect(Pais.detectar(const [Locale('es', 'ES')]), Pais.espana);
    expect(Pais.detectar(const [Locale('es', 'MX')]), Pais.mexico);
    expect(Pais.detectar(const [Locale('en', 'US'), Locale('es', 'AR')]), Pais.argentina);
    expect(Pais.detectar(const [Locale('pt', 'PT')]), Pais.brasil);
    expect(Pais.detectar(const [Locale('en', 'US')]), Pais.uruguay);
    expect(Pais.detectar(const []), Pais.uruguay);
  });

  for (final pais in Pais.values) {
    test('${pais.nombre}: todo alimento tiene precio, con fuente conocida y detalle', () {
      final datos = jsonDecode(File(pais.archivoPrecios).readAsStringSync()) as Map<String, dynamic>;
      final fuentes = (datos['fuentes'] as Map<String, dynamic>).keys.toSet();
      final precios = datos['precios'] as Map<String, dynamic>;
      final alimentos = jsonDecode(File('assets/alimentos.json').readAsStringSync()) as List;
      expect(datos['moneda'], pais.moneda);
      for (final a in alimentos) {
        final p = precios[a['id']] as Map<String, dynamic>?;
        expect(p, isNotNull, reason: '${pais.codigo}: ${a['id']}');
        expect(fuentes, contains(p!['fuente']), reason: a['id'] as String);
        expect(p['detalle'], isNotEmpty, reason: a['id'] as String);
        if (a['id'] != 'agua') expect(p['porKg'] as num, greaterThan(0), reason: a['id'] as String);
      }
      // El factor del país es la relación de precios que sale de los datos.
      final relacion = (datos['relacionConUruguay'] as num?)?.toDouble() ?? 1;
      expect(pais.factor, closeTo(relacion, relacion * 0.05));
    });

    test('${pais.nombre}: los precios y el contenido están declarados como assets', () async {
      final repo = RepositorioRecetasAsset();
      final catalogo = await repo.catalogo(pais);
      final recetas = await repo.todas(catalogo, pais);
      expect(catalogo.todos.every((a) => a.precioPorKg != null), isTrue);
      expect(recetas, isNotEmpty);
    });
  }

  test('en Brasil, alimentos y recetas en portugués y precios en reales', () async {
    final repo = RecetasDelArchivo();
    final catalogo = await repo.catalogo(Pais.brasil);
    final recetas = await repo.todas(catalogo, Pais.brasil);
    expect(catalogo.obtener('pechuga-pollo').nombre, 'Peito de frango');
    expect(catalogo.obtener('pechuga-pollo').precioPorKg, closeTo(29.69, 0.01));
    expect(catalogo.obtener('pechuga-pollo').fuentePrecio, startsWith('Sonda'));
    final bowl = recetas.firstWhere((r) => r.id == 'bowl-pollo-arroz');
    expect(bowl.titulo, 'Bowl de frango com arroz integral');
    expect(textoDePaso(resolverPaso(bowl.pasos.first, bowl.ingredientes, idioma: 'pt')!), startsWith('Cozinhe o arroz'));
    expect(bowl.etiquetas, contains('rica em proteína'));
    expect(bowl.ingredientes.first.nombre, 'Peito de frango');
    // En Argentina, mismo contenido en español y precios en pesos argentinos.
    final ar = await repo.catalogo(Pais.argentina);
    expect(ar.obtener('pechuga-pollo').nombre, 'Pechuga de pollo');
    expect(ar.obtener('arroz-blanco').precioPorKg, 2240);
  });

  test('la moneda se escribe como en cada país', () {
    paisActual = Pais.brasil;
    expect(pesos(4.5), 'R\$ 4,50');
    expect(pesos(1250), 'R\$ 1.250');
    expect(pesosDetalle(0.35), 'R\$ 0,35');
    paisActual = Pais.ecuador;
    expect(pesos(4.5), '\$ 4,50');
    paisActual = Pais.argentina;
    expect(pesos(125000), '\$ 125.000');
    expect(pesosDetalle(4.46), '\$ 4,5');
    paisActual = Pais.peru;
    expect(pesos(1300), 'S/\u00A01,300');
    expect(pesos(7.9), 'S/\u00A07.90');
    paisActual = Pais.venezuela;
    expect(pesos(2.5), '\$\u00A02,50');
    paisActual = Pais.costaRica;
    expect(pesos(72000), '₡\u00A072.000');
    paisActual = Pais.panama;
    expect(pesos(4400), 'B/.\u00A04,400');
    expect(cantidadLegible(2.5), '2.5');
    paisActual = Pais.elSalvador;
    expect(pesos(1300), '\$\u00A01,300');
    expect(pesos(4.5), '\$\u00A04.50');
    paisActual = Pais.nicaragua;
    expect(pesosDetalle(4.46), 'C\$\u00A04.5');
    expect(cifraNutriente(0.3), '0.3');
    paisActual = Pais.espana;
    expect(pesos(4.5), '4,50\u00A0€');
    expect(pesos(1250), '1.250\u00A0€');
    paisActual = Pais.mexico;
    expect(pesos(1250), '\$\u00A01,250');
    expect(pesos(24.5), '\$\u00A024.50');
  });

  test('al cambiar de país el presupuesto pasa a la otra moneda', () {
    expect(Pais.brasil.convertir(6000, Pais.uruguay), 550);
    expect(Pais.argentina.convertir(6000, Pais.uruguay), 180000);
    expect(Pais.ecuador.convertir(9000, Pais.uruguay), 170);
    expect(Pais.uruguay.convertir(180000, Pais.argentina), 6000);
    expect(Pais.uruguay.convertir(6000, Pais.uruguay), 6000);
    // En dólares los montos son chicos: se redondea de a 10.
    expect(Pais.elSalvador.convertir(6000, Pais.uruguay), 120);
    expect(Pais.venezuela.convertir(6000, Pais.uruguay), 120);
    expect(Pais.panama.convertir(6000, Pais.uruguay), 130);
    expect(Pais.espana.convertir(9000, Pais.uruguay), 140);
    // Nunca queda fuera del rango que acepta el país.
    expect(Pais.brasil.convertir(1500, Pais.uruguay), Pais.brasil.presupuestoMinimo);
  });

  for (final pais in Pais.values.where((p) => p != Pais.uruguay)) {
    test('${pais.nombre}: con el presupuesto más bajo sugerido, hay receta para cada comida', () async {
      paisActual = pais;
      final repo = RecetasDelArchivo();
      final catalogo = await repo.catalogo(pais);
      final recetas = await repo.todas(catalogo, pais);
      final perfil = Perfil(gastoBase: 2200, presupuestoMensual: pais.montosSugeridos.first);
      for (final tipo in [TipoComida.desayuno, TipoComida.almuerzo, TipoComida.merienda, TipoComida.cena]) {
        final entran = recetas.where((r) => r.tipoComida == tipo).where((r) {
          final p = personalizar(r, const {}, catalogo, presupuesto: presupuestoPorComida(perfil, tipo));
          return !ajustarReceta(p.receta, metaPorComida(perfil, tipo), personalizacion: p).excedePresupuesto;
        });
        expect(entran, isNotEmpty, reason: '${pais.codigo}: ${tipo.name}');
      }
      // Y con presupuesto holgado, el bowl de pollo queda como está.
      final bowl = recetas.firstWhere((r) => r.id == 'bowl-pollo-arroz');
      final holgado = Perfil(gastoBase: 2200, presupuestoMensual: pais.montosSugeridos.last);
      expect(
        personalizar(bowl, const {}, catalogo, presupuesto: presupuestoPorComida(holgado, bowl.tipoComida)).fuePersonalizada,
        isFalse,
      );
    });
  }
}
