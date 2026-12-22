import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/presupuesto.dart';
import '../../state/pasos_hoy.dart';
import '../pages/conectar_apps_page.dart';
import '../tema/tema.dart';
import 'comunes.dart';
import 'hoja.dart';

String _textoPasos(int n) => n == 1 ? '1 paso'.tr : '${conMiles(n)} pasos'.tr;

Future<void> _activar(BuildContext context, WidgetRef ref) async {
  final ok = await ref.read(pasosHoyProvider.notifier).activar();
  if (ok || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text('Sin permiso no podemos leer tus pasos. Podés darlo cuando quieras desde Health Connect.'.tr),
  ));
}

/// Los pasos de hoy en Para vos, leídos de Health Connect. Sin activar, ofrece
/// mostrarlos. No aparece si el teléfono no tiene Health Connect.
class ChipPasos extends ConsumerWidget {
  const ChipPasos({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(pasosHoyProvider).value;
    if (e == null || !e.disponible) return const SizedBox.shrink();
    return ActionChip(
      tooltip: 'Pasos de hoy'.tr,
      avatar: Icon(
        Icons.directions_walk,
        size: 18,
        color: e.mostrando ? Theme.of(context).colorScheme.primary : null,
      ),
      label: Text(
        e.mostrando ? _textoPasos(e.pasos ?? 0) : 'Ver mis pasos'.tr,
        style: const TextStyle(fontFeatures: cifras),
      ),
      onPressed: e.mostrando
          ? () => mostrarHoja<void>(
                context: context,
                showDragHandle: true,
                isScrollControlled: true,
                builder: (_) => const _HojaPasos(),
              )
          : () => _activar(context, ref),
    );
  }
}

class _HojaPasos extends ConsumerWidget {
  const _HojaPasos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final pasos = ref.watch(pasosHoyProvider).value?.pasos ?? 0;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Pasos de hoy'.tr, style: tema.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            conMiles(pasos),
            style: tema.textTheme.displayMedium?.copyWith(
              color: tema.colorScheme.primary,
              fontWeight: FontWeight.w700,
              fontFeatures: cifras,
            ),
          ),
          const SizedBox(height: 12),
          const _DeDondeSalen(),
        ],
      ),
    );
  }
}

class _DeDondeSalen extends StatelessWidget {
  const _DeDondeSalen();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final gris = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Los leemos de Health Connect, donde los anotan Samsung Health, tu reloj u otras apps. '
          'Con Cuchara abierta se actualizan solos, apenas esas apps los mandan.'.tr,
          style: gris,
        ),
        const SizedBox(height: 8),
        Text('No cambian tu meta: caminar en el día ya está en tu gasto diario.'.tr, style: gris),
        TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ConectarAppsPage())),
          child: Text('Conectar tus apps'.tr),
        ),
      ],
    );
  }
}

/// Prender o apagar los pasos, en Ajustes.
class BloquePasos extends ConsumerWidget {
  const BloquePasos({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(pasosHoyProvider).value;
    if (e == null || !e.disponible) return const SizedBox.shrink();
    return Bloque(
      titulo: 'Tus pasos'.tr,
      icono: Icons.directions_walk,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Ver mis pasos'.tr),
          subtitle: e.mostrando ? Text(_textoPasos(e.pasos ?? 0), style: const TextStyle(fontFeatures: cifras)) : null,
          value: e.mostrando,
          onChanged: (v) => v ? _activar(context, ref) : ref.read(pasosHoyProvider.notifier).desactivar(),
        ),
        if (e.mostrando) const _DeDondeSalen(),
      ],
    );
  }
}
