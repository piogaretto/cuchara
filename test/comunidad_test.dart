import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recetas/data/comunidad.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/ingrediente.dart';
import 'package:recetas/models/receta.dart';
import 'package:recetas/state/comunidad.dart';

import 'ayuda.dart';
import 'comunidad_en_memoria.dart';

Receta tostadas({EstadoReceta estado = EstadoReceta.publicada}) {
  final c = catalogoDelArchivo();
  return Receta(
    id: 'tostadas',
    titulo: 'Tostadas con palta y tomate',
    descripcion: 'Rápidas para la mañana.',
    tipoComida: TipoComida.desayuno,
    ingredientes: [
      Ingrediente(alimento: c.todos.first, cantidad: 100),
    ],
    pasos: const ['Tostar y armar.'],
    autorId: 'ana',
    autorNombre: 'Ana',
    origen: OrigenReceta.usuario,
    estado: estado,
  );
}

Future<ComunidadEnMemoria> _iniciar(WidgetTester tester,
    {Cuenta? cuenta, List<Receta>? recetas, bool conGoogle = false}) async {
  // Pantalla alta: los formularios entran enteros sin tener que desplazar.
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final comunidad = ComunidadEnMemoria(cuenta: cuenta, conGoogle: conGoogle)..sembrar(recetas ?? [tostadas()]);
  comunidad.puntajesBase['tostadas'] = const Puntaje(16, 4); // 4 votos, promedio 4
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...datosDePrueba(perfilEjemplo),
      repositorioComunidadProvider.overrideWithValue(comunidad),
    ],
    child: const RecetasApp(),
  ));
  await tester.pumpAndSettle();
  return comunidad;
}

