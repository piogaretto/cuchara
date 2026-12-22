import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/presupuesto.dart';
import '../../state/podometro.dart';
import '../tema/tema.dart';
import 'comunes.dart';
import 'hoja.dart';

String _textoPasos(int n) => n == 1 ? '1 paso'.tr : '${conMiles(n)} pasos'.tr;

Future<void> _activar(BuildContext context, WidgetRef ref) async {
  final ok = await ref.read(podometroProvider.notifier).activar();
  if (ok || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text('Sin permiso no podemos contar tus pasos. Podés darlo en los ajustes del teléfono: '
        'Aplicaciones → Cuchara → Permisos → Actividad física.'.tr),
  ));
}

/// Los pasos de hoy en Para vos: cambian mientras se camina. Sin activar,
/// ofrece contarlos. No aparece si el teléfono no tiene sensor de pasos.
class ChipPasos extends ConsumerWidget {
  const ChipPasos({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(podometroProvider).value;
    if (e == null || !e.disponible) return const SizedBox.shrink();
    return ActionChip(
      tooltip: 'Pasos de hoy'.tr,
      avatar: Icon(
        Icons.directions_walk,
        size: 18,
        color: e.contando ? Theme.of(context).colorScheme.primary : null,
      ),
      label: Text(
        e.contando ? _textoPasos(e.pasos) : 'Contar mis pasos'.tr,
        style: const TextStyle(fontFeatures: cifras),
      ),
      onPressed: e.contando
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
    final pasos = ref.watch(podometroProvider).value?.pasos ?? 0;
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
          const _ComoSeCuentan(),
        ],
      ),
    );
  }
}

class _ComoSeCuentan extends ConsumerWidget {
  const _ComoSeCuentan();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final gris = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    final conHealthConnect = ref.watch(podometroProvider).value?.conHealthConnect ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          conHealthConnect
              ? 'Se cuentan en el momento con el sensor del teléfono. Los del reloj llegan por Health Connect, '
                  'con algo de demora. Si los dos contaron lo mismo, cuenta una vez.'.tr
              : 'Se cuentan en el momento con el sensor del teléfono. Los que diste antes de activarlos '
                  'y los del reloj se leen de Health Connect.'.tr,
          style: gris,
        ),
        if (!conHealthConnect)
          TextButton(
            onPressed: () => ref.read(podometroProvider.notifier).pedirHealthConnect(),
            child: Text('Leer pasos de Health Connect'.tr),
          ),
        const SizedBox(height: 8),
        Text('No cambian tu meta: caminar en el día ya está en tu gasto diario.'.tr, style: gris),
      ],
    );
  }
}

/// Prender o apagar los pasos, en Ajustes.
class BloquePasos extends ConsumerWidget {
  const BloquePasos({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(podometroProvider).value;
    if (e == null || !e.disponible) return const SizedBox.shrink();
    return Bloque(
      titulo: 'Tus pasos'.tr,
      icono: Icons.directions_walk,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Contar mis pasos'.tr),
          subtitle: e.contando ? Text(_textoPasos(e.pasos), style: const TextStyle(fontFeatures: cifras)) : null,
          value: e.contando,
          onChanged: (v) => v ? _activar(context, ref) : ref.read(podometroProvider.notifier).desactivar(),
        ),
        if (e.contando) const _ComoSeCuentan(),
      ],
    );
  }
}
