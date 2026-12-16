import 'package:material_ui/material_ui.dart';

import '../../logic/logros.dart';
import 'animaciones.dart';

/// La medalla de un logro: yema sobre cobalto si se consiguió; gris y con
/// candado si todavía no.
class Insignia extends StatelessWidget {
  const Insignia({super.key, required this.logro, required this.lograda, this.tamano = 52});

  final Logro logro;
  final bool lograda;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: tamano,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: duracion(context, 300),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: lograda ? esquema.secondaryContainer : esquema.surfaceContainerHighest,
              border: Border.all(
                color: lograda ? esquema.primary : esquema.outlineVariant,
                width: lograda ? 3 : 1.5,
              ),
            ),
            child: Center(
              child: Icon(
                logro.icono,
                size: tamano * 0.46,
                color: lograda ? esquema.onSecondaryContainer : esquema.outline,
              ),
            ),
          ),
          if (!lograda)
            Positioned(
              right: -2,
              bottom: -2,
              child: CircleAvatar(
                radius: tamano * 0.18,
                backgroundColor: esquema.surface,
                child: Icon(Icons.lock, size: tamano * 0.2, color: esquema.outline),
              ),
            ),
        ],
      ),
    );
  }
}
