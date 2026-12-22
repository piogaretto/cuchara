import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/apps_telefono.dart';

/// El icono de otra app: el de verdad si está en el teléfono; si no, una
/// versión simple que viene con Cuchara (`assets/apps`).
class IconoApp extends ConsumerWidget {
  const IconoApp(this.paquete, {super.key});

  final String paquete;

  static const _lado = 40.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final esquema = Theme.of(context).colorScheme;
    final real = ref.watch(iconoAppProvider(paquete)).value;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox.square(
          dimension: _lado,
          child: real != null
              ? Image.memory(real, fit: BoxFit.cover, gaplessPlayback: true)
              : paquete == paqueteHealthConnect
                  ? ColoredBox(
                      color: esquema.primary,
                      child: Icon(Icons.favorite, color: esquema.onPrimary, size: 24),
                    )
                  : Image.asset('assets/apps/$paquete.png', fit: BoxFit.cover),
        ),
      ),
    );
  }
}
