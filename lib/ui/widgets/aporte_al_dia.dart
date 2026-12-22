import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/analisis_dia.dart';
import '../../logic/sugerencias.dart';
import '../../logic/texto.dart';
import '../../models/alimento.dart';
import '../tema/colores_nutrientes.dart';
import '../tema/tema.dart';

/// Antes de anotar un alimento: cuánto da del nutriente [r] esa cantidad y
/// en cuánto queda el día.
class AporteAlDia extends StatelessWidget {
  const AporteAlDia({super.key, required this.r, required this.alimento, required this.cantidad});

  /// Lo que ya se comió en el día.
  final ResultadoNutriente r;
  final Alimento alimento;

  /// En g o ml. 0 si todavía no se escribió una cantidad.
  final double cantidad;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final n = r.nutriente;
    // "proteína", pero "B12 (cobalamina)" queda como está.
    final nombre = RegExp(r'^.[A-Z0-9]').hasMatch(n.nombre) ? n.nombre : n.nombre[0].toLowerCase() + n.nombre.substring(1);
    final por100 = nutrienteCada100(alimento, n);
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant, fontFeatures: cifras);
    if (por100 == null) {
      return Text('No tenemos el dato de $nombre de este alimento.'.tr, style: secundario);
    }

    final aporte = por100 * cantidad / 100;
    final total = r.total + aporte;
    final meta = r.meta.valor;
    final conMeta = meta != null && meta > 0;
    int porciento(double v) => (v / meta! * 100).round();
    final pasa = r.meta.maximo != null && total > r.meta.maximo!;
    final color = pasa ? esquema.error : colorDeNutriente(n, tema.brightness);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Aporta ${cifraNutriente(aporte)} ${n.unidad} de $nombre'.tr,
          style: tema.textTheme.titleMedium?.copyWith(fontFeatures: cifras),
        ),
        if (conMeta) ...[
          Text('${porciento(aporte)} % de lo que necesitás en el día'.tr, style: secundario),
          const SizedBox(height: 12),
          _Barra(antes: r.total / meta, despues: total / meta, color: color),
          const SizedBox(height: 8),
          Text(
            'Pasás de ${porciento(r.total)} % a ${porciento(total)} %'.tr,
            style: tema.textTheme.titleMedium?.copyWith(color: color, fontFeatures: cifras),
          ),
          Text('${cifraNutriente(total)} de ${cifraNutriente(meta)} ${n.unidad}'.tr, style: secundario),
        ] else
          Text('Quedás en ${cifraNutriente(total)} ${n.unidad} en el día'.tr, style: secundario),
        if (pasa)
          Text(
            'Pasa el máximo tolerable (${cifraNutriente(r.meta.maximo!)} ${n.unidad}).'.tr,
            style: tema.textTheme.bodyMedium?.copyWith(color: esquema.error),
          ),
      ],
    );
  }
}

/// Lo que ya hay, más claro, y lo que se suma, pleno.
class _Barra extends StatelessWidget {
  const _Barra({required this.antes, required this.despues, required this.color});

  final double antes;
  final double despues;
  final Color color;

  @override
  Widget build(BuildContext context) {
    Widget tramo(double hasta, Color c) => FractionallySizedBox(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: hasta.clamp(0.0, 1.0),
          child: ColoredBox(color: c),
        );
    final fondo = Theme.of(context).colorScheme.surfaceContainerHighest;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: SizedBox(
          height: 10,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: fondo),
              tramo(despues, color),
              tramo(antes, Color.lerp(fondo, color, 0.45)!),
            ],
          ),
        ),
      ),
    );
  }
}
