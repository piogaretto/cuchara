import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import 'hoja.dart';

/// La barra fija de abajo cuando se mira algo para sumarlo a un día: el
/// botón "Agregar al día" y, si hace falta, un campo al lado ([campo]).
/// Queda por encima del teclado.
class BarraAgregar extends StatelessWidget {
  const BarraAgregar({super.key, required this.alAgregar, this.campo, this.arriba});

  /// null: deshabilitado.
  final VoidCallback? alAgregar;
  final Widget? campo;

  /// Una fila encima, de lado a lado.
  final Widget? arriba;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: BordeInferiorSeguro(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ?arriba,
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: Row(
                  children: [
                    if (campo case final c?) ...[SizedBox(width: 132, child: c), const SizedBox(width: 12)],
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: alAgregar,
                        icon: const Icon(Icons.add),
                        label: Text('Agregar al día'.tr),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
