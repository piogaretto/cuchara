import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/apps_telefono.dart';
import '../../data/health_connect.dart';
import '../../l10n/traducir.dart';
import '../../logic/texto.dart';
import '../../models/diario.dart';
import '../../state/apps_conectadas.dart';
import '../../state/entrenamientos.dart';
import '../../state/providers.dart';
import '../widgets/comunes.dart';
import '../widgets/hoja.dart';
import '../widgets/icono_app.dart';
import '../widgets/peso.dart' show minusculaFecha;

/// Una app que se entiende con Cuchara por Health Connect: qué trae o
/// recibe y dónde se activa. Los menús son los de la ayuda de cada app
/// (diciembre de 2026).
class _AppConectable {
  const _AppConectable(this.paquete, this.nombre, this.que, this.pasos);

  final String paquete;
  final String nombre;
  final String que;
  final String pasos;
}

List<_AppConectable> get _apps => [
      _AppConectable(
        'com.sec.android.app.shealth',
        'Samsung Health',
        'Trae entrenamientos y peso. Recibe tus comidas y tu peso.'.tr,
        'En Samsung Health: Ajustes → Health Connect. Permití ejercicio, calorías, peso y nutrición. '
            'Después abrila una vez para que sincronice.'.tr,
      ),
      _AppConectable(
        'com.fitbit.FitbitMobile',
        'Google Health (antes Fitbit)'.tr,
        'Trae las kcal de todo el día, entrenamientos y peso. Recibe tus comidas y tu peso.'.tr,
        'En Google Health: Conexiones (arriba a la izquierda) → Apps y servicios → Health Connect.'.tr,
      ),
      _AppConectable(
        'com.strava',
        'Strava',
        'Trae salidas con GPS y sus calorías. Recibe tu peso.'.tr,
        'En Strava: Tú → engranaje → Administrar apps y dispositivos → Health Connect.'.tr,
      ),
      _AppConectable(
        'com.hevy',
        'Hevy',
        'Trae entrenamientos de gimnasio.'.tr,
        'Perfil → engranaje → Integraciones → Health Connect. Dale permiso para escribir '
            'entrenamientos y "Calorías totales quemadas".'.tr,
      ),
      _AppConectable(
        'com.xiaomi.wearable',
        'Mi Fitness (Xiaomi)',
        'Trae los entrenamientos de tu reloj o pulsera.'.tr,
        'En Mi Fitness: Perfil → Datos de terceros → Health Connect. Antes activá la '
            'sincronización con la nube en Perfil → Ajustes de la app.'.tr,
      ),
      _AppConectable(
        'com.garmin.android.apps.connectmobile',
        'Garmin Connect',
        'Trae entrenamientos y peso.'.tr,
        'Hace falta Android 14 o más nuevo. Si Garmin Connect no muestra Health Connect en sus '
            'ajustes, actualizala y buscala en los permisos de Health Connect del teléfono.'.tr,
      ),
      _AppConectable(
        'com.myfitnesspal.android',
        'MyFitnessPal',
        'Trae el cardio que anotás ahí.'.tr,
        'En MyFitnessPal: Más → Apps y dispositivos → Health Connect → Conectar.'.tr,
      ),
    ];

/// Cómo conectar cada app popular con Cuchara. Primero las que están en el
/// teléfono, con si ya mandan datos.
class ConectarAppsPage extends ConsumerWidget {
  const ConectarAppsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final conectadas = ref.watch(appsConectadasProvider).value;
    bool enElTelefono(_AppConectable a) =>
        conectadas != null &&
        (conectadas.instaladas.contains(a.paquete) || conectadas.ultimo.containsKey(a.paquete));
    final tuyas = _apps.where(enElTelefono).toList();
    final otras = _apps.where((a) => !enElTelefono(a)).toList();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: Text('Conectar tus apps'.tr)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            sliver: SliverList.list(
              children: [
                _BloqueHealthConnect(conectadas: conectadas),
                if (tuyas.isNotEmpty) _Titulo('En tu teléfono'.tr),
                for (final a in tuyas) _BloqueApp(app: a, conectadas: conectadas!),
                if (tuyas.isNotEmpty && otras.isNotEmpty) _Titulo('También se pueden conectar'.tr),
                for (final a in otras) _BloqueApp(app: a),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    'Los iconos son marcas de cada app. Dibujos: Simple Icons (CC0) y Arcticons (CC BY-SA 4.0).'.tr,
                    style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
          const FinSeguro(),
        ],
      ),
    );
  }
}

