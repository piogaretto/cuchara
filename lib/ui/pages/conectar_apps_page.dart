import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/apps_telefono.dart';
import '../../data/health_connect.dart';
import '../../l10n/traducir.dart';
import '../../models/diario.dart';
import '../../state/apps_conectadas.dart';
import '../../state/providers.dart';
import '../widgets/comunes.dart';
import '../widgets/hoja.dart';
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
        'Trae entrenamientos y peso. Recibe tus comidas y tu peso.'.tr,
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
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant);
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
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    'Tus apps se hablan por Health Connect, de Google. Activalo una vez en cada app que uses '
                    'y en los interruptores de Cuchara.'.tr,
                    style: secundario,
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => _abrir(context, ref.read(appsTelefonoProvider).abrirHealthConnect),
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: Text('Abrir Health Connect'.tr),
                  ),
                ),
                const SizedBox(height: 8),
                if (tuyas.isNotEmpty) _Titulo('En tu teléfono'.tr),
                for (final a in tuyas) _BloqueApp(app: a, conectadas: conectadas!),
                if (tuyas.isNotEmpty && otras.isNotEmpty) _Titulo('También se pueden conectar'.tr),
                for (final a in otras) _BloqueApp(app: a),
                Bloque(
                  titulo: 'Otras apps'.tr,
                  icono: Icons.apps,
                  children: [
                    Text('En Ajustes del teléfono → Health Connect → Permisos de apps, cada app tiene que '
                        'poder escribir "Ejercicio" y calorías. Cuchara solo necesita leerlos.'.tr),
                  ],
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
      icono: ultimo != null ? Icons.check_circle_outline : Icons.sync_alt,
      bajada: app.que,
      children: [
        if (ultimo != null)
          Text(
            'Ya manda datos. Lo último: ${minusculaFecha(fechaLegible(ultimo, ref.watch(hoyProvider)))}.'.tr,
            style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.primary, fontWeight: FontWeight.w600),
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
