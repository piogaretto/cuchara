import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recetas/logic/macros.dart';
import 'package:recetas/logic/recordatorios.dart';
import 'package:recetas/main.dart';
import 'package:recetas/models/receta.dart';
import 'package:recetas/ui/pages/ajustes_page.dart';

import 'ayuda.dart';

EstadoDeHoy _hoy({Set<TipoComida> hechas = const {}, double kcal = 0, double proteina = 0}) => EstadoDeHoy(
  fecha: DateTime(2026, 12, 16),
  perfilHoy: perfilEjemplo,
  perfil: perfilEjemplo,
  hechas: hechas,
  kcalComidas: kcal,
  proteinaComida: proteina,
);

const _activos = AjustesRecordatorios(activos: true);

void main() {
  final nueve = DateTime(2026, 12, 16, 9);

  test('apagados por defecto: no se programa nada', () {
    expect(planificarAvisos(const AjustesRecordatorios(), _hoy(), nueve), isEmpty);
    expect(planificarAvisos(_activos, null, nueve), isEmpty);
  });

  test('por defecto, almuerzo y cena durante una semana', () {
    final avisos = planificarAvisos(_activos, _hoy(), nueve);
    expect(avisos, hasLength(14));
    expect(avisos.first.cuando, DateTime(2026, 12, 16, 12));
    expect(avisos[1].cuando, DateTime(2026, 12, 16, 20));
    expect(avisos.last.cuando, DateTime(2026, 12, 22, 20));
    expect(avisos.map((a) => a.id).toSet(), hasLength(14));
    // Sin nada anotado: pregunta y dice la proteína de esa comida.
    final almuerzo = metasDeHoy(perfilEjemplo)[TipoComida.almuerzo]!.proteina!.round();
    expect(avisos.first.titulo, '¿Qué almorzás hoy?');
    expect(avisos.first.cuerpo, contains('$almuerzo g de proteína'));
  });

  test('con algo anotado, dice cuánta proteína falta en el día', () {
    final avisos = planificarAvisos(_activos, _hoy(hechas: {TipoComida.desayuno}, kcal: 450, proteina: 20), nueve);
    final falta = (macrosDe(perfilEjemplo).proteina - 20).round();
    expect(avisos.first.titulo, 'Te faltan $falta g de proteína para tu objetivo');
    expect(avisos.first.cuerpo, contains('almorzar'));
    // Mañana todavía no hay nada anotado.
    expect(avisos[2].titulo, '¿Qué almorzás hoy?');
  });

  test('no avisa de una comida ya anotada ni de horas que pasaron', () {
    final avisos = planificarAvisos(_activos, _hoy(hechas: {TipoComida.almuerzo}, kcal: 700, proteina: 45), nueve);
    expect(avisos.first.cuando, DateTime(2026, 12, 16, 20));
    final noche = planificarAvisos(_activos, _hoy(), DateTime(2026, 12, 16, 21));
    expect(noche.first.cuando, DateTime(2026, 12, 17, 12));
  });

  test('con la proteína cumplida, el aviso es suave', () {
    final avisos = planificarAvisos(_activos, _hoy(hechas: {TipoComida.almuerzo}, kcal: 1200, proteina: 200), nueve);
    expect(avisos.first.titulo, '¿Qué cenás hoy?');
    expect(avisos.first.cuerpo, contains('Ya llegaste'));
  });

  test('cada momento se prende, se apaga y cambia de hora', () {
    final a = _activos
        .conMomento(MomentoAviso.cena, activo: false)
        .conMomento(MomentoAviso.merienda, minutos: 17 * 60 + 30, activo: true);
    final copia = AjustesRecordatorios.fromJson(a.toJson());
    expect(copia.activos, isTrue);
    expect(copia.activo(MomentoAviso.cena), isFalse);
    expect(copia.activo(MomentoAviso.almuerzo), isTrue);
    expect(horaLegible(copia.minutos(MomentoAviso.merienda)), '17:30');
    final avisos = planificarAvisos(copia, _hoy(), nueve);
    expect(avisos.take(2).map((x) => x.cuando), [DateTime(2026, 12, 16, 12), DateTime(2026, 12, 16, 17, 30)]);
  });

  testWidgets('Para vos los ofrece una vez; al activarlos se programan', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final notificador = NotificadorFalso();
    await tester.pumpWidget(
      ProviderScope(
        overrides: datosDePrueba(perfilEjemplo, null, null, null, null, null, notificador),
        child: const RecetasApp(),
      ),
    );
    await tester.pumpAndSettle();
    // Primero la guía; después, la oferta.
    expect(find.textContaining('¿Te avisamos?'), findsNothing);
    await tester.tap(find.byTooltip('Entendido'));
    await tester.pumpAndSettle();
    expect(find.textContaining('¿Te avisamos?'), findsOneWidget);
    await tester.tap(find.text('Avisarme'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(notificador.pedidos, 1);
    expect(find.textContaining('¿Te avisamos?'), findsNothing);
    expect(notificador.programados, isNotEmpty);
    expect(notificador.programados.length, greaterThanOrEqualTo(12));
  });

  testWidgets('sin permiso quedan apagados', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final notificador = NotificadorFalso(permiso: false);
    await tester.pumpWidget(
      ProviderScope(
        overrides: datosDePrueba(perfilEjemplo, null, null, null, null, null, notificador),
        child: const MaterialApp(home: AjustesPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Recordatorios'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('recordatorios-activos')));
    await tester.pumpAndSettle();
    expect(find.textContaining('permití las notificaciones'), findsOneWidget);
    expect(find.text('Almuerzo'), findsNothing);

    notificador.permiso = true;
    await tester.tap(find.byKey(const ValueKey('recordatorios-activos')));
    await tester.pumpAndSettle();
    expect(find.text('Almuerzo'), findsOneWidget);
    expect(find.text('12:00'), findsOneWidget);
    await tester.tap(find.text('Mandar uno de prueba'));
    await tester.pumpAndSettle();
    expect(notificador.mostrados, hasLength(1));
  });
}
