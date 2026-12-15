// Genera capturas de las pantallas: flutter test capturas_test --update-goldens
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/repositorio_perfil.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/models/receta.dart';
import 'package:recetas/state/providers.dart';
import 'package:recetas/main.dart';

class _P extends RepositorioPerfil {
  _P(this.p);
  Perfil? p;
  @override
  Future<Perfil?> cargar() async => p;
  @override
  Future<void> guardar(Perfil x) async => p = x;
}

class _R implements RepositorioRecetas {
  @override
  Future<List<Receta>> todas() async =>
      parsearRecetas(File('assets/recetas.json').readAsStringSync());
}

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

Future<void> _app(WidgetTester t, Perfil? p, Brightness b) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.625;
  t.platformDispatcher.platformBrightnessTestValue = b;
  await t.pumpWidget(ProviderScope(
    overrides: [
      repositorioPerfilProvider.overrideWithValue(_P(p)),
      repositorioRecetasProvider.overrideWithValue(_R()),
    ],
    child: const RecetasApp(),
  ));
  await t.pumpAndSettle();
}

const _perfil = Perfil(gastoBase: 2000, gastoExtra: 500, objetivo: Objetivo.bajar);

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
    testWidgets('sin perfil $n', (t) async {
      await _app(t, null, b);
      await expectLater(find.byType(RecetasApp), matchesGoldenFile('png/0_sin_perfil_$n.png'));
    });
  }
}
