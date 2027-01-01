import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recetas/data/archivos.dart';
import 'package:recetas/data/repositorio_perfil.dart';
import 'package:recetas/data/respaldo.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/dia.dart';
import 'package:recetas/models/pais.dart';
import 'package:recetas/state/providers.dart';
import 'package:recetas/ui/raiz.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ayuda.dart';

/// El selector de archivos, de mentira: un solo archivo.
class ArchivosFalsos implements Archivos {
  String? archivo;
  String? nombre;

  @override
  Future<bool> guardar(String n, String texto) async {
    nombre = n;
    archivo = texto;
    return true;
  }

  @override
  Future<String?> abrir() async => archivo;
}

final _ahora = DateTime(2026, 12, 17, 10);

Future<void> _sembrar() async {
  SharedPreferences.setMockInitialValues({
    'sb-abc-auth-token': 'secreto',
    'health_connect': true,
    'dato_de_otra_version': 7,
  });
  final p = RepositorioPerfil();
  await p.guardar(perfilEjemplo);
  await p.guardarDiario({
    '2026-12-15': const [EntradaReceta(recetaId: 'avena-banana')],
    '2026-12-16': const [EntradaAlimento(alimentoId: 'banana', cantidad: 120)],
  });
  await p.guardarFavoritas({'avena-banana'});
}

Future<Map<String, Object?>> _todo() async {
  final prefs = await SharedPreferences.getInstance();
  return {for (final k in prefs.getKeys()) k: prefs.get(k)};
}

void main() {
  tearDown(() => paisActual = Pais.uruguay);
  final repo = RepositorioRespaldo();

  test('la copia trae todo menos la sesión, y se recupera en otro teléfono', () async {
    await _sembrar();
    final texto = (await repo.armar(_ahora)).escribir();
    expect(texto, isNot(contains('secreto')));

    SharedPreferences.setMockInitialValues({'sb-abc-auth-token': 'de-este', 'favoritas': ['otra'], 'guia_para_vos_vista': true});
    final copia = Respaldo.leer(texto);
    expect(copia.diasDeDiario, 2);
    expect(copia.fecha, _ahora);
    await repo.recuperar(copia, _ahora);

    final p = RepositorioPerfil();
    expect((await p.cargar())!.toJson(), perfilEjemplo.toJson());
    expect((await p.cargarDiario()).keys, ['2026-12-15', '2026-12-16']);
    expect(await p.cargarFavoritas(), {'avena-banana'});
    expect(await p.cargarHealthConnect(), isTrue);
    final todo = await _todo();
    expect(todo['dato_de_otra_version'], 7);
    expect(todo['sb-abc-auth-token'], 'de-este');
    expect(todo, isNot(contains('guia_para_vos_vista'))); // reemplaza, no mezcla
  });

  test('deshacer vuelve a lo de antes, hasta 7 días después', () async {
    await _sembrar();
    final copia = await repo.armar(_ahora);
    SharedPreferences.setMockInitialValues({'favoritas': ['otra']});
    await repo.recuperar(copia, _ahora);
    expect(await repo.paraDeshacer(_ahora.add(const Duration(days: 6))), _ahora);
    await repo.deshacer();
    expect(await _todo(), {'favoritas': ['otra']});
    expect(await repo.paraDeshacer(_ahora), isNull);

    await repo.recuperar(copia, _ahora);
    expect(await repo.paraDeshacer(_ahora.add(const Duration(days: 8))), isNull);
  });

  test('una copia que no se entiende no toca nada', () async {
    await _sembrar();
    final antes = await _todo();
    for (final malo in ['', 'hola', '{}', '[1]', '{"app":"otra"}', '{"app":"cuchara","formato":1}']) {
      expect(() => Respaldo.leer(malo), throwsA(isA<ErrorRespaldo>()), reason: malo);
    }
    expect(
      () => Respaldo.leer('{"app":"cuchara","formato":99,"fecha":"2026-12-17","datos":{}}'),
      throwsA(isA<ErrorRespaldo>().having((e) => e.mensaje, 'mensaje', contains('más nueva'))),
    );
    final rota = Respaldo.leer(jsonEncode({
      'app': 'cuchara',
      'formato': 1,
      'fecha': '2026-12-17',
      'datos': {'perfil': '{"objetivo":"uno que no existe"}'},
    }));
    await expectLater(repo.recuperar(rota, _ahora), throwsA(isA<ErrorRespaldo>()));
    expect(await _todo(), antes);
  });

  testWidgets('desde Ajustes se guarda, se recupera y la app muestra lo recuperado', (tester) async {
    tester.view.physicalSize = const Size(1080, 5000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await _sembrar();
    final archivos = ArchivosFalsos();
    await tester.pumpWidget(Raiz(
      overrides: [
        // El primero es el perfil en memoria: acá va el de verdad.
        ...datosDePrueba(null).skip(1),
        repositorioPerfilProvider.overrideWith((ref) => RepositorioPerfil()),
        relojProvider.overrideWithValue(() => _ahora),
        archivosProvider.overrideWithValue(archivos),
      ],
      child: const RecetasApp(),
    ));
    await tester.pumpAndSettle();
    Future<void> aAjustes() async {
      await tester.tap(find.text('Perfil'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ajustes'));
      await tester.pumpAndSettle();
    }

    await aAjustes();
    expect(find.text('Todavía no guardaste ninguna copia.'), findsOneWidget);
    await tester.tap(find.text('Guardar una copia'));
    await tester.pumpAndSettle();
    expect(archivos.nombre, 'cuchara-2026-12-17.json');
    expect(find.text('Última copia: 17/12/2026'), findsOneWidget);

    // Un teléfono sin nada: la bienvenida ofrece recuperarla. La copia es de
    // Brasil, así que la app además cambia de idioma.
    final copia = jsonDecode(archivos.archivo!) as Map<String, dynamic>;
    (copia['datos'] as Map<String, dynamic>)['pais'] = Pais.brasil.codigo;
    archivos.archivo = jsonEncode(copia);
    for (final k in (await _todo()).keys) {
      await (await SharedPreferences.getInstance()).remove(k);
    }
    Raiz.reiniciar(tester.element(find.byType(RecetasApp)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya usaba Cuchara: recuperar una copia'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Es del 17/12/2026 y trae 2 días de diario.'), findsOneWidget);
    await tester.tap(find.text('Recuperar'));
    await tester.pumpAndSettle();
    expect(find.text('Listo, recuperamos tus datos'), findsOneWidget);
    expect(find.text('Para você'), findsWidgets);
    expect(find.text('Empezar'), findsNothing);
  });
}
