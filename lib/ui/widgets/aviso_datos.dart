import 'package:material_ui/material_ui.dart';

/// Un aviso que hay que leer antes de seguir, sobre fondo de color.
class AvisoDatos extends StatelessWidget {
  const AvisoDatos(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(color: colores.secondaryContainer, borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 20, color: colores.onSecondaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  texto,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colores.onSecondaryContainer),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
