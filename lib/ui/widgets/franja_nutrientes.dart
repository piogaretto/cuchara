import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../tema/tema.dart';

/// Las cifras de la porción en una sola franja, de mayor a menor importancia.
/// Con [onTap], al tocarla se abre qué parte de lo que la persona necesita le da.
class FranjaNutrientes extends StatelessWidget {
  const FranjaNutrientes({super.key, required this.valores, required this.animar, this.onTap});

  final List<(String, double, String)> valores;
  final bool animar;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Material(
      color: esquema.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, 16, 8, onTap == null ? 16 : 10),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (etiqueta, valor, unidad) in valores)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Column(
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: CifraAnimada(
                                valor: valor,
                                animar: animar,
                                formato: (v) => '${v.round()}$unidad',
                                estilo: tema.textTheme.titleLarge?.copyWith(fontFeatures: cifras),
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                etiqueta,
                                maxLines: 1,
                                style: tema.textTheme.labelSmall?.copyWith(color: esquema.onSurfaceVariant),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              if (onTap != null) ...[
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Cuánto de tu día cubre'.tr,
                      style: tema.textTheme.labelMedium?.copyWith(color: esquema.primary),
                    ),
                    Icon(Icons.chevron_right, size: 18, color: esquema.primary),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// El único movimiento de la app: al pasar de la receta original a la tuya
/// (o cambiar porciones) las cantidades corren hasta su nuevo valor.
class CifraAnimada extends StatelessWidget {
  const CifraAnimada({super.key, required this.valor, required this.formato, required this.animar, this.estilo});

  final double valor;
  final String Function(double) formato;
  final bool animar;
  final TextStyle? estilo;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: valor),
      duration: animar ? const Duration(milliseconds: 450) : Duration.zero,
      curve: Curves.easeOutExpo,
      builder: (context, v, _) => Text(formato(v), style: estilo),
    );
  }
}
