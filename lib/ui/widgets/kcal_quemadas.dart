import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/health_connect.dart';
import '../../l10n/traducir.dart';
import '../../models/diario.dart';
import '../../state/entrenamientos.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import 'health_connect.dart';
import 'hoja.dart';

/// Las kcal quemadas hoy según las otras apps, en Para vos. Sin activar,
/// ofrece traerlas. No aparece si el teléfono no tiene Health Connect.
class ChipKcalQuemadas extends ConsumerWidget {
  const ChipKcalQuemadas({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(estadoHealthConnectProvider).value;
    if (estado != EstadoHealthConnect.conPermiso && estado != EstadoHealthConnect.sinPermiso) {
      return const SizedBox.shrink();
    }
    final hoy = ref.watch(entrenamientosProvider(claveFecha(ref.watch(hoyProvider)))).value;
    return ActionChip(
      tooltip: 'Kcal quemadas hoy'.tr,
      avatar: Icon(Icons.directions_run, size: 18, color: hoy == null ? null : Theme.of(context).colorScheme.primary),
      label: Text(
        hoy == null ? 'Traer mis kcal quemadas'.tr : '${hoy.quemadas.round()} kcal quemadas'.tr,
        style: const TextStyle(fontFeatures: cifras),
      ),
      onPressed: hoy == null
          ? () => SeccionHealthConnect.activar(context, ref, true)
          : () => mostrarHoja<void>(
                context: context,
                showDragHandle: true,
                isScrollControlled: true,
                builder: (context) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Kcal quemadas hoy'.tr, style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      const KcalDeHoy(),
                    ],
                  ),
                ),
              ),
    );
  }
}
