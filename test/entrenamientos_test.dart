import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/health_connect.dart';
import 'package:recetas/data/salud_samsung.dart';
import 'package:recetas/logic/calculo_calorico.dart';
import 'package:recetas/logic/entrenamientos.dart';
import 'package:recetas/models/dia.dart';
import 'package:recetas/models/diario.dart';
import 'package:recetas/models/receta.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/state/entrenamientos.dart';
import 'package:recetas/state/providers.dart';
import 'package:recetas/main.dart';
import 'package:recetas/ui/widgets/health_connect.dart';

import 'ayuda.dart';

DateTime h(int hora, [int min = 0]) => DateTime(2026, 12, 16, hora, min);

const hevy = 'com.hevy';
const samsung = 'com.sec.android.app.shealth';

void main() {
  group('contar entrenamientos', () {
    test('Hevy anota calorías totales: se les resta el reposo', () {
      final r = contarEntrenamientos(
        [SesionEjercicio(inicio: h(18), fin: h(19), origen: hevy, nombre: 'Fuerza', kcalTotales: 400)],
        const [],
        reposoPorHora: 70,
      );
      expect(r.kcal, 330);
      expect(r.entrenamientos.single.estimado, isTrue);
    });

    test('con calorías activas de la misma app, se usan esas', () {
      final r = contarEntrenamientos(
        [SesionEjercicio(inicio: h(8), fin: h(9), origen: samsung, nombre: 'Bici', kcalTotales: 500)],
        [
          RegistroCalorias(inicio: h(8), fin: h(8, 30), origen: samsung, kcal: 200),
          RegistroCalorias(inicio: h(8, 30), fin: h(9), origen: samsung, kcal: 220),
        ],
        reposoPorHora: 70,
      );
      expect(r.kcal, 420);
      expect(r.entrenamientos.single.estimado, isFalse);
    });

    test('las calorías activas fuera de los entrenamientos no suman (ya están en el gasto diario)', () {
      final r = contarEntrenamientos(
        [SesionEjercicio(inicio: h(8), fin: h(9), origen: samsung, kcalTotales: 0)],
        [
          // Caminar en el día, anotado por Samsung Health todo el día.
          RegistroCalorias(inicio: h(0), fin: h(8), origen: samsung, kcal: 300),
          RegistroCalorias(inicio: h(8), fin: h(9), origen: samsung, kcal: 250),
          RegistroCalorias(inicio: h(12), fin: h(13), origen: samsung, kcal: 60),
        ],
        reposoPorHora: 70,
      );
      expect(r.kcal, 250);
    });

    test('un registro que cae en parte adentro cuenta en proporción', () {
      final r = contarEntrenamientos(
        [SesionEjercicio(inicio: h(10), fin: h(11), origen: samsung)],
        [RegistroCalorias(inicio: h(10, 30), fin: h(11, 30), origen: samsung, kcal: 300)],
        reposoPorHora: 70,
      );
      expect(r.kcal, closeTo(150, 0.01));
    });

    test('calorías de otra app no se mezclan con el entrenamiento', () {
      final r = contarEntrenamientos(
        [SesionEjercicio(inicio: h(18), fin: h(19), origen: hevy, kcalTotales: 370)],
        [RegistroCalorias(inicio: h(0), fin: h(23, 59), origen: samsung, kcal: 600)],
        reposoPorHora: 70,
      );
      expect(r.kcal, 300);
    });

    test('Hevy y Samsung Health un mismo día: se suman', () {
      final r = contarEntrenamientos(
        [
          SesionEjercicio(inicio: h(7), fin: h(8), origen: samsung, nombre: 'Bici'),
          SesionEjercicio(inicio: h(18), fin: h(19), origen: hevy, nombre: 'Fuerza', kcalTotales: 370),
        ],
        [RegistroCalorias(inicio: h(7), fin: h(8), origen: samsung, kcal: 450)],
        reposoPorHora: 70,
      );
      expect(r.kcal, 750);
      expect([for (final e in r.entrenamientos) e.sesion.nombre], ['Bici', 'Fuerza']);
    });

    test('el mismo entrenamiento anotado por dos apps cuenta una vez (el mayor)', () {
      final r = contarEntrenamientos(
        [
          SesionEjercicio(inicio: h(18), fin: h(19), origen: hevy, kcalTotales: 370),
          SesionEjercicio(inicio: h(18, 2), fin: h(19, 5), origen: samsung),
        ],
        [RegistroCalorias(inicio: h(18, 2), fin: h(19, 5), origen: samsung, kcal: 340)],
        reposoPorHora: 70,
      );
      expect(r.entrenamientos, hasLength(1));
      expect(r.kcal, 340);
    });

    test('nunca resta: un total menor que el reposo cuenta 0', () {
      final r = contarEntrenamientos(
        [SesionEjercicio(inicio: h(9), fin: h(10), origen: hevy, kcalTotales: 30)],
        const [],
        reposoPorHora: 70,
      );
      expect(r.kcal, 0);
    });
  });

  group('sin calorías de la app', () {
    test('se calculan con el deporte y la duración, por encima del reposo', () {
      final r = contarEntrenamientos(
        [SesionEjercicio(inicio: h(18), fin: h(19, 30), origen: 'com.xiaomi.wearable', met: 7)],
        const [],
        reposoPorHora: 70,
      );
      expect(r.kcal, closeTo(6 * 70 * 1.5, 0.01));
      expect(r.entrenamientos.single.porDeporte, isTrue);
    });

    test('sin saber el deporte no se inventa nada', () {
      final r = contarEntrenamientos(
        [SesionEjercicio(inicio: h(18), fin: h(19), origen: 'com.xiaomi.wearable')],
        const [],
        reposoPorHora: 70,
      );
      expect(r.kcal, 0);
    });

    test('las calorías anotadas por otra app ganan, aunque sean menos', () {
      final r = contarEntrenamientos(
        [
          SesionEjercicio(inicio: h(18), fin: h(19), origen: 'com.xiaomi.wearable', met: 7),
          SesionEjercicio(inicio: h(18), fin: h(19), origen: hevy, kcalTotales: 370),
        ],
        const [],
        reposoPorHora: 70,
      );
      expect(r.kcal, 300);
    });
  });

  group('kcal de todo el día', () {
    const google = 'com.fitbit.FitbitMobile';
    ResumenEntrenamientos contar({
      List<SesionEjercicio> sesiones = const [],
      List<RegistroCalorias> activas = const [],
      List<RegistroCalorias> totales = const [],
      double yaContado = 0,
      DateTime? hasta,
    }) =>
        contarEntrenamientos(sesiones, activas,
            totales: totales, reposoPorHora: 70, yaContado: yaContado, hasta: hasta ?? h(12));

    test('de las totales se resta el reposo, hasta la hora en que se lee', () {
      final r = contar(totales: [
        RegistroCalorias(inicio: h(0), fin: DateTime(2026, 12, 17), origen: google, kcal: 70 * 12 + 250),
      ]);
      expect(r.movimiento, closeTo(250, 0.01));
      expect(r.quemadas, closeTo(250, 0.01));
    });

    test('a la meta suma solo lo que pasa del movimiento ya incluido', () {
      final activas = [RegistroCalorias(inicio: h(9), fin: h(10), origen: google, kcal: 250)];
      expect(contar(activas: activas, yaContado: 300).extra, 0);
      expect(contar(activas: activas, yaContado: 200).extra, 50);
    });

    test('dos apps que ven el mismo movimiento no se suman', () {
      final r = contar(activas: [
        RegistroCalorias(inicio: h(9), fin: h(10), origen: google, kcal: 250),
        RegistroCalorias(inicio: h(9), fin: h(10), origen: samsung, kcal: 200),
      ], totales: [
        RegistroCalorias(inicio: h(9), fin: h(10), origen: google, kcal: 300),
      ]);
      expect(r.movimiento, 250);
    });

    test('el entrenamiento no se cuenta también como movimiento', () {
      final sesiones = [SesionEjercicio(inicio: h(8), fin: h(9), origen: samsung, kcalTotales: 470)];
      final entreno = RegistroCalorias(inicio: h(8), fin: h(9), origen: samsung, kcal: 470);
      // Samsung Health: solo el total del entrenamiento.
      final solo = contar(sesiones: sesiones, totales: [entreno]);
      expect((solo.kcal, solo.movimiento), (400, 0));
      // Con un registro de todo el día que ya lo incluye.
      final dia = contar(sesiones: sesiones, totales: [
        entreno,
        RegistroCalorias(inicio: h(0), fin: h(12), origen: samsung, kcal: 70 * 12 + 550),
      ]);
      expect(dia.movimiento, closeTo(150, 0.01));
      expect(dia.quemadas, closeTo(550, 0.01));
      // Y si otra app lo anotó minuto a minuto.
      final otra = contar(sesiones: sesiones, activas: [
        RegistroCalorias(inicio: h(8, 30), fin: h(8, 31), origen: google, kcal: 9),
        RegistroCalorias(inicio: h(10), fin: h(10, 1), origen: google, kcal: 5),
      ]);
      expect(otra.movimiento, 5);
    });
  });

  test('el resumen por hora de Samsung Health no cambia el entrenamiento y completa el movimiento', () {
    final r = contarEntrenamientos(
      [SesionEjercicio(inicio: h(8), fin: h(8, 30), origen: samsung, kcalTotales: 335)],
      const [],
      totales: [RegistroCalorias(inicio: h(8), fin: h(8, 30), origen: samsung, kcal: 335)],
      resumen: [
        RegistroCalorias(inicio: h(8), fin: h(9), origen: samsung, kcal: 320),
        RegistroCalorias(inicio: h(9), fin: h(10), origen: samsung, kcal: 45),
      ],
      reposoPorHora: 70,
      hasta: h(12),
    );
    expect((r.kcal, r.movimiento, r.quemadas), (300, 65, 365));
  });

  test('reposo por hora: Mifflin-St Jeor o, sin datos, el gasto diario', () {
    expect(perfilEjemplo.reposoPorHora, closeTo(perfilEjemplo.metabolismoBasal! / 24, 0.001));
    expect(const Perfil(gastoBase: 2400).reposoPorHora, closeTo(2000 / 24, 0.001));
  });

  group('meta del día', () {
    final hoy = DateTime(2026, 12, 16);

    ProviderContainer contenedor(HealthConnectFalso hc, {bool activo = true}) {
      final repo = PerfilEnMemoria(perfilEjemplo)..healthConnect = activo;
      final c = ProviderContainer(overrides: [
        repositorioPerfilProvider.overrideWithValue(repo),
        repositorioRecetasProvider.overrideWithValue(RecetasDelArchivo()),
        fuenteEntrenamientosProvider.overrideWithValue(hc),
        hoyProvider.overrideWithValue(hoy),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    test('sin activar, vale el gasto extra puesto a mano', () async {
      final hc = HealthConnectFalso(estadoInicial: EstadoHealthConnect.conPermiso);
      final c = contenedor(hc, activo: false);
      final p = await c.read(perfilHoyProvider.future);
      expect(metaDiaria(p!), metaDiaria(perfilEjemplo));
      expect(hc.lecturas, 0);
    });

    test('activado, la meta suma lo entrenado hoy en vez del promedio', () async {
      final hc = HealthConnectFalso(
        estadoInicial: EstadoHealthConnect.conPermiso,
        sesiones: [SesionEjercicio(inicio: h(18), fin: h(19), origen: hevy, kcalTotales: 400)],
      );
      final c = contenedor(hc);
      final p = (await c.read(perfilHoyProvider.future))!;
      final esperado = 400 - perfilEjemplo.reposoPorHora;
      expect(p.gastoExtra, closeTo(esperado, 0.01));
      expect(metaDiaria(p), closeTo((perfilEjemplo.gastoBase + esperado) * perfilEjemplo.objetivo.factor, 0.01));
      // Para vos usa la misma meta.
      final r = await c.read(paraVosProvider.future);
      expect(r, isNotNull);
    });

    test('activado pero sin permiso: vuelve al gasto extra a mano', () async {
      final hc = HealthConnectFalso(estadoInicial: EstadoHealthConnect.sinPermiso);
      final c = contenedor(hc);
      final p = await c.read(perfilHoyProvider.future);
      expect(p!.gastoExtra, perfilEjemplo.gastoExtra);
    });

    test('entrenar después del desayuno agranda las comidas que faltan, no lo ya comido', () async {
      final hc = HealthConnectFalso(estadoInicial: EstadoHealthConnect.conPermiso);
      final c = contenedor(hc);
      // Mantiene vivos los providers, como la app abierta.
      c.listen(paraVosProvider, (_, _) {});
      c.listen(analisisDiarioProvider(claveFecha(hoy)), (_, _) {});
      final antes = (await c.read(paraVosProvider.future))!;
      final desayuno = antes.recetas.firstWhere((a) => a.receta.tipoComida == TipoComida.desayuno);
      final almuerzoAntes = antes.recetas.firstWhere((a) => a.receta.tipoComida == TipoComida.almuerzo);

      await c.read(diarioProvider.notifier).agregar(claveFecha(hoy), EntradaReceta(recetaId: desayuno.receta.id));
      final anotada = c.read(diarioProvider).value![claveFecha(hoy)]!.single as EntradaReceta;
      expect(anotada.metaKcal, desayuno.meta);
      double kcalComidas() => [
            for (final x in c.read(consumosDelDiarioProvider(claveFecha(hoy))).value!) ...x,
          ].fold<double>(0, (s, x) => s + x.alimento.kcalPor100 * x.cantidad / 100);
      await c.read(consumosDelDiarioProvider(claveFecha(hoy)).future);
      final comidoAntes = kcalComidas();

      // Llega un entrenamiento de Hevy y se vuelve a leer Health Connect.
      hc.sesiones = [SesionEjercicio(inicio: h(10), fin: h(11), origen: hevy, kcalTotales: 500)];
      c.invalidate(entrenamientosProvider);
      final despues = (await c.read(paraVosProvider.future))!;
      final almuerzo = despues.recetas.firstWhere((a) => a.receta.id == almuerzoAntes.receta.id);
      expect(almuerzo.meta, greaterThan(almuerzoAntes.meta + 50));
      expect(almuerzo.metaProteina, isNotNull);

      // El desayuno ya comido no cambia; Mi día compara con la meta nueva.
      await c.read(consumosDelDiarioProvider(claveFecha(hoy)).future);
      expect(kcalComidas(), closeTo(comidoAntes, 0.01));
      final analisis = (await c.read(analisisDiarioProvider(claveFecha(hoy)).future))!;
      final energia = analisis.firstWhere((r) => r.nutriente.clave == 'energia');
      final perfilHoy = (await c.read(perfilHoyProvider.future))!;
      expect(perfilHoy.gastoExtra, greaterThan(0));
      expect(energia.total, closeTo(comidoAntes, 0.5));
    });

    test('un día sin entrenar, la meta es solo el gasto diario', () async {
      final hc = HealthConnectFalso(estadoInicial: EstadoHealthConnect.conPermiso);
      final c = contenedor(hc);
      final p = await c.read(perfilDelDiaProvider(claveFecha(hoy)).future);
      expect(p!.gastoExtra, 0);
    });
  });

  testWidgets('las kcal nuevas de Health Connect aparecen solas en Para vos', (t) async {
    final dia = DateTime.now();
    RegistroCalorias camine(double kcal) => RegistroCalorias(
        inicio: DateTime(dia.year, dia.month, dia.day),
        fin: DateTime(dia.year, dia.month, dia.day, 0, 1),
        origen: samsung,
        kcal: kcal);
    final hc = HealthConnectFalso(estadoInicial: EstadoHealthConnect.conPermiso)..activas = [camine(100)];
    await t.pumpWidget(ProviderScope(
      overrides: datosDePrueba(perfilEjemplo, null, null, null, hc),
      child: const RecetasApp(),
    ));
    await t.pumpAndSettle();
    expect(find.text('100 kcal quemadas'), findsOneWidget);
    hc.activas = [camine(112)];
    await t.pump(RefrescarAlVolver.cadaCuantoHoy);
    await t.pumpAndSettle();
    expect(find.text('112 kcal quemadas'), findsOneWidget);
    // Sin nada nuevo, pregunta una vez y no rehace la meta.
    final lecturas = hc.lecturas;
    await t.pump(RefrescarAlVolver.cadaCuantoHoy);
    await t.pumpAndSettle();
    expect(hc.lecturas, lecturas + 1);
  });

  testWidgets('Samsung Health directo: explica el error y, con permiso, trae las kcal', (t) async {
    final dia = DateTime.now();
    final samsungHealth = SamsungFalso(error: const ErrorSamsung('2003', 'ERR_ACCESS_CONTROL'), horas: [
      RegistroCalorias(
          inicio: DateTime(dia.year, dia.month, dia.day),
          fin: DateTime(dia.year, dia.month, dia.day, 0, 1),
          origen: samsung,
          kcal: 212),
    ]);
    await t.pumpWidget(ProviderScope(
      overrides: datosDePrueba(perfilEjemplo, null, null, null,
          HealthConnectFalso(estadoInicial: EstadoHealthConnect.conPermiso), null, null, null, samsungHealth),
      child: const RecetasApp(),
    ));
    await t.pumpAndSettle();
    await t.tap(find.text('0 kcal quemadas'));
    await t.pumpAndSettle();
    await t.tap(find.text('Leer directo de Samsung Health'));
    await t.pumpAndSettle();
    expect(find.textContaining('2003'), findsOneWidget);
    await t.tap(find.text('Entendido').last);
    await t.pumpAndSettle();
    samsungHealth.error = null;
    await t.tap(find.text('Leer directo de Samsung Health'));
    await t.pumpAndSettle();
    expect(find.text('212 kcal quemadas'), findsOneWidget);
  });
}
