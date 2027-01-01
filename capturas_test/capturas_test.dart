// Genera capturas de las pantallas: flutter test capturas_test --update-goldens
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/models/necesidad.dart';
import 'package:recetas/models/pais.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/models/peso.dart';
import 'package:recetas/models/dia.dart';
import 'package:recetas/models/diario.dart';
import 'package:recetas/models/preferencias.dart';
import 'package:material_ui/material_ui.dart' show CustomScrollView, Image, Key, OutlinedButton, precacheImage, SearchBar, SizedBox, Scrollable, TextField, TextFormField, TextInputAction;

import 'package:recetas/main.dart';
import 'package:recetas/data/comunidad.dart';

import 'package:recetas/models/ingrediente.dart';
import 'package:recetas/models/receta.dart';
import 'package:recetas/state/comunidad.dart';
import 'package:recetas/state/providers.dart';
import 'package:recetas/state/entrenamientos.dart';
import 'package:recetas/state/pasos_hoy.dart';
import 'package:recetas/data/health_connect.dart';
import 'package:recetas/data/productos.dart';
import 'package:recetas/logic/producto.dart';
import 'package:recetas/ui/widgets/lector_codigos.dart';
import 'package:recetas/logic/entrenamientos.dart';

import '../test/ayuda.dart';
import '../test/comunidad_en_memoria.dart';


