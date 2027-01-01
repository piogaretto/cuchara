import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/gasto_real.dart';
import '../../logic/peso.dart';
import '../../models/diario.dart';
import '../../state/gasto_real.dart';
import '../../state/peso.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';

/// Cuánto gasta la persona de verdad, o qué falta para saberlo.
class EstadoGasto extends ConsumerWidget {
  const EstadoGasto({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final gasto = ref.watch(gastoRealProvider).value;
    if (gasto == null) return const SizedBox.shrink();
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant, fontFeatures: cifras);
    if (gasto.kcal case final kcal?) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Gastás unas ${(kcal / 10).round() * 10} kcal por día'.tr,
            style: tema.textTheme.titleMedium?.copyWith(fontFeatures: cifras),
          ),
          Text('Según ${gasto.diasCompletos} días anotados y tu peso de estas tres semanas.'.tr, style: secundario),
        ],
      );
    }
    final String texto;
    if (gasto.noCierra) {
      texto = 'Lo que anotaste no alcanza para explicar tu peso: puede que falten comidas. Por ahora miramos solo la balanza.'.tr;
    } else if (gasto.diasCompletos >= diasMinimosGasto && gasto.pesadas >= pesadasMinimasRitmo) {
      texto = 'Falta poco para saber cuánto gastás de verdad: hacen falta dos semanas entre tu primera pesada y la última.'.tr;
    } else {
      texto = 'Para saber cuánto gastás de verdad, en tres semanas: ${gasto.diasCompletos} de $diasMinimosGasto días con todo '
              'anotado y ${gasto.pesadas} de $pesadasMinimasRitmo pesadas.'
          .tr;
    }
    return Text(texto, style: secundario);
  }
}

/// "¿Anotaste todo?", si el día [fecha] parece a medio anotar y la persona
/// se pesa (sin pesadas no hay nada que calcular).
class PreguntaDia extends ConsumerWidget {
  const PreguntaDia(this.fecha, {super.key, this.padding = EdgeInsets.zero});

  final DateTime fecha;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gasto = ref.watch(gastoRealProvider).value;
    if (gasto == null || gasto.pesadas == 0 || !gasto.dudosos.contains(fecha)) return const SizedBox.shrink();
    final tema = Theme.of(context);
    final clave = claveFecha(fecha);
    final kcal = kcalAnotadas(ref.watch(diarioProvider).value?[clave] ?? const []) ?? 0;
    final dia = fechaLegible(fecha, ref.watch(hoyProvider));
    void responder(bool todo) => ref.read(diasCompletosProvider.notifier).responder(clave, todo);
    return Padding(
      padding: padding,
      child: Material(
        color: tema.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('¿Anotaste todo?'.tr, style: tema.textTheme.titleMedium),
              Text(
                '$dia: ${kcal.round()} kcal. Si faltó algo, ese día no cuenta para calcular tu gasto.'.tr,
                style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant, fontFeatures: cifras),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  children: [
                    TextButton(onPressed: () => responder(false), child: Text('Faltó algo'.tr)),
                    TextButton(onPressed: () => responder(true), child: Text('Sí, todo'.tr)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// La meta cambió sola por el peso: se avisa hasta que la persona lo cierra.
class AvisoMetaNueva extends ConsumerWidget {
  const AvisoMetaNueva({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ajuste = ref.watch(ajustePesoProvider).value;
    final cambio = ajuste?.aviso.round() ?? 0;
    if (ajuste == null || cambio == 0) return const SizedBox.shrink();
    final tema = Theme.of(context);
    final color = tema.colorScheme.onSecondaryContainer;
    final kcal = ref.watch(gastoRealProvider).value?.kcal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Material(
        color: tema.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                cambio > 0 ? 'Subimos tu meta $cambio kcal por día'.tr : 'Bajamos tu meta ${-cambio} kcal por día'.tr,
                style: tema.textTheme.titleMedium?.copyWith(color: color, fontFeatures: cifras),
              ),
              const SizedBox(height: 4),
              Text(
                kcal == null
                    ? 'Es por cómo viene tu peso. Podés apagar el ajuste en Perfil, en Tu peso.'.tr
                    : 'Por lo que anotaste y tu peso, gastás unas ${(kcal / 10).round() * 10} kcal por día. Podés apagar el ajuste en Perfil, en Tu peso.'.tr,
                style: tema.textTheme.bodyMedium?.copyWith(color: color, fontFeatures: cifras),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => ref.read(ajustePesoProvider.notifier).poner(ajuste.copiar(aviso: 0)),
                  child: Text('Entendido'.tr),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
