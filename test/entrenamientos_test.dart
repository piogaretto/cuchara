import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/health_connect.dart';
import 'package:recetas/logic/calculo_calorico.dart';
import 'package:recetas/logic/entrenamientos.dart';
import 'package:recetas/models/dia.dart';
import 'package:recetas/models/diario.dart';
import 'package:recetas/models/receta.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/state/entrenamientos.dart';
import 'package:recetas/state/providers.dart';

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
}