Future<void> _irAComunidad(WidgetTester tester) async {
  await tester.tap(find.text('Explorar'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('De la gente'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sin servidor no aparece nada de comunidad', (tester) async {
    await tester.pumpWidget(ProviderScope(overrides: datosDePrueba(perfilEjemplo), child: const RecetasApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explorar'));
    await tester.pumpAndSettle();
    expect(find.text('De la gente'), findsNothing);
    expect(find.text('Subir receta'), findsNothing);
  });

  testWidgets('explorar junta las de la gente con las de Cuchara, con autor y estrellas', (tester) async {
    await _iniciar(tester);
    await tester.tap(find.text('Explorar'));
    await tester.pumpAndSettle();
    expect(find.text('Las más valoradas'), findsOneWidget);
    expect(find.text('Tostadas con palta y tomate'), findsNWidgets(2)); // en el podio y en la lista
    expect(find.textContaining('por Ana'), findsWidgets);
    expect(find.textContaining('Cuchara · '), findsWidgets);
    expect(find.text('4,0 · por Ana'), findsOneWidget); // el podio

    await tester.tap(find.text('De Cuchara'));
    await tester.pumpAndSettle();
    expect(find.text('Tostadas con palta y tomate'), findsNothing);
  });

  testWidgets('se puede entrar con Google y el voto se cuenta', (tester) async {
    final comunidad = await _iniciar(tester, conGoogle: true);
    await _irAComunidad(tester);
    await tester.tap(find.text('Tostadas con palta y tomate'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('5 estrellas'));
    await tester.pumpAndSettle();
    expect(find.text('o con tu email'), findsOneWidget);
    await tester.tap(find.text('Continuar con Google'));
    await tester.pumpAndSettle();
    expect(comunidad.cuenta?.nombre, 'Juan Pérez');
    expect(comunidad.estrellas, {'tostadas': 5});
  });

  testWidgets('sin Google configurado no aparece el botón', (tester) async {
    await _iniciar(tester);
    await _irAComunidad(tester);
    await tester.tap(find.text('Tostadas con palta y tomate'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('5 estrellas'));
    await tester.pumpAndSettle();
    expect(find.text('Continuar con Google'), findsNothing);
  });

  testWidgets('para calificar pide entrar, y después cuenta el voto', (tester) async {
    final comunidad = await _iniciar(tester);
    await _irAComunidad(tester);
    await tester.tap(find.text('Tostadas con palta y tomate'));
    await tester.pumpAndSettle();
    expect(find.text('4 votos'), findsOneWidget);
    await tester.tap(find.byTooltip('2 estrellas'));
    await tester.pumpAndSettle();
    expect(find.text('Entrar'), findsWidgets);

    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'j@ejemplo.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Contraseña'), 'clave-buena');
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();

    // Vuelve al detalle con la sesión iniciada y el voto ya contado: (16 + 2) / 5.
    expect(comunidad.estrellas, {'tostadas': 2});
    expect(find.text('5 votos'), findsOneWidget);
    expect(find.text('3,6'), findsOneWidget);
    expect(find.text('Tu nota: Meh'), findsOneWidget);

    // Tocar la misma estrella la saca.
    await tester.tap(find.byTooltip('2 estrellas'));
    await tester.pumpAndSettle();
    expect(comunidad.estrellas, isEmpty);
    expect(find.text('4 votos'), findsOneWidget);
  });

  testWidgets('las recetas de Cuchara también se califican', (tester) async {
    final comunidad = await _iniciar(tester, cuenta: const Cuenta(id: 'yo', nombre: 'Juan'));
    await tester.tap(find.text('Explorar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(SearchBar), 'mousse');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mousse de chocolate'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('5 estrellas'));
    await tester.pumpAndSettle();
    expect(comunidad.estrellas.keys.single, startsWith('oficial:'));
    expect(find.text('Tu nota: ¡Un golazo!'), findsOneWidget);
  });

  testWidgets('el autor no califica su propia receta', (tester) async {
    await _iniciar(tester, cuenta: const Cuenta(id: 'ana', nombre: 'Ana'));
    await _irAComunidad(tester);
    await tester.tap(find.text('Tostadas con palta y tomate'));
    await tester.pumpAndSettle();
    expect(find.text('Así la calificaron'), findsOneWidget);
    expect(find.byTooltip('5 estrellas'), findsNothing);
  });

  testWidgets('una receta guardada aparece adaptada en Para vos', (tester) async {
    eleccionesDePrueba = {'desayuno': 'tostadas'};
    addTearDown(() => eleccionesDePrueba = {});
    final comunidad = await _iniciar(tester, cuenta: const Cuenta(id: 'yo', nombre: 'Juan'));
    expect(find.text('Tostadas con palta y tomate'), findsNothing);
    await _irAComunidad(tester);
    await tester.tap(find.text('Tostadas con palta y tomate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(comunidad.guardadasIds, {'tostadas'});
    expect(find.text('En Para vos'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Para vos').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Tostadas con palta y tomate'), 200);
    expect(find.text('Tostadas con palta y tomate'), findsOneWidget);
  });

  testWidgets('una receta privada está en Para vos, no en Explorar, y se puede compartir', (tester) async {
    eleccionesDePrueba = {'desayuno': 'tostadas'};
    addTearDown(() => eleccionesDePrueba = {});
    final comunidad = await _iniciar(tester,
        cuenta: const Cuenta(id: 'ana', nombre: 'Ana'), recetas: [tostadas(estado: EstadoReceta.borrador)]);
    await tester.scrollUntilVisible(find.text('Tostadas con palta y tomate'), 200);
    expect(find.text('Tostadas con palta y tomate'), findsOneWidget);

    await _irAComunidad(tester);
    expect(find.text('Tostadas con palta y tomate'), findsNothing);

    await tester.tap(find.text('Para vos').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Tostadas con palta y tomate'), 200);
    await tester.tap(find.text('Tostadas con palta y tomate'));
    await tester.pumpAndSettle();
    expect(find.text('Privada: solo la ves vos.'), findsOneWidget);
    await tester.tap(find.text('Compartir'));
    await tester.pumpAndSettle();
    expect(comunidad.recetas['tostadas']!.estado, EstadoReceta.pendiente);
  });

  testWidgets('subir una receta la deja en revisión, no publicada', (tester) async {
    final comunidad = await _iniciar(tester, cuenta: const Cuenta(id: 'yo', nombre: 'Juan'), recetas: []);
    await _irAComunidad(tester);
    expect(find.textContaining('Compartí la primera receta'), findsOneWidget);
    await tester.tap(find.text('Subir receta').first);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Nombre de la receta'), 'Ensalada tibia');
    await tester.ensureVisible(find.text('Agregar ingrediente'));
    await tester.tap(find.text('Agregar ingrediente'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byWidgetPredicate((w) => w is TextField && w.decoration?.suffixText != null && w.decoration?.labelText == null).first, '150');
    await tester.ensureVisible(find.widgetWithText(TextFormField, 'Paso 1'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Paso 1'), 'Mezclar todo.');
    // Un ingrediente que se cuenta: 2 huevos grandes, sin pesarlos.
    await tester.ensureVisible(find.text('Agregar ingrediente'));
    await tester.tap(find.text('Agregar ingrediente'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(SearchBar), 'huevos');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Huevos'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('medidas-huevos')));
    await tester.tap(find.byKey(const Key('medidas-huevos')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grande · 50 g'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byWidgetPredicate((w) => w is TextField && w.textAlign == TextAlign.end).last, '2');
    // Desde Explorar arranca marcada para compartir.
    await tester.ensureVisible(find.text('Guardar y compartir'));
    await tester.tap(find.text('Guardar y compartir'));
    await tester.pumpAndSettle();

    final subida = comunidad.recetas.values.single;
    expect(subida.titulo, 'Ensalada tibia');
    expect(subida.estado, EstadoReceta.pendiente);
    expect([for (final i in subida.ingredientes) i.cantidad], [150, 100]); // rinde 1
    expect(subida.rinde, 1);
    // Todavía no aparece en Explorar.
    expect(find.text('Ensalada tibia'), findsNothing);
  });

  testWidgets('moderación publica una receta pendiente', (tester) async {
    final comunidad = await _iniciar(
      tester,
      cuenta: const Cuenta(id: 'mod', nombre: 'J', esModerador: true),
      recetas: [tostadas(estado: EstadoReceta.pendiente)],
    );
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Para revisar'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Para revisar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tostadas con palta y tomate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publicar'));
    await tester.pumpAndSettle();
    expect(comunidad.recetas['tostadas']!.estado, EstadoReceta.publicada);
    expect(find.text('No hay recetas esperando revisión.'), findsOneWidget);
  });

  testWidgets('reportar manda el motivo', (tester) async {
    final comunidad = await _iniciar(tester, cuenta: const Cuenta(id: 'yo', nombre: 'Juan'));
    await _irAComunidad(tester);
    await tester.tap(find.text('Tostadas con palta y tomate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reportar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(MotivoReporte.peligrosa.etiqueta));
    await tester.pumpAndSettle();
    expect(comunidad.reportes.single.$2, MotivoReporte.peligrosa);
  });

  group('sin conexión', () {
    const yo = Cuenta(id: 'yo', nombre: 'Juan');
    final mia = recetaDeFila({
      ...filaCompletaDeReceta(tostadas(estado: EstadoReceta.borrador)),
      'id': 'mia',
      'autor_id': 'yo',
      'titulo': 'Mi guiso',
    }, catalogoDelArchivo())!;

    ProviderContainer abrir(ComunidadEnMemoria c, PerfilEnMemoria perfil) {
      final contenedor = ProviderContainer(overrides: [
        ...datosDePrueba(perfilEjemplo, null, null, null, null, null, null, perfil),
        repositorioComunidadProvider.overrideWithValue(c),
      ]);
      addTearDown(contenedor.dispose);
      contenedor.listen(recetasDisponiblesProvider, (_, _) {});
      return contenedor;
    }

    Future<Set<String>> disponibles(ProviderContainer c) async {
      await c.read(recetasDisponiblesProvider.future);
      await pumpEventQueue();
      return {for (final r in await c.read(recetasDisponiblesProvider.future)) r.id};
    }

    test('las propias y las guardadas siguen estando, con la última copia', () async {
      final perfil = PerfilEnMemoria(perfilEjemplo);
      final c = ComunidadEnMemoria(cuenta: yo)
        ..sembrar([tostadas(), mia])
        ..guardadasIds.add('tostadas');
      expect(await disponibles(abrir(c, perfil)), containsAll(['mia', 'tostadas']));

      c.sinConexion = true;
      final sinRed = abrir(c, perfil);
      expect(await disponibles(sinRed), containsAll(['mia', 'tostadas']));
      final copia = sinRed.read(misRecetasProvider).value!;
      expect((copia.sinConexion, copia.hayCopia), (true, true));
      expect(copia.recetas.single.kcal, closeTo(mia.kcal, 0.001));
      expect(copia.recetas.single.estado, EstadoReceta.borrador);

      // Vuelve la conexión y desde otro teléfono se borró una.
      c
        ..sinConexion = false
        ..recetas.remove('mia');
      expect(await disponibles(abrir(c, perfil)), isNot(contains('mia')));
      c.sinConexion = true;
      expect(await disponibles(abrir(c, perfil)), isNot(contains('mia')));
    });

    test('si nunca se bajaron no dice que no tiene recetas, y Para vos anda igual', () async {
      final c = ComunidadEnMemoria(cuenta: yo)..sinConexion = true;
      final contenedor = abrir(c, PerfilEnMemoria(perfilEjemplo));
      expect(await disponibles(contenedor), isNotEmpty);
      expect(contenedor.read(misRecetasProvider).value!.hayCopia, isFalse);
    });

    test('la copia de una cuenta no se ve con otra', () async {
      final perfil = PerfilEnMemoria(perfilEjemplo);
      await disponibles(abrir(ComunidadEnMemoria(cuenta: yo)..sembrar([mia]), perfil));
      final otra = ComunidadEnMemoria(cuenta: const Cuenta(id: 'otra', nombre: 'Ana'))..sinConexion = true;
      expect(await disponibles(abrir(otra, perfil)), isNot(contains('mia')));
    });

    testWidgets('Mis recetas avisa que es la copia, y cerrar sesión la borra', (tester) async {
      tester.view.physicalSize = const Size(1080, 5000);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final perfil = PerfilEnMemoria(perfilEjemplo)
        ..copias['mias'] = (cuenta: 'yo', filas: [filaCompletaDeReceta(mia)]);
      final c = ComunidadEnMemoria(cuenta: yo)..sinConexion = true;
      await tester.pumpWidget(ProviderScope(
        overrides: [
          ...datosDePrueba(perfilEjemplo, null, null, null, null, null, null, perfil),
          repositorioComunidadProvider.overrideWithValue(c),
        ],
        child: const RecetasApp(),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Perfil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mis recetas'));
      await tester.pumpAndSettle();
      expect(find.text('Mi guiso'), findsOneWidget);
      expect(find.text('Sin conexión: estás viendo la última copia.'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
      expect(perfil.copias, isEmpty);
    });
  });
}
