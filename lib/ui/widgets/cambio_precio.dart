import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/personalizador.dart';
import '../../logic/texto.dart';
import '../../models/dia.dart';
import '../../state/providers.dart';

/// "Con carne picada en vez de pechuga de pollo", si el presupuesto o lo que
/// hay en casa cambió algo: el nombre de la receta sigue diciendo lo original. null si no.
String? textoCambioPorPrecio(Iterable<CambioPorPreferencia>? cambios) {
  final porPrecio = [for (final c in cambios ?? const <CambioPorPreferencia>[]) if ((c.porPrecio || c.enCasa) && !c.quitado) c];
  if (porPrecio.isEmpty) return null;
  final nuevos = enumerar([for (final c in porPrecio) minuscula(c.nuevo!.nombre)]);
  final originales = enumerar([for (final c in porPrecio) minuscula(c.original.nombre)]);
  return 'Con $nuevos en vez de $originales'.tr;
}

/// Esa aclaración debajo de una receta ya elegida. No ocupa lugar si va
/// como dice el nombre.
class AvisoCambioPrecio extends ConsumerWidget {
  const AvisoCambioPrecio(this.entrada, {super.key, this.fecha, this.guardada = false});

  final EntradaDia entrada;

  /// El día del diario. null: un día cualquiera de los que vienen.
  final String? fecha;

  /// Si es de las guardadas de hoy: va con las metas de lo que falta del día.
  final bool guardada;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = entrada;
    if (e is! EntradaReceta || !e.paraVos) return const SizedBox.shrink();
    final texto = textoCambioPorPrecio(ref
        .watch(cambiosDeRecetaProvider((
          recetaId: e.recetaId,
          comida: e.comida,
          metaKcal: e.metaKcal,
          metaProteina: e.metaProteina,
          enCasa: e.enCasa,
          fecha: fecha,
          guardada: guardada,
        )))
        .value);
    if (texto == null) return const SizedBox.shrink();
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(texto, style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.primary)),
    );
  }
}
