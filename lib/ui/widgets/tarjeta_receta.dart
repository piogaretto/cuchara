import 'package:material_ui/material_ui.dart';

import '../../models/receta.dart';

class TarjetaReceta extends StatelessWidget {
  const TarjetaReceta({
    super.key,
    required this.receta,
    required this.kcal,
    this.detalle,
    required this.onTap,
  });

  final Receta receta;
  final double kcal;
  final String? detalle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Chip(
                    label: Text(receta.tipoComida.etiqueta),
                    visualDensity: VisualDensity.compact,
                  ),
                  const Spacer(),
                  Text('${kcal.round()} kcal', style: tema.textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: 8),
              Text(receta.titulo, style: tema.textTheme.titleLarge),
              if (receta.descripcion.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(receta.descripcion, style: tema.textTheme.bodyMedium),
              ],
              if (detalle != null) ...[
                const SizedBox(height: 8),
                Text(detalle!,
                    style: tema.textTheme.bodySmall
                        ?.copyWith(color: tema.colorScheme.primary)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