Future<void> _abrir(BuildContext context, Future<bool> Function() abrir) async {
  final abrio = await abrir();
  if (abrio || !context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text('No la pudimos abrir. Buscala entre tus apps o en los ajustes del teléfono.'.tr)));
}

/// Arriba de todo: la conexión que sirve para todas las apps, estén o no en
/// la lista.
class _BloqueHealthConnect extends ConsumerWidget {
  const _BloqueHealthConnect({this.conectadas});

  final AppsConectadas? conectadas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final hayQueInstalar = ref.watch(estadoHealthConnectProvider).value == EstadoHealthConnect.hayQueInstalar;
    // Las que no tienen su propio bloque abajo.
    final otras = [
      for (final p in conectadas?.ultimo.keys ?? const <String>[])
        if (!paquetesConocidos.contains(p)) nombreApp(p),
    ]..sort();
    return Bloque(
      titulo: 'Health Connect',
      icono: Icons.favorite_outline,
      insignia: const IconoApp(paqueteHealthConnect),
      destacado: true,
      bajada: 'La conexión universal, de Google. Sirve para cualquier app compatible, esté o no en esta lista.'.tr,
      children: [
        Text('En Permisos de apps, activá lo que querés que cada una comparta o reciba: ejercicio, '
            'calorías, peso y nutrición. Después prendé los interruptores en Ajustes de Cuchara.'.tr),
        if (otras.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'También ya mandan datos: ${enumerar(otras)}.'.tr,
            style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.primary, fontWeight: FontWeight.w600),
          ),
        ],
        const SizedBox(height: 12),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: hayQueInstalar
              ? FilledButton.icon(
                  onPressed: () async {
                    await ref.read(fuenteEntrenamientosProvider).instalar();
                    ref.invalidate(estadoHealthConnectProvider);
                  },
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: Text('Instalar Health Connect'.tr),
                )
              : FilledButton.icon(
                  onPressed: () => _abrir(context, ref.read(appsTelefonoProvider).abrirHealthConnect),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: Text('Abrir Health Connect'.tr),
                ),
        ),
      ],
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
        child: Text(texto, style: Theme.of(context).textTheme.titleMedium),
      );
}

class _BloqueApp extends ConsumerWidget {
  const _BloqueApp({required this.app, this.conectadas});

  final _AppConectable app;

  /// null si la app no está en el teléfono.
  final AppsConectadas? conectadas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final c = conectadas;
    final ultimo = c?.ultimo[app.paquete];
    return Bloque(
      titulo: app.nombre,
      icono: Icons.sync_alt,
      insignia: IconoApp(app.paquete),
      bajada: app.que,
      children: [
        if (ultimo != null)
          Row(
            children: [
              Icon(Icons.check_circle_outline, size: 18, color: tema.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Ya manda datos. Lo último: ${minusculaFecha(fechaLegible(ultimo, ref.watch(hoyProvider)))}.'.tr,
                  style:
                      tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.primary, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          )
        else if (c != null && c.sePuedeLeer)
          Text(
            'Todavía no llegó nada de esta app en los últimos 14 días.'.tr,
            style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        if (ultimo != null || (c != null && c.sePuedeLeer)) const SizedBox(height: 8),
        // También si ya manda: puede faltar el permiso para recibir.
        Text(app.pasos),
        if (c != null && c.instaladas.contains(app.paquete)) ...[
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.tonalIcon(
              onPressed: () => _abrir(context, () => ref.read(appsTelefonoProvider).abrir(app.paquete)),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text('Abrir ${nombreApp(app.paquete)}'.tr),
            ),
          ),
        ],
      ],
    );
  }
}
