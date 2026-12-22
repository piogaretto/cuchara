import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/health_connect.dart';
import '../../l10n/traducir.dart';
import '../../logic/compartir_salud.dart';
import '../../state/compartir_salud.dart';
import '../../state/entrenamientos.dart';
import '../../logic/texto.dart';
import '../pages/conectar_apps_page.dart';
import 'comunes.dart';

/// Mandar comidas y peso a otras apps, y cómo conectar cada una. No aparece
/// si el teléfono no tiene Health Connect.
class BloqueTusApps extends ConsumerWidget {
  const BloqueTusApps({super.key});

  Future<void> _cambiar(BuildContext context, WidgetRef ref, {bool? comidas, bool? peso}) async {
    final notifier = ref.read(compartirSaludProvider.notifier);
    if (comidas == true || peso == true) {
      final fuente = ref.read(fuenteEntrenamientosProvider);
      final ok = comidas == true
          ? await fuente.permisoEscribirComidas() || await fuente.pedirPermisoEscribirComidas()
          : await fuente.permisoEscribirPeso() || await fuente.pedirPermisoEscribirPeso();
      ref.invalidate(permisosCompartirProvider);
      if (!ok) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Sin permiso no podemos mandar nada. Podés darlo cuando quieras desde Health Connect.'.tr),
        ));
        return;
      }
    }
    final ajuste = await ref.read(compartirSaludProvider.future);
    // RefrescarAlVolver escucha este cambio y manda lo que falte.
    await notifier.poner(ajuste.copiar(comidas: comidas, peso: peso));
  }

  Future<void> _borrar(BuildContext context, WidgetRef ref) async {
    final ok = await ref.read(sincronizadorSaludProvider).dejarDeMandar();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? 'Listo: borramos de Health Connect lo que mandó Cuchara. En Mi día sigue todo.'.tr
          : 'No pudimos borrar todo. Podés hacerlo desde los ajustes de Health Connect.'.tr),
    ));
  }

  /// "12 comidas y 3 pesadas".
  static String _cuanto(Iterable<String> ids) {
    final comidas = ids.where(esIdDeComida).length;
    final pesadas = ids.length - comidas;
    return enumerar([
      if (comidas > 0) comidas == 1 ? '1 comida'.tr : '$comidas comidas'.tr,
      if (pesadas > 0) pesadas == 1 ? '1 pesada'.tr : '$pesadas pesadas'.tr,
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(estadoHealthConnectProvider).value;
    if (estado == null || estado == EstadoHealthConnect.noDisponible) return const SizedBox.shrink();
    final ajuste = ref.watch(compartirSaludProvider).value;
    final permisos = ref.watch(permisosCompartirProvider).value;
    final sePuede = estado != EstadoHealthConnect.hayQueInstalar && ajuste != null && permisos != null;
    return Bloque(
      titulo: 'Tus apps'.tr,
      icono: Icons.sync_alt,
      bajada: 'Lo que anotás en Cuchara también puede aparecer en Samsung Health, Google Health y otras.'.tr,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Mandar mis comidas'.tr),
          subtitle: Text('Lo que anotás en Mi día, con sus nutrientes.'.tr),
          value: sePuede && ajuste.comidas && permisos.comidas,
          onChanged: sePuede ? (v) => _cambiar(context, ref, comidas: v) : null,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Mandar mi peso'.tr),
          subtitle: Text('El que anotás a mano. Strava lo usa para tus calorías.'.tr),
          value: sePuede && ajuste.peso && permisos.peso,
          onChanged: sePuede ? (v) => _cambiar(context, ref, peso: v) : null,
        ),
        if (ajuste != null && ajuste.enviado.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Mandado en los últimos 14 días: ${_cuanto(ajuste.enviado.keys)}.'.tr,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => _borrar(context, ref),
              child: Text('Dejar de mandar y borrar lo mandado'.tr),
            ),
          ),
        ],
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Conectar tus apps'.tr),
          subtitle: Text('Strava, Samsung Health, Garmin, Mi Fitness y más, paso a paso.'.tr),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ConectarAppsPage())),
        ),
      ],
    );
  }
}
