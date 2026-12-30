import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/texto.dart';
import '../tema/tema.dart';
import 'hoja.dart';

/// "Porciones  − 1,5 +", de a media porción.
class ContadorPorciones extends StatelessWidget {
  const ContadorPorciones({super.key, required this.valor, required this.alCambiar, this.maximo = 12});

  final double valor;
  final ValueChanged<double> alCambiar;
  final double maximo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text('Porciones'.tr, style: tema.textTheme.titleMedium)),
        IconButton.outlined(
          tooltip: 'Media porción menos'.tr,
          onPressed: valor > 0.5 ? () => alCambiar(valor - 0.5) : null,
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 56,
          child: Text(
            cantidadLegible(valor),
            textAlign: TextAlign.center,
            style: tema.textTheme.titleMedium?.copyWith(fontFeatures: cifras),
          ),
        ),
        IconButton.outlined(
          tooltip: 'Media porción más'.tr,
          onPressed: valor < maximo ? () => alCambiar((valor + 0.5).clamp(0.5, maximo)) : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

/// Pregunta cuántas porciones. null si se cerró sin elegir.
Future<double?> pedirPorciones(
  BuildContext context, {
  required String titulo,
  required String boton,
  double inicial = 1,
  double maximo = 12,

  /// Lo que se explica abajo, según lo elegido.
  required String Function(double) detalle,
}) =>
    mostrarHoja<double>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (hoja) {
        var n = inicial;
        return StatefulBuilder(
          builder: (context, poner) {
            final tema = Theme.of(context);
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(titulo, style: tema.textTheme.headlineSmall),
                  const SizedBox(height: 16),
                  ContadorPorciones(valor: n, maximo: maximo, alCambiar: (v) => poner(() => n = v)),
                  const SizedBox(height: 12),
                  Text(
                    detalle(n),
                    style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(onPressed: () => Navigator.of(hoja).pop(n), child: Text(boton)),
                ],
              ),
            );
          },
        );
      },
    );

/// "1 porción", "2,5 porciones".
String porcionesLegibles(double n) => '${cantidadLegible(n)} ${n == 1 ? 'porción'.tr : 'porciones'.tr}';