Future<void> _fuentes() async {
  final fig = FontLoader('Figtree');
  for (final w in [400, 500, 600, 700]) {
    fig.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Figtree-$w.ttf').readAsBytesSync())));
  }
  await fig.load();
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
  // La letra del sistema, para lo que Figtree no trae (₡).
  final sistema = File('/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf');
  if (sistema.existsSync()) {
    await (FontLoader('sans-serif')..addFont(Future.value(ByteData.sublistView(sistema.readAsBytesSync())))).load();
  }
  final iconos = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.sublistView(
        File('$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync())));
  await iconos.load();
  final paquetes = '${Platform.environment['PUB_CACHE'] ?? '${Platform.environment['HOME']}/.pub-cache'}/hosted/pub.dev';
  for (final d in Directory(paquetes).listSync().where((d) => d.path.contains('/cupertino_icons-'))) {
    final cupertino = FontLoader('packages/cupertino_icons/CupertinoIcons')
      ..addFont(Future.value(ByteData.sublistView(File('${d.path}/assets/CupertinoIcons.ttf').readAsBytesSync())));
    await cupertino.load();
  }
}

Future<void> _app(WidgetTester t, Perfil? p, Brightness b,
    [Preferencias? prefs, List<EntradaDia>? dia, RepositorioComunidad? comunidad, Diario? diario,
    FuenteEntrenamientos? healthConnect, Pais? pais, NotificadorFalso? notificador]) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.625;
  t.platformDispatcher.platformBrightnessTestValue = b;
  await t.pumpWidget(ProviderScope(
    overrides: [
      ...datosDePrueba(p, prefs, dia, diario, healthConnect, pais, notificador),
      hoyProvider.overrideWithValue(DateTime(2026, 12, 17)),
      if (comunidad != null) repositorioComunidadProvider.overrideWithValue(comunidad),
    ],
    child: const RecetasApp(),
  ));
  await t.pumpAndSettle();
}

/// Lleva [f] a la vista en la lista principal (que construye a demanda).
Future<void> _ir(WidgetTester t, Finder f, {bool arriba = false}) async {
  await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
  await t.pumpAndSettle();
  if (arriba) {
    await t.drag(find.byType(CustomScrollView).first, const Offset(0, -400));
    await t.pumpAndSettle();
  }
}

/// Algunas recetas de ejemplo de la comunidad, con alimentos del catálogo.
ComunidadEnMemoria _comunidad({Cuenta? cuenta, bool conGoogle = false}) {
  final c = catalogoDelArchivo();
  Receta r(String id, String titulo, String autor, TipoComida tipo, int likes, List<(String, double, bool)> ings,
          {String desc = '', int? min, List<String> etiquetas = const []}) =>
      Receta(
        id: id,
        titulo: titulo,
        descripcion: desc,
        tipoComida: tipo,
        ingredientes: [
          for (final (a, g, aj) in ings)
            Ingrediente(alimento: c.obtener(a), cantidad: g, ajustable: aj, minimo: aj ? g / 2 : null, maximo: aj ? g * 1.5 : null),
        ],
        pasos: const ['Cocinar los cereales.', 'Saltear el resto y servir.'],
        tiempoMinutos: min,
        etiquetas: etiquetas,
        autorId: autor.toLowerCase(),
        autorNombre: autor,
        origen: OrigenReceta.usuario,
      );
  final com = ComunidadEnMemoria(cuenta: cuenta, conGoogle: conGoogle)
    ..puntajesBase.addAll({
      // votos, promedio: lo de "likes" pasa a ser la cantidad de votos.
      'q': const Puntaje(48 * 47 ~/ 10, 48), // 4,7
      'o': const Puntaje(31 * 44 ~/ 10, 31), // 4,4
      't': const Puntaje(19 * 41 ~/ 10, 19), // 4,1
      'p': const Puntaje(12 * 38 ~/ 10, 12), // 3,8
      'oficial:avena-banana': const Puntaje(26 * 46 ~/ 10, 26),
      'oficial:bowl-pollo-arroz': const Puntaje(9 * 42 ~/ 10, 9),
    })
    ..sembrar([
      r('q', 'Quinoa con merluza y rúcula', 'Sofía', TipoComida.cena, 48,
          [('merluza', 150, false), ('quinoa', 60, true), ('rucula', 40, false), ('aceite-oliva', 8, true)],
          desc: 'Merluza a la plancha sobre quinoa tibia con rúcula y limón.', min: 25, etiquetas: ['sin tacc']),
      r('o', 'Overnight oats de arándanos', 'Martín', TipoComida.desayuno, 31,
          [('avena', 50, true), ('yogur-griego', 120, false), ('arandanos', 80, false), ('miel', 8, false)],
          desc: 'Se arma a la noche y a la mañana está listo.', min: 5),
      r('t', 'Tofu salteado con brócoli', 'Lu', TipoComida.almuerzo, 19,
          [('tofu-firme', 150, false), ('brocoli', 150, false), ('arroz-integral', 60, true), ('aceite-canola', 8, true)],
          min: 20, etiquetas: ['vegana']),
      r('p', 'Tostadas de centeno con ricota y durazno', 'Caro', TipoComida.merienda, 12,
          [('pan-centeno', 50, true), ('ricota-magra', 60, false), ('durazno', 100, false)], min: 5),
    ]);
  return com;
}

const _perfil = perfilEjemplo;
const _conPresupuesto = Perfil(
  gastoBase: 2000,
  gastoExtraPuesto: 500,
  objetivo: Objetivo.bajar,
  sexo: Sexo.hombre,
  edad: 30,
  pesoKg: 75,
  alturaCm: 178,
  presupuestoMensual: 5000,
);
Perfil _presupuesto(double mensual) => Perfil(
      gastoBase: 2000,
      gastoExtraPuesto: 500,
      objetivo: Objetivo.bajar,
      sexo: Sexo.hombre,
      edad: 30,
      pesoKg: 75,
      alturaCm: 178,
      presupuestoMensual: mensual,
    );
/// Una semana con cinco días anotados (miércoles 17 es "hoy").
final _diario = <String, List<EntradaDia>>{
  '2026-12-14': const [EntradaReceta(recetaId: 'avena-banana'), EntradaReceta(recetaId: 'bowl-pollo-arroz'), EntradaReceta(recetaId: 'yogur-granola')],
  '2026-12-15': const [EntradaReceta(recetaId: 'avena-manzana'), EntradaReceta(recetaId: 'guiso-lentejas'), EntradaAlimento(alimentoId: 'banana', cantidad: 120)],
  '2026-12-16': const [EntradaReceta(recetaId: 'avena-banana'), EntradaReceta(recetaId: 'nuggets-caseros'), EntradaReceta(recetaId: 'pudding-chocolate'), EntradaAlimento(alimentoId: 'pan-integral', cantidad: 60)],
  '2026-12-17': const [EntradaReceta(recetaId: 'tortilla-espinaca'), EntradaReceta(recetaId: 'picadillo-soja-arroz'), EntradaAlimento(alimentoId: 'leche-descremada', cantidad: 250)],
  '2026-12-19': const [EntradaReceta(recetaId: 'seitan-pure'), EntradaReceta(recetaId: 'helado-chocolate')],
};

const _dia = [
  EntradaAlimento(alimentoId: 'banana', cantidad: 120),
  EntradaAlimento(alimentoId: 'leche-descremada', cantidad: 250),
  EntradaAlimento(alimentoId: 'tofu-firme', cantidad: 300),
  EntradaAlimento(alimentoId: 'pechuga-pollo', cantidad: 200),
  EntradaReceta(recetaId: 'avena-banana'),
];
const _guardadas = [
  EntradaReceta(recetaId: 'bowl-pollo-arroz'),
  EntradaReceta(recetaId: 'yogur-granola'),
];
const _prefs = {
  'leche-descremada': PreferenciaAlimento(motivo: Motivo.meCaeMal, reemplazoId: 'bebida-almendras'),
  'miel': PreferenciaAlimento(motivo: Motivo.noMeGusta),
  'huevos': PreferenciaAlimento(motivo: Motivo.noMeGusta),
};

void main() {
  setUpAll(_fuentes);
  // Las recetas que se abren en las capturas quedan a la vista en Para vos.
  setUp(() => eleccionesDePrueba = {
        '_fecha': claveFecha(DateTime(2026, 12, 17)), // el hoy de las capturas
        'desayuno': 'avena-banana',
        'almuerzo': 'bowl-pollo-arroz',
        'merienda': 'yogur-granola',
      });
  for (final b in Brightness.values) {
    final n = b.name;
    testWidgets('para vos $n', (t) async {
      await _app(t, _perfil, b);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/1_para_vos_$n.png'));
      await t.tap(find.textContaining('Ver las ').first);
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/1b_para_vos_opciones_$n.png'));
    });
    testWidgets('detalle $n', (t) async {
      await _app(t, _perfil, b);
      await _ir(t, find.text('Yogur con granola y frutillas'));
      await t.tap(find.text('Yogur con granola y frutillas'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/2_detalle_$n.png'));
      await t.tap(find.text('Cuánto de tu día cubre'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/2b_detalle_nutricion_$n.png'));
    });
    testWidgets('explorar $n', (t) async {
      await _app(t, _perfil, b);
      await t.tap(find.text('Explorar'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/3_explorar_$n.png'));
    });
    testWidgets('perfil $n', (t) async {
      await _app(t, _perfil, b);
      await t.tap(find.text('Perfil'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/4_perfil_$n.png'));
    });
    testWidgets('perfil actividad $n', (t) async {
      await _app(t, const Perfil(
          gastoBase: 2200, gastoExtraPuesto: 400, sexo: Sexo.hombre, edad: 25, pesoKg: 65, alturaCm: 175,
          actividad: Actividad.fuerza), b);
      await t.tap(find.text('Perfil'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Actividad'));
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, 250));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/4b_perfil_actividad_$n.png'));
    });
    testWidgets('con preferencias $n', (t) async {
      await _app(t, _perfil, b, _prefs);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/5_para_vos_preferencias_$n.png'));
      await t.tap(find.text('Avena con banana y mantequilla de maní'));
      await t.pumpAndSettle();
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -700));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/6_detalle_reemplazo_$n.png'));
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -2000));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/6b_pasos_reemplazo_$n.png'));
    });
    testWidgets('hoja alimento $n', (t) async {
      await _app(t, _perfil, b, _prefs);
      await _ir(t, find.text('Yogur con granola y frutillas'));
      await t.tap(find.text('Yogur con granola y frutillas'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.text('Frutillas'), 200);
      await t.tap(find.text('Frutillas'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/7_hoja_alimento_$n.png'));
    });
    testWidgets('mi precio $n', (t) async {
      await _app(t, _perfil, b, _prefs);
      await _ir(t, find.text('Yogur con granola y frutillas'));
      await t.tap(find.text('Yogur con granola y frutillas'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.text('Frutillas'), 200);
      await t.tap(find.text('Frutillas'));
      await t.pumpAndSettle();
      await t.tap(find.text('Lo pago distinto'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('mi-precio')), '120');
      await t.enterText(find.byKey(const Key('mi-cantidad')), '500');
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/15_mi_precio_$n.png'));
    });
    testWidgets('perfil preferencias $n', (t) async {
      await _app(t, _perfil, b, _prefs);
      await t.tap(find.text('Perfil'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Agregar alimento'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/8_perfil_alimentos_$n.png'));
    });
    testWidgets('explorar comunidad $n', (t) async {
      await _app(t, _perfil, b, null, null, _comunidad());
      await t.tap(find.text('Explorar'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/13_explorar_comunidad_$n.png'));
    });
    testWidgets('detalle comunidad $n', (t) async {
      final com = _comunidad(cuenta: const Cuenta(id: 'yo', nombre: 'Juan'));
      com.estrellas['q'] = 5;
      com.guardadasIds.add('q');
      await _app(t, _perfil, b, null, null, com);
      await t.tap(find.text('Explorar'));
      await t.pumpAndSettle();
      await t.tap(find.text('Quinoa con merluza y rúcula').first);
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/14_detalle_comunidad_$n.png'));
    });
    testWidgets('nueva receta $n', (t) async {
      await _app(t, _perfil, b, null, null, _comunidad(cuenta: const Cuenta(id: 'yo', nombre: 'Juan')));
      await t.tap(find.text('Explorar'));
      await t.pumpAndSettle();
      await t.tap(find.text('Subir receta'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).first, 'Wok de pollo y chauchas');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/15_nueva_receta_$n.png'));
      await _ir(t, find.text('Agregar ingrediente'));
      await t.tap(find.text('Agregar ingrediente'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(SearchBar), 'huevos');
      await t.pumpAndSettle();
      await t.tap(find.text('Huevos'));
      await t.pumpAndSettle();
      await t.enterText(find.byWidgetPredicate((w) => w is TextField && w.textAlign == TextAlign.end).last, '2');
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/15b_ingrediente_por_unidad_$n.png'));
    });
    testWidgets('entrar con google $n', (t) async {
      await _app(t, _perfil, b, null, null, _comunidad(conGoogle: true));
      await t.tap(find.text('Explorar'));
      await t.pumpAndSettle();
      await t.tap(find.text('Subir receta').first);
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/17_entrar_$n.png'));
    });
    testWidgets('perfil cuenta $n', (t) async {
      await _app(t, _perfil, b, null, null,
          _comunidad(cuenta: const Cuenta(id: 'yo', nombre: 'Juan', email: 'juan@ejemplo.com', esModerador: true)));
      await t.tap(find.text('Perfil'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/16_perfil_cuenta_$n.png'));
      await t.tap(find.byTooltip('Ajustes'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/16b_ajustes_$n.png'));
    });
    testWidgets('mi dia $n', (t) async {
      await _app(t, _perfil, b, null, _guardadas, null, {'2026-12-17': _dia});
      await t.tap(find.text('Mi día'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/9_mi_dia_$n.png'));
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, -1500));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/9b_mi_dia_vitaminas_$n.png'));
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, -1500));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/9c_mi_dia_minerales_$n.png'));
    });
    testWidgets('sugerencias por nutriente $n', (t) async {
      await _app(t, _perfil, b, null, _guardadas, null, {'2026-12-17': _dia});
      await t.tap(find.text('Mi día'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Vitaminas'));
      await t.tap(find.text('Vitaminas'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Vitamina C'));
      await t.tap(find.text('Vitamina C'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/28_sugerencias_$n.png'));
      await t.tap(find.text('Más barato'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/28b_sugerencias_barato_$n.png'));
    });
    testWidgets('buscar en sugerencias $n', (t) async {
      await _app(t, _perfil, b, null, _guardadas, null, {'2026-12-17': _dia});
      await t.tap(find.text('Mi día'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Fibra'));
      await t.tap(find.text('Fibra'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(SearchBar), 'soja');
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/28c_sugerencias_buscar_$n.png'));
      await t.tap(find.byKey(const Key('sugerencia-soja-texturizada')));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/28d_sugerencias_aporte_$n.png'));
    });
    testWidgets('buscar receta para mi dia $n', (t) async {
      await _app(t, _perfil, b, null, _guardadas, null, {'2026-12-17': _dia});
      await t.tap(find.text('Mi día'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Agregar receta'));
      await t.tap(find.text('Agregar receta'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(SearchBar), 'lentejas');
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/27_buscar_receta_mi_dia_$n.png'));
      await t.tap(find.text('Guiso de lentejas'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/27b_receta_para_agregar_$n.png'));
    });
    testWidgets('alimento para mi dia $n', (t) async {
      await _app(t, _perfil, b, null, _guardadas, null, {'2026-12-17': _dia});
      await t.tap(find.text('Mi día'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Agregar alimento'));
      await t.tap(find.text('Agregar alimento'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(SearchBar), 'salmon');
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/37_agregar_alimento_$n.png'));
      await t.tap(find.textContaining('almón').first);
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/37b_alimento_para_agregar_$n.png'));
    });
    testWidgets('huevos por unidad $n', (t) async {
      await _app(t, _perfil, b, null, _guardadas, null, {
        '2026-12-17': const [
          EntradaAlimento(alimentoId: 'banana', cantidad: 118, medida: 'mediano', unidades: 1),
          EntradaAlimento(alimentoId: 'pan-integral', cantidad: 64, medida: 'rebanada', unidades: 2),
        ],
      });
      await t.tap(find.text('Mi día'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Agregar alimento'));
      await t.tap(find.text('Agregar alimento'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(SearchBar), 'huevos');
      await t.pumpAndSettle();
      await t.tap(find.text('Huevos'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('cantidad-alimento')), '2');
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/38_huevos_por_unidad_$n.png'));
      await t.tap(find.text('Agregar al día'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/38b_mi_dia_por_unidad_$n.png'));
      await t.tap(find.text('2 medianos (88 g)'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/38c_cambiar_medida_$n.png'));
    });
    testWidgets('buscar alimento $n', (t) async {
      await _app(t, _perfil, b);
      await t.tap(find.text('Perfil'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Agregar alimento'));
      await t.tap(find.text('Agregar alimento'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(SearchBar), 'aji');
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/36_buscar_alimento_$n.png'));
    });
    testWidgets('lista de compras $n', (t) async {
      await _app(t, _perfil, b, null, _guardadas, null, {'2026-12-17': _dia});
      await t.tap(find.text('Mi día'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Lista de compras'));
      await t.pumpAndSettle();
      await t.tap(find.text('Pechuga de pollo'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/25_lista_compras_$n.png'));
      await t.tap(find.text('Semana'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/25b_lista_compras_semana_$n.png'));
      await t.tap(find.text('Mes'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/25c_lista_compras_mes_$n.png'));
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/25d_lista_compras_mes_avisos_$n.png'));
    });
    testWidgets('diario $n', (t) async {
      await _app(t, _perfil, b, null, _dia, null, _diario);
      await t.tap(find.text('Mi día'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Diario'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/17_diario_$n.png'));
      await t.tap(find.text('Informe semanal'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/18_informe_semanal_$n.png'));
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -700));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/18b_informe_semanal_$n.png'));
    });
    testWidgets('brasil $n', (t) async {
      await _app(t, _presupuesto(500), b, null, null, null, null, null, Pais.brasil);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/30_brasil_para_voce_$n.png'));
      await _ir(t, find.text('Bowl de frango com arroz integral'));
      await t.tap(find.text('Bowl de frango com arroz integral'));
      await t.pumpAndSettle();
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/31_brasil_receita_$n.png'));
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.text('Perfil'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Configurações'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/32_brasil_perfil_pais_$n.png'));
    });
    testWidgets('argentina $n', (t) async {
      await _app(t, _presupuesto(150000), b, null, null, null, null, null, Pais.argentina);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/33_argentina_para_vos_$n.png'));
      await _ir(t, find.text('Bowl de pollo con arroz integral'));
      await t.tap(find.text('Bowl de pollo con arroz integral'));
      await t.pumpAndSettle();
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/34_argentina_receta_$n.png'));
    });
    testWidgets('chile $n', (t) async {
      eleccionesDePrueba['cena'] = 'merluza-pure-brocoli';
      await _app(t, _presupuesto(130000), b, null, null, null, null, null, Pais.chile);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/39_chile_para_vos_$n.png'));
      await _ir(t, find.text('Merluza al limón con puré de camote y brócoli'));
      await t.tap(find.text('Merluza al limón con puré de camote y brócoli'));
      await t.pumpAndSettle();
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/40_chile_receta_$n.png'));
    });
    testWidgets('paraguay $n', (t) async {
      eleccionesDePrueba['cena'] = 'merluza-pure-brocoli';
      await _app(t, _presupuesto(1350000), b, null, null, null, null, null, Pais.paraguay);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/41_paraguay_para_vos_$n.png'));
      await _ir(t, find.text('Merluza al limón con puré de batata y brócoli'));
      await t.tap(find.text('Merluza al limón con puré de batata y brócoli'));
      await t.pumpAndSettle();
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/42_paraguay_receta_$n.png'));
    });
    testWidgets('bolivia $n', (t) async {
      eleccionesDePrueba['cena'] = 'merluza-pure-brocoli';
      await _app(t, _presupuesto(2400), b, null, null, null, null, null, Pais.bolivia);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/43_bolivia_para_vos_$n.png'));
      await _ir(t, find.text('Merluza al limón con puré de camote y brócoli'));
      await t.tap(find.text('Merluza al limón con puré de camote y brócoli'));
      await t.pumpAndSettle();
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/44_bolivia_receta_$n.png'));
    });
    testWidgets('peru $n', (t) async {
      eleccionesDePrueba['cena'] = 'merluza-pure-brocoli';
      await _app(t, _presupuesto(850), b, null, null, null, null, null, Pais.peru);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/45_peru_para_vos_$n.png'));
      await _ir(t, find.text('Merluza al limón con puré de camote y brócoli'));
      await t.tap(find.text('Merluza al limón con puré de camote y brócoli'));
      await t.pumpAndSettle();
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/46_peru_receta_$n.png'));
    });
    testWidgets('ecuador $n', (t) async {
      eleccionesDePrueba['cena'] = 'merluza-pure-brocoli';
      await _app(t, _presupuesto(175), b, null, null, null, null, null, Pais.ecuador);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/47_ecuador_para_vos_$n.png'));
      await _ir(t, find.text('Merluza al limón con puré de camote y brócoli'));
      await t.tap(find.text('Merluza al limón con puré de camote y brócoli'));
      await t.pumpAndSettle();
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/48_ecuador_receta_$n.png'));
    });
    testWidgets('colombia $n', (t) async {
      eleccionesDePrueba['cena'] = 'merluza-pure-brocoli';
      await _app(t, _presupuesto(650000), b, null, null, null, null, null, Pais.colombia);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/49_colombia_para_vos_$n.png'));
      await _ir(t, find.text('Merluza al limón con puré de batata y brócoli'));
      await t.tap(find.text('Merluza al limón con puré de batata y brócoli'));
      await t.pumpAndSettle();
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/50_colombia_receta_$n.png'));
    });
    for (final (i, pais, monto) in const [
      (47, Pais.nicaragua, 14000.0),
      (49, Pais.honduras, 5700.0),
      (51, Pais.elSalvador, 260.0),
      (53, Pais.guatemala, 2200.0),
      (55, Pais.venezuela, 260.0),
      (57, Pais.panama, 290.0),
      (59, Pais.costaRica, 160000.0),
    ]) {
      testWidgets('${pais.name} $n', (t) async {
        final titulo = 'Merluza al limón con puré de ${pais == Pais.venezuela ? 'batata' : 'camote'} y brócoli';
        eleccionesDePrueba['cena'] = 'merluza-pure-brocoli';
        await _app(t, _presupuesto(monto), b, null, null, null, null, null, pais);
        await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/${i}_${pais.name}_para_vos_$n.png'));
        await _ir(t, find.text(titulo));
        await t.tap(find.text(titulo));
        await t.pumpAndSettle();
        await t.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
        await t.pumpAndSettle();
        await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/${i + 1}_${pais.name}_receta_$n.png'));
      });
    }

    testWidgets('espana $n', (t) async {
      eleccionesDePrueba['cena'] = 'merluza-pure-brocoli';
      await _app(t, _presupuesto(200), b, null, null, null, null, null, Pais.espana);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/47_espana_para_vos_$n.png'));
      await _ir(t, find.text('Merluza al limón con puré de boniato y brócoli'));
      await t.tap(find.text('Merluza al limón con puré de boniato y brócoli'));
      await t.pumpAndSettle();
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/48_espana_receta_$n.png'));
    });
    testWidgets('mexico $n', (t) async {
      eleccionesDePrueba['cena'] = 'merluza-pure-brocoli';
      await _app(t, _presupuesto(5300), b, null, null, null, null, null, Pais.mexico);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/60_mexico_para_vos_$n.png'));
      await _ir(t, find.text('Merluza al limón con puré de camote y brócoli'));
      await t.tap(find.text('Merluza al limón con puré de camote y brócoli'));
      await t.pumpAndSettle();
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/61_mexico_receta_$n.png'));
    });
    testWidgets('para vos presupuesto $n', (t) async {
      await _app(t, _conPresupuesto, b);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/10_para_vos_presupuesto_$n.png'));
    });
    testWidgets('detalle presupuesto $n', (t) async {
      await _app(t, _conPresupuesto, b);
      await _ir(t, find.text('Bowl de pollo con arroz integral'));
      await t.tap(find.text('Bowl de pollo con arroz integral'));
      await t.pumpAndSettle();
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/11_detalle_presupuesto_$n.png'));
    });
    testWidgets('perfil presupuesto $n', (t) async {
      await _app(t, _conPresupuesto, b);
      await t.tap(find.text('Perfil'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Tu presupuesto'), arriba: true);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/12_perfil_presupuesto_$n.png'));
    });
    testWidgets('logros $n', (t) async {
      // Hoy ya están el desayuno y el almuerzo; atrás, cuatro días de racha.
      final diario = {
        ..._diario,
        '2026-12-17': const [EntradaReceta(recetaId: 'avena-banana'), EntradaReceta(recetaId: 'bowl-pollo-arroz')],
      };
      await _app(t, _perfil, b, _prefs, null, null, diario);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/19_para_vos_racha_$n.png'));
      await t.tap(find.byTooltip('Racha y logros').first);
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/20_logros_$n.png'));
    });
    testWidgets('health connect $n', (t) async {
      // Bici a la mañana en Samsung Health y pesas a la tarde en Hevy.
      DateTime h(int hora, [int min = 0]) => DateTime(2026, 12, 17, hora, min);
      final hc = HealthConnectFalso(
        estadoInicial: EstadoHealthConnect.conPermiso,
        sesiones: [
          SesionEjercicio(inicio: h(7, 30), fin: h(8, 15), origen: 'com.sec.android.app.shealth', nombre: 'Bici'),
          SesionEjercicio(inicio: h(18), fin: h(19, 10), origen: 'com.hevy', nombre: 'Fuerza', kcalTotales: 380),
        ],
        activas: [
          RegistroCalorias(inicio: h(7, 30), fin: h(8, 15), origen: 'com.sec.android.app.shealth', kcal: 310),
        ],
      );
      await _app(t, _perfil, b, null, null, null, null, hc);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/21_para_vos_entrenamientos_$n.png'));
      await t.tap(find.text('Perfil'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Ajustes'));
      await t.pumpAndSettle();
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/22_ajustes_health_connect_$n.png'));
      await _ir(t, find.text('Conectar tus apps'));
      await t.pumpAndSettle();
      // Con lo del diario ya mandado.
      final c = ProviderScope.containerOf(t.element(find.byType(RecetasApp)));
      await c.read(diarioProvider.notifier).agregarVarias('2026-12-17', const [
        EntradaReceta(recetaId: 'avena-banana'),
        EntradaReceta(recetaId: 'bowl-pollo-arroz'),
      ]);
      await t.tap(find.text('Mandar mis comidas'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Conectar tus apps'));
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/29_ajustes_tus_apps_$n.png'));
      await t.tap(find.text('Conectar tus apps'));
      await t.pumpAndSettle();
      // Las imágenes se decodifican fuera del reloj de la prueba.
      await t.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/29b_conectar_apps_$n.png'));
    });
    testWidgets('pasos $n', (t) async {
      final repo = PerfilEnMemoria(_perfil)
        ..pasosActivos = true
        ..guiaVista = true;
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.625;
      t.platformDispatcher.platformBrightnessTestValue = b;
      await t.pumpWidget(ProviderScope(
        overrides: [
          ...datosDePrueba(_perfil, null, null, null, HealthConnectFalso(conPermisoPasos: true)..pasos = 3422, null, null, repo),
          hoyProvider.overrideWithValue(DateTime(2026, 12, 17)),
          relojPasosProvider.overrideWithValue(() => DateTime(2026, 12, 17, 10)),
        ],
        child: const RecetasApp(),
      ));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/34_para_vos_pasos_$n.png'));
      await t.tap(find.text('3.422 pasos'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/34b_pasos_$n.png'));
    });
    testWidgets('health connect sin activar $n', (t) async {
      await _app(t, _perfil, b, null, null, null, null, HealthConnectFalso());
      // Lo carga el repositorio como activado si hay fuente: acá se apaga.
      final c = ProviderScope.containerOf(t.element(find.byType(RecetasApp)));
      await c.read(healthConnectActivoProvider.notifier).poner(false);
      await t.tap(find.text('Perfil'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Sumar mis entrenamientos'));
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, 300));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/22b_perfil_health_connect_apagado_$n.png'));
    });
    testWidgets('recordatorios $n', (t) async {
      await _app(t, _perfil, b, null, null, null, null, null, null, NotificadorFalso());
      await t.tap(find.byTooltip('Entendido'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/23_para_vos_recordatorios_$n.png'));
      await t.tap(find.text('Avisarme'));
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      await t.tap(find.text('Perfil'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Ajustes'));
      await t.pumpAndSettle();
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -120));
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/24_ajustes_recordatorios_$n.png'));
    });
    testWidgets('peso $n', (t) async {
      // Cinco semanas pesándose casi todos los días, bajando despacio con
      // el ruido de siempre; las últimas, de la balanza vía Health Connect.
      const ruido = [0.3, -0.2, 0.5, 0.1, -0.4, 0.2, 0.6, -0.1, 0.0, 0.4, -0.3, 0.2, 0.1, -0.2];
      final pesos = <RegistroPeso>[
        for (var i = 35; i >= 0; i--)
          if (i % 6 != 3)
            RegistroPeso(
              fecha: DateTime(2026, 12, 17 - i),
              kg: 76.4 - (35 - i) * 0.025 + ruido[i % ruido.length],
              origen: i < 10 ? 'com.sec.android.app.shealth' : null,
            ),
      ];
      final hc = HealthConnectFalso(
        estadoInicial: EstadoHealthConnect.conPermiso,
        conPermisoPeso: true,
        pesos: [for (final p in pesos) if (!p.aMano) p],
      );
      final repo = PerfilEnMemoria(_perfil)
        ..pesos = [for (final p in pesos) if (p.aMano) p]
        ..ajustePeso = const AjustePeso(healthConnect: true)
        ..healthConnect = true;
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.625;
      t.platformDispatcher.platformBrightnessTestValue = b;
      await t.pumpWidget(ProviderScope(
        overrides: [
          ...datosDePrueba(_perfil, null, null, null, hc).skip(1),
          repositorioPerfilProvider.overrideWithValue(repo),
          hoyProvider.overrideWithValue(DateTime(2026, 12, 17)),
        ],
        child: const RecetasApp(),
      ));
      await t.pumpAndSettle();
      await t.tap(find.text('Perfil'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Tu peso'));
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, 120));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/25_perfil_peso_$n.png'));
      await t.tap(find.text('Ver todo'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/26_peso_$n.png'));
    });
    testWidgets('escanear $n', (t) async {
      const bien = '7730000000016', dudoso = '7730000000023';
      late void Function(String) leer;
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.625;
      t.platformDispatcher.platformBrightnessTestValue = b;
      await t.pumpWidget(ProviderScope(
        overrides: [
          ...datosDePrueba(_perfil)..removeLast(),
          hoyProvider.overrideWithValue(DateTime(2026, 12, 17)),
          buscadorProductosProvider.overrideWithValue(ProductosFalsos({
            bien: const Producto(codigo: bien, nombre: 'Galletitas de avena', porcion: 30, nutrientes: {
              'energia': 430, 'proteina': 8.5, 'carbohidratos': 62, 'grasa': 16, 'fibra': 7, 'sodio': 310,
            }),
            dudoso: const Producto(codigo: dudoso, nombre: 'Barrita de cereal', nutrientes: {
              'energia': 160, 'proteina': 6, 'carbohidratos': 68, 'grasa': 11,
            }),
          })),
          lectorCodigosProvider.overrideWithValue(({required alLeer, required alFallar}) {
            leer = alLeer;
            return const SizedBox.shrink();
          }),
        ],
        child: const RecetasApp(),
      ));
      await t.pumpAndSettle();
      await t.tap(find.text('Mi día'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Agregar alimento'));
      await t.tap(find.text('Agregar alimento'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/73_boton_escanear_$n.png'));
      await t.tap(find.text('Escanear'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/73b_escanear_$n.png'));
      leer(dudoso);
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/73d_producto_dudoso_$n.png'));
      await t.pageBack();
      await t.pumpAndSettle();
      leer(bien);
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/73c_producto_escaneado_$n.png'));
    });
    testWidgets('meta minima $n', (t) async {
      await _app(
          t,
          const Perfil(
              gastoBase: 1209, objetivo: Objetivo.bajar, sexo: Sexo.mujer, edad: 60, pesoKg: 50, alturaCm: 155),
          b);
      await t.tap(find.text('Perfil'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Objetivo y actividad'));
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/68_perfil_meta_minima_$n.png'));
    });
    testWidgets('menor de 18 $n', (t) async {
      const perfil = Perfil(
          gastoBase: 2046, objetivo: Objetivo.bajar, sexo: Sexo.mujer, edad: 15, pesoKg: 55, alturaCm: 162);
      await _app(t, perfil, b);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/69_para_vos_menor_$n.png'));
      await t.tap(find.text('Perfil'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Objetivo y actividad'));
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/70_perfil_menor_$n.png'));
    });
    testWidgets('necesidades $n', (t) async {
      const perfil = Perfil(
        gastoBase: 2000,
        objetivo: Objetivo.subir,
        ritmo: Ritmo.rapido,
        sexo: Sexo.mujer,
        edad: 27,
        pesoKg: 50,
        alturaCm: 165,
        actividad: Actividad.fuerza,
        necesidades: {Necesidad.vegetariana, Necesidad.sinGluten, Necesidad.hierro},
      );
      await _app(t, perfil, b);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/62_para_vos_necesidades_$n.png'));
      await t.tap(find.text('Explorar'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/63_explorar_va_conmigo_$n.png'));
      await t.tap(find.text('Filtros'));
      await t.pumpAndSettle();
      await t.tap(find.text('Para subir de peso'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/64_filtros_$n.png'));
      await t.tap(find.textContaining(RegExp(r'^Ver \d+')));
      await t.pumpAndSettle();
      await t.tap(find.text('Perfil'));
      await t.pumpAndSettle();
      await _ir(t, find.text('Ritmo'));
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/65_perfil_ritmo_$n.png'));
      await _ir(t, find.text('Vegetariana'));
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/66_perfil_necesidades_$n.png'));
      final cambiar = find.widgetWithText(OutlinedButton, 'Cambiar');
      await t.ensureVisible(cambiar);
      await t.pumpAndSettle();
      await t.tap(cambiar);
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/67_necesidades_$n.png'));
    });
    testWidgets('sin perfil $n', (t) async {
      await _app(t, null, b);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/0_sin_perfil_$n.png'));
    });
  }
}
