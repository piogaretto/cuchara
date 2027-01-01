import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recetas/data/productos.dart';
import 'package:recetas/logic/producto.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/state/alimentos_propios.dart';
import 'package:recetas/state/providers.dart';
import 'package:recetas/ui/pages/escanear_page.dart';
import 'package:recetas/ui/widgets/lector_codigos.dart';

import 'ayuda.dart';

const _mujer = Perfil(gastoBase: 1668, sexo: Sexo.mujer, edad: 32, pesoKg: 68, alturaCm: 165);

/// Un código válido (la última cifra controla a las demás).
const _codigo = '7730000000016';

const _yogur = Producto(
  codigo: _codigo,
  nombre: 'Yogur natural Zzlactea',
  nutrientes: {'energia': 60, 'proteina': 4, 'carbohidratos': 6, 'grasa': 2.2, 'sodio': 50},
  porcion: 200,
);

/// Lo que "ve" la cámara de mentira.
late void Function(String) _leer;
late void Function(bool) _fallar;

List<Override> _datos(PerfilEnMemoria repo, ProductosFalsos productos) => [
      ...datosDePrueba(null, null, null, null, null, null, null, repo)..removeLast(),
      buscadorProductosProvider.overrideWithValue(productos),
      lectorCodigosProvider.overrideWithValue(({required alLeer, required alFallar}) {
        _leer = alLeer;
        _fallar = alFallar;
        return const SizedBox(key: Key('camara'));
      }),
    ];

Future<ProviderContainer> _abrir(WidgetTester t, PerfilEnMemoria repo, ProductosFalsos productos) async {
  t.view.physicalSize = const Size(500, 1100);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: _datos(repo, productos),
    child: const RecetasApp(),
  ));
  await t.pumpAndSettle();
  await t.tap(find.text('Mi día'));
  await t.pumpAndSettle();
  return ProviderScope.containerOf(t.element(find.byType(RecetasApp)));
}

Future<void> _escanear(WidgetTester t) async {
  await t.ensureVisible(find.text('Agregar alimento'));
  await t.pumpAndSettle();
  await t.tap(find.text('Agregar alimento'));
  await t.pumpAndSettle();
  await t.tap(find.text('Escanear'));
  await t.pumpAndSettle();
}

