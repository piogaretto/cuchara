import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/presupuesto.dart';
import '../../models/alimento.dart';
import '../../models/pais.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import '../../l10n/traducir.dart';

String porUnidad(Alimento a) => a.unidad == 'ml' ? 'litro'.tr : 'kilo'.tr;

/// Precio de un alimento, con la opción de poner el que paga la persona.
///
/// Los precios vienen cargados (súper de Montevideo); acá se cambia solo el
/// que en su zona es distinto, y se puede volver al de referencia.
class PrecioDelAlimento extends ConsumerWidget {
  const PrecioDelAlimento({super.key, required this.alimentoId});

  final String alimentoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final actual = ref.watch(catalogoProvider).value?.buscar(alimentoId);
    final referencia = ref.watch(catalogoBaseProvider).value?.buscar(alimentoId);
    final mio = ref.watch(misPreciosProvider).value?[alimentoId];
    if (actual == null || referencia == null) return const SizedBox.shrink();
    final estilo = tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant, fontFeatures: cifras);

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (mio != null) ...[
                Text('Tu precio: ${pesos(mio)} el ${porUnidad(actual)}'.tr, style: tema.textTheme.bodyMedium),
                if (referencia.precioPorKg != null)
                  Text('Referencia: ${pesos(referencia.precioPorKg!)} (${referencia.fuentePrecio})'.tr, style: estilo),
              ] else if (referencia.precioPorKg case final precio? when precio > 0)
                Text(
                  'Unos ${pesos(precio)} el ${porUnidad(actual)}'
                  '${referencia.fuentePrecio == null ? '' : ' (${referencia.fuentePrecio})'}'.tr,
                  style: estilo,
                ),
            ],
          ),
        ),
        TextButton(
          onPressed: () => editarMiPrecio(context, ref, actual, mio),
          child: Text(mio == null ? 'Lo pago distinto'.tr : 'Cambiar'.tr),
        ),
      ],
    );
  }
}

/// Pide lo que paga la persona: el precio de lo que compra y cuánto trae
/// (así no hace la cuenta del kilo).
Future<void> editarMiPrecio(BuildContext context, WidgetRef ref, Alimento alimento, double? mio) {
  return showDialog<void>(
    context: context,
    builder: (_) => _DialogoMiPrecio(alimento: alimento, mio: mio),
  );
}

class _DialogoMiPrecio extends ConsumerStatefulWidget {
  const _DialogoMiPrecio({required this.alimento, required this.mio});

  final Alimento alimento;
  final double? mio;

  @override
  ConsumerState<_DialogoMiPrecio> createState() => _DialogoMiPrecioState();
}

class _DialogoMiPrecioState extends ConsumerState<_DialogoMiPrecio> {
  late final _precio = TextEditingController(text: widget.mio == null ? '' : precioEditable(widget.mio!));
  late final _cantidad = TextEditingController(text: '1000');

  double? get _porKg {
    final p = leerMonto(_precio.text);
    final c = leerMonto(_cantidad.text);
    if (p == null || c == null || p <= 0 || c <= 0) return null;
    return p * 1000 / c;
  }

  @override
  void dispose() {
    _precio.dispose();
    _cantidad.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.alimento.unidad;
    final porKg = _porKg;
    final numeros = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];
    return AlertDialog(
      title: Text(widget.alimento.nombre),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('¿Cuánto lo pagás donde comprás?'.tr),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('mi-precio'),
                  controller: _precio,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: numeros,
                  decoration: InputDecoration(
                    prefixText: paisActual.simboloDespues ? null : '${paisActual.simbolo} ',
                    suffixText: paisActual.simboloDespues ? paisActual.simbolo : null,
                    labelText: 'Pagás'.tr,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  key: const Key('mi-cantidad'),
                  controller: _cantidad,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: numeros,
                  decoration: InputDecoration(suffixText: u, labelText: 'Por'.tr),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            porKg == null
                ? 'Poné el precio y cuánto trae el paquete.'.tr
                : 'Sale ${pesos(porKg)} el ${porUnidad(widget.alimento)}.'.tr,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontFeatures: cifras),
          ),
        ],
      ),
      actions: [
        if (widget.mio != null)
          TextButton(
            onPressed: () async {
              await ref.read(misPreciosProvider.notifier).quitar(widget.alimento.id);
              if (context.mounted) Navigator.of(context).pop();
            },
            child: Text('Usar el de referencia'.tr),
          ),
        FilledButton(
          onPressed: porKg == null
              ? null
              : () async {
                  await ref.read(misPreciosProvider.notifier).poner(widget.alimento.id, porKg);
                  if (context.mounted) Navigator.of(context).pop();
                },
          child: Text('Guardar'.tr),
        ),
      ],
    );
  }
}
