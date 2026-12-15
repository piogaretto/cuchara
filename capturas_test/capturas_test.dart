// Genera capturas de las pantallas: flutter test capturas_test --update-goldens
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/models/dia.dart';
import 'package:recetas/models/preferencias.dart';
import 'package:material_ui/material_ui.dart' show CustomScrollView, Scrollable;

import 'package:recetas/main.dart';

import '../test/ayuda.dart';


Future<void> _fuentes() async {
  final fig = FontLoader('Figtree');
  for (final w in [400, 500, 600, 700]) {
    fig.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Figtree-$w.ttf').readAsBytesSync())));
  }
  await fig.load();
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
  final iconos = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.sublistView(
        File('$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync())));
  await iconos.load();
}

Future<void> _app(WidgetTester t, Perfil? p, Brightness b, [Preferencias? prefs, List<EntradaDia>? dia]) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.625;
  t.platformDispatcher.platformBrightnessTestValue = b;
  await t.pumpWidget(ProviderScope(
    overrides: datosDePrueba(p, prefs, dia),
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

const _perfil = perfilEjemplo;
const _conPresupuesto = Perfil(
  gastoBase: 2000,
  gastoExtra: 500,
  objetivo: Objetivo.bajar,
  sexo: Sexo.hombre,
  edad: 30,
  pesoKg: 75,
  alturaCm: 178,
  presupuestoMensual: 5000,
);
const _dia = [
  EntradaAlimento(alimentoId: 'banana', cantidad: 120),
  EntradaAlimento(alimentoId: 'leche-descremada', cantidad: 250),
  EntradaAlimento(alimentoId: 'tofu-firme', cantidad: 300),
  EntradaAlimento(alimentoId: 'pechuga-pollo', cantidad: 200),
  EntradaReceta(recetaId: 'avena-banana'),
];
const _prefs = {
  'leche-descremada': PreferenciaAlimento(motivo: Motivo.meCaeMal, reemplazoId: 'bebida-almendras'),
  'miel': PreferenciaAlimento(motivo: Motivo.noMeGusta),
  'huevos': PreferenciaAlimento(motivo: Motivo.noMeGusta),
};

void main() {
  setUpAll(_fuentes);
  for (final b in Brightness.values) {
    final n = b.name;
    testWidgets('para vos $n', (t) async {
      await _app(t, _perfil, b);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/1_para_vos_$n.png'));
    });
    testWidgets('detalle $n', (t) async {
      await _app(t, _perfil, b);
      await _ir(t, find.text('Yogur con granola y frutillas'));
      await t.tap(find.text('Yogur con granola y frutillas'));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/2_detalle_$n.png'));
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
    testWidgets('con preferencias $n', (t) async {
      await _app(t, _perfil, b, _prefs);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/5_para_vos_preferencias_$n.png'));
      await t.tap(find.text('Avena con banana y mantequilla de maní'));
      await t.pumpAndSettle();
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -700));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/6_detalle_reemplazo_$n.png'));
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
    testWidgets('perfil preferencias $n', (t) async {
      await _app(t, _perfil, b, _prefs);
      await t.tap(find.text('Perfil'));
      await t.pumpAndSettle();
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -1400));
      await t.pumpAndSettle();
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/8_perfil_alimentos_$n.png'));
    });
    testWidgets('mi dia $n', (t) async {
      await _app(t, _perfil, b, null, _dia);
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
    testWidgets('sin perfil $n', (t) async {
      await _app(t, null, b);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/0_sin_perfil_$n.png'));
    });
  }
}
