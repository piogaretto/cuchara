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
    expect(find.text('Cargar mis datos'), findsOneWidget);
  });

  testWidgets('con perfil, Para vos muestra recetas ajustadas', (tester) async {
    await _iniciar(
      tester,
      const Perfil(gastoBase: 2000, gastoExtra: 500, objetivo: Objetivo.bajar),
    );
    expect(find.textContaining('Tu día: 2000 kcal'), findsOneWidget);
    expect(find.text('meta 500 kcal'), findsOneWidget); // desayuno
    expect(find.textContaining('Más '), findsWidgets);
  });

  testWidgets('el detalle compara la versión para vos con la original', (tester) async {
    await _iniciar(
      tester,
      const Perfil(gastoBase: 2000, gastoExtra: 500, objetivo: Objetivo.bajar),
    );
    await tester.tap(find.text('Bowl de pollo con arroz integral'));
    await tester.pumpAndSettle();
    expect(find.text('Para vos'), findsWidgets);
    expect(find.textContaining('Original: 70 g'), findsOneWidget);

    await tester.tap(find.text('Original'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Original: 70 g'), findsNothing);
    expect(find.text('70 g'), findsOneWidget);
  });
}