void main() {
  group('el código', () {
    test('se guarda siempre igual', () {
      expect(leerCodigo(_codigo), _codigo);
      expect(leerCodigo('0 34000 47069 3'), '0034000470693');
      expect(leerCodigo('0034000470693'), '0034000470693');
      expect(leerCodigo('96385074'), '96385074');
    });
    test('no acepta uno mal leído ni otra cosa', () {
      expect(leerCodigo('7730000000015'), isNull);
      expect(leerCodigo('773000000001'), isNull);
      expect(leerCodigo('https://ejemplo.com'), isNull);
      expect(leerCodigo(''), isNull);
    });
    test('reconoce los de la balanza', () {
      expect(esDeBalanza('2001234005006'), isTrue);
      expect(esDeBalanza('0201234005006'), isTrue);
      expect(esDeBalanza(_codigo), isFalse);
      expect(esDeBalanza('20123451'), isFalse);
    });
  });

  group('lo que manda Open Food Facts', () {
    Producto leer(Map<String, dynamic> j) => Producto.deOpenFoodFacts(_codigo, j);

    test('pasa a las claves y unidades del catálogo', () {
      final p = leer({
        'product_name': 'YOGUR &quot;NATURAL&quot;',
        'brands': 'Zzlactea,Otra',
        'quantity': '1 L',
        'serving_quantity': '200',
        'nutriments': {
          'energy-kcal_100g': 60,
          'proteins_100g': 4,
          'carbohydrates_100g': '6',
          'fat_100g': 2.2,
          'sodium_100g': 0.05,
          'saturated-fat_100g': 1.4,
        },
      });
      expect(p.nombre, 'Yogur "natural" Zzlactea');
      expect(p.unidad, 'ml');
      expect(p.porcion, 200);
      expect(p.nutrientes['sodio'], closeTo(50, 1e-9));
      expect(p.nutrientes['saturadas'], 1.4);
      expect(p.nutrientes.containsKey('fibra'), isFalse);
      expect(p.completo, isTrue);
      expect(p.dudoso, isFalse);
    });
    test('pasa los kJ a kcal', () {
      expect(leer({'nutriments': {'energy_100g': 418.4}}).nutrientes['energia'], closeTo(100, 0.01));
    });
    test('sin la tabla, o sin nombre, está incompleto', () {
      expect(leer({'product_name': 'Galletitas'}).completo, isFalse);
      expect(leer({'product_name': 'Galletitas', 'nutriments': <dynamic>[]}).completo, isFalse);
      expect(const Producto(codigo: _codigo, nutrientes: {'energia': 1, 'proteina': 0, 'carbohidratos': 0, 'grasa': 0}).completo,
          isFalse);
    });
    test('no repite la marca y entra en el largo del nombre', () {
      expect(leer({'product_name': 'Alfajor Zzmarca', 'brands': 'ZZMARCA'}).nombre, 'Alfajor Zzmarca');
      expect(leer({'product_name': 'a' * 90, 'brands': 'b'}).nombre, hasLength(Producto.largoMaximo));
    });
    test('avisa si los números no cierran', () {
      Producto con(double kcal, double p, double c, double g, {double alcohol = 0}) => Producto(
          codigo: _codigo,
          nombre: 'x',
          alcohol: alcohol,
          nutrientes: {'energia': kcal, 'proteina': p, 'carbohidratos': c, 'grasa': g});
      expect(con(1500, 8, 60, 12).dudoso, isTrue); // los kJ
      expect(con(0, 7, 69, 3.4).dudoso, isTrue);
      expect(con(600, 50, 60, 20).dudoso, isTrue); // más de 100 g en 100 g
      expect(con(0, 0, 0, 0).dudoso, isFalse); // agua
      expect(con(884, 0, 0, 100).dudoso, isFalse); // aceite
      expect(con(42, 0.3, 4, 0, alcohol: 4.5).dudoso, isFalse); // cerveza
    });
  });

  group('la consulta', () {
    test('manda solo el código y entiende la respuesta', () async {
      late http.Request pedido;
      final p = await OpenFoodFacts(cliente: MockClient((r) async {
        pedido = r;
        return http.Response.bytes(
            utf8.encode(jsonEncode({'status': 'success', 'product': {'product_name': 'Ñoquis'}})), 200);
      })).buscar(_codigo);
      expect(p!.nombre, 'Ñoquis');
      expect(pedido.url.path, '/api/v3.4/product/$_codigo.json');
      expect(pedido.url.queryParameters.keys, ['fields']);
      expect(pedido.headers['User-Agent'], startsWith('Cuchara'));
    });
    test('distingue que no esté de que no conteste', () async {
      Future<Producto?> con(http.Response r) => OpenFoodFacts(cliente: MockClient((_) async => r)).buscar(_codigo);
      expect(await con(http.Response('{"status":"failure"}', 404)), isNull);
      expect(await con(http.Response('{"status":"failure"}', 200)), isNull);
      expect(con(http.Response('', 503)), throwsA(isA<SinRespuesta>()));
      expect(con(http.Response('<html>', 200)), throwsA(isA<SinRespuesta>()));
      expect(OpenFoodFacts(cliente: MockClient((_) async => throw http.ClientException('sin red'))).buscar(_codigo),
          throwsA(isA<SinRespuesta>()));
    });
  });

  testWidgets('se escanea, se anota y la próxima anda sin conexión', (t) async {
    final repo = PerfilEnMemoria(_mujer);
    final productos = ProductosFalsos({_codigo: _yogur});
    final c = await _abrir(t, repo, productos);
    await _escanear(t);
    _leer(_codigo);
    _leer(_codigo); // la cámara lo lee muchas veces
    await t.pumpAndSettle();
    expect(productos.pedidos, [_codigo]);
    expect(find.text('Yogur natural Zzlactea'), findsWidgets);
    expect(find.textContaining('Cada 100 g: 60 kcal, 4 g de proteína'), findsOneWidget);
    expect(find.textContaining('Open Food Facts'), findsOneWidget);
    await t.tap(find.text('Agregar al día'));
    await t.pumpAndSettle();
    expect((await c.read(comidoHoyProvider.future)).kcal, closeTo(120, 0.01));
    expect(repo.alimentosPropios.single['codigo'], _codigo);

    productos.sinConexion = true;
    await _escanear(t);
    _leer(_codigo);
    await t.pumpAndSettle();
    expect(find.text('Comparalo con el paquete'), findsOneWidget);
    expect(productos.pedidos, hasLength(1));
    expect(repo.alimentosPropios, hasLength(1));
  });

  testWidgets('lo que no está se carga una vez y después se reconoce', (t) async {
    final repo = PerfilEnMemoria(_mujer);
    final productos = ProductosFalsos();
    await _abrir(t, repo, productos);
    await _escanear(t);
    _leer(_codigo);
    await t.pumpAndSettle();
    expect(find.textContaining('todavía no lo conocemos'), findsOneWidget);
    for (final (campo, valor) in [
      ('nombre', 'Galletitas del barrio'),
      ('energia', '400'),
      ('proteina', '8'),
      ('carbohidratos', '70'),
      ('grasa', '10'),
    ]) {
      await t.ensureVisible(find.byKey(Key('propio-$campo')));
      await t.enterText(find.byKey(Key('propio-$campo')), valor);
    }
    await t.tap(find.text('Guardar alimento'));
    await t.pumpAndSettle();
    expect(find.text('Agregar al día'), findsOneWidget);
    // Los copió la persona: no hay otra fuente que nombrar.
    expect(find.text('Comparalo con el paquete'), findsNothing);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.text('Escanear'));
    await t.pumpAndSettle();
    _leer(_codigo);
    await t.pumpAndSettle();
    expect(find.text('Galletitas del barrio'), findsWidgets);
    expect(productos.pedidos, hasLength(1));
  });

  testWidgets('con números que no cierran pide compararlos antes de guardar', (t) async {
    final repo = PerfilEnMemoria(_mujer);
    await _abrir(
        t,
        repo,
        ProductosFalsos({
          _codigo: const Producto(
              codigo: _codigo,
              nombre: 'Barrita',
              nutrientes: {'energia': 1570, 'proteina': 8, 'carbohidratos': 60, 'grasa': 11}),
        }));
    await _escanear(t);
    _leer(_codigo);
    await t.pumpAndSettle();
    expect(find.textContaining('no cierran'), findsOneWidget);
    expect(repo.alimentosPropios, isEmpty);
    await t.tap(find.text('Guardar alimento')); // más de 900 kcal no pasa
    await t.pumpAndSettle();
    expect(repo.alimentosPropios, isEmpty);
    await t.ensureVisible(find.byKey(const Key('propio-energia')));
    await t.enterText(find.byKey(const Key('propio-energia')), '375');
    await t.tap(find.text('Guardar alimento'));
    await t.pumpAndSettle();
    expect(find.textContaining('revisados por vos'), findsOneWidget);
    expect(repo.alimentosPropios.single['fuente'], 'openFoodFactsRevisado');
  });

  testWidgets('sin conexión se puede reintentar', (t) async {
    final productos = ProductosFalsos({_codigo: _yogur})..sinConexion = true;
    await _abrir(t, PerfilEnMemoria(_mujer), productos);
    await _escanear(t);
    _leer(_codigo);
    await t.pumpAndSettle();
    expect(find.text('No pudimos buscar el producto'), findsOneWidget);
    expect(find.text('Cargarlo a mano'), findsOneWidget);
    productos.sinConexion = false;
    await t.tap(find.text('Probar de nuevo'));
    await t.pumpAndSettle();
    expect(find.text('Agregar al día'), findsOneWidget);
  });

  testWidgets('el código de la balanza no se busca', (t) async {
    final productos = ProductosFalsos();
    await _abrir(t, PerfilEnMemoria(_mujer), productos);
    await _escanear(t);
    _leer('2000000000008');
    await t.pumpAndSettle();
    expect(find.text('Ese código es de la balanza del súper'), findsOneWidget);
    expect(productos.pedidos, isEmpty);
    await t.tap(find.text('Escanear otro'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('camara')), findsOneWidget);
  });

  testWidgets('sin permiso para la cámara se escribe el número', (t) async {
    await _abrir(t, PerfilEnMemoria(_mujer), ProductosFalsos({_codigo: _yogur}));
    await _escanear(t);
    _fallar(true);
    await t.pumpAndSettle();
    expect(find.text('Cuchara no puede usar la cámara'), findsOneWidget);
    await t.tap(find.text('Escribir el número'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, '7730000000015');
    await t.tap(find.text('Buscar'));
    await t.pumpAndSettle();
    expect(find.textContaining('Revisá las cifras'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, _codigo);
    await t.tap(find.text('Buscar'));
    await t.pumpAndSettle();
    expect(find.text('Agregar al día'), findsOneWidget);
  });

  testWidgets('la cámara se suelta al dejar la app y vuelve con ella', (t) async {
    await _abrir(t, PerfilEnMemoria(_mujer), ProductosFalsos());
    await _escanear(t);
    final b = t.binding;
    b.handleAppLifecycleStateChanged(AppLifecycleState.inactive); // el pedido de permiso
    await t.pump();
    expect(find.byKey(const Key('camara')), findsOneWidget);
    b.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    b.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('camara')), findsOneWidget);
  });

  testWidgets('entra en un teléfono angosto con la letra grande', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await t.pumpWidget(ProviderScope(
      overrides: _datos(PerfilEnMemoria(_mujer), ProductosFalsos()..sinConexion = true),
      child: const MaterialApp(home: EscanearPage()),
    ));
    await t.pumpAndSettle();
    _leer(_codigo);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('Cargarlo a mano'), findsOneWidget);
  });

  testWidgets('donde no se puede escanear no se ofrece', (t) async {
    await t.pumpWidget(ProviderScope(overrides: datosDePrueba(_mujer), child: const RecetasApp()));
    await t.pumpAndSettle();
    await t.tap(find.text('Mi día'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Agregar alimento'));
    await t.pumpAndSettle();
    await t.tap(find.text('Agregar alimento'));
    await t.pumpAndSettle();
    expect(find.byType(SearchBar), findsOneWidget);
    expect(find.text('Escanear'), findsNothing);
  });

  test('borrar y recuperar no pierde el código', () {
    final a = _yogur.comoAlimento('propio-1');
    final b = AlimentoPropio.fromJson(a.conOculto(true).conOculto(false).toJson());
    expect(b.toJson(), a.toJson());
    expect(b.codigo, _codigo);
    expect(b.fuente, FuenteAlimento.openFoodFacts);
  });
}
