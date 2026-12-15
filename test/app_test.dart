import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/repositorio_perfil.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/models/receta.dart';
import 'package:recetas/state/providers.dart';

class _PerfilFijo extends RepositorioPerfil {
  _PerfilFijo(this.perfil);
  Perfil? perfil;

  @override
  Future<Perfil?> cargar() async => perfil;

  @override
  Future<void> guardar(Perfil p) async => perfil = p;
}

class _RecetasDelArchivo implements RepositorioRecetas {
  @override
  Future<List<Receta>> todas() async =>
      parsearRecetas(File('assets/recetas.json').readAsStringSync());
}

Future<void> _iniciar(WidgetTester tester, Perfil? perfil) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      repositorioPerfilProvider.overrideWithValue(_PerfilFijo(perfil)),
      repositorioRecetasProvider.overrideWithValue(_RecetasDelArchivo()),
    ],
    child: const RecetasApp(),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sin perfil, Para vos invita a completarlo', (tester) async {
    await _iniciar(tester, null);
    expect(find.text('Completar perfil'), findsOneWidget);
  });

  testWidgets('con perfil, Para vos muestra recetas ajustadas', (tester) async {
    await _iniciar(
      tester,
      const Perfil(gastoBase: 2000, gastoExtra: 500, objetivo: Objetivo.bajar),
    );
    expect(find.textContaining('Meta: 2000 kcal'), findsOneWidget);
    expect(find.textContaining('ajustada'), findsWidgets);
  });
}
