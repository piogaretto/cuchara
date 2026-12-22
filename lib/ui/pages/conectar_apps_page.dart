import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../widgets/comunes.dart';
import '../widgets/hoja.dart';

/// Una app que se entiende con Cuchara por Health Connect: qué trae o
/// recibe y dónde se activa. Los menús son los de la ayuda de cada app
/// (diciembre de 2026).
class _AppConectable {
  const _AppConectable(this.nombre, this.que, this.pasos);

  final String nombre;
  final String que;
  final String pasos;
}

List<_AppConectable> get _apps => [
      _AppConectable(
        'Samsung Health',
        'Trae entrenamientos y peso. Recibe tus comidas y tu peso.'.tr,
        'En Samsung Health: Ajustes → Health Connect. Permití ejercicio, calorías, peso y nutrición. '
            'Después abrila una vez para que sincronice.'.tr,
      ),
      _AppConectable(
        'Google Health (antes Fitbit)'.tr,
        'Trae entrenamientos y peso. Recibe tus comidas y tu peso.'.tr,
        'En Google Health: Conexiones (arriba a la izquierda) → Apps y servicios → Health Connect.'.tr,
      ),
      _AppConectable(
        'Strava',
        'Trae salidas con GPS y sus calorías. Recibe tu peso.'.tr,
        'En Strava: Tú → engranaje → Administrar apps y dispositivos → Health Connect.'.tr,
      ),
      _AppConectable(
        'Hevy',
        'Trae entrenamientos de gimnasio.'.tr,
        'Perfil → engranaje → Integraciones → Health Connect. Dale permiso para escribir '
            'entrenamientos y "Calorías totales quemadas".'.tr,
      ),
      _AppConectable(
        'Mi Fitness (Xiaomi)',
        'Trae los entrenamientos de tu reloj o pulsera.'.tr,
        'En Mi Fitness: Perfil → Datos de terceros → Health Connect. Antes activá la '
            'sincronización con la nube en Perfil → Ajustes de la app.'.tr,
      ),
      _AppConectable(
        'Garmin Connect',
        'Trae entrenamientos y peso.'.tr,
        'Hace falta Android 14 o más nuevo. Si Garmin Connect no muestra Health Connect en sus '
            'ajustes, actualizala y buscala en los permisos de Health Connect del teléfono.'.tr,
      ),
      _AppConectable(
        'MyFitnessPal',
        'Trae el cardio que anotás ahí.'.tr,
        'En MyFitnessPal: Más → Apps y dispositivos → Health Connect → Conectar.'.tr,
      ),
    ];

/// Cómo conectar cada app popular con Cuchara.
class ConectarAppsPage extends StatelessWidget {
  const ConectarAppsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: Text('Conectar tus apps'.tr)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            sliver: SliverList.list(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
                  child: Text(
                    'Tus apps se hablan por Health Connect, de Google. Activalo una vez en cada app que uses '
                    'y en los interruptores de Cuchara.'.tr,
                    style: secundario,
                  ),
                ),
                for (final a in _apps)
                  Bloque(
                    titulo: a.nombre,
                    icono: Icons.sync_alt,
                    bajada: a.que,
                    children: [Text(a.pasos)],
                  ),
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
