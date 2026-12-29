import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/presupuesto.dart';
import '../../models/pais.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import 'hoja.dart';
import '../../l10n/traducir.dart';


/// Hoja para cambiar el presupuesto sin salir de Para vos. Cada toque se
/// guarda al momento, así la lista de atrás se actualiza mientras se elige.
Future<void> mostrarHojaPresupuesto(BuildContext context) => mostrarHoja<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _HojaPresupuesto(),
    );

class _HojaPresupuesto extends ConsumerStatefulWidget {
  const _HojaPresupuesto();

  @override
  ConsumerState<_HojaPresupuesto> createState() => _HojaPresupuestoState();
}

class _HojaPresupuestoState extends ConsumerState<_HojaPresupuesto> {
  final _otro = TextEditingController();

  @override
  void dispose() {
    _otro.dispose();
    super.dispose();
  }

  Future<void> _poner(double? mensual) async {
    final perfil = ref.read(perfilProvider).value;
    if (perfil == null) return;
    await ref.read(perfilProvider.notifier).guardar(perfil.conPresupuesto(mensual));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final actual = ref.watch(perfilProvider).value?.presupuestoMensual;
    final diario = presupuestoDiario(ref.watch(perfilProvider).value);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('¿Cuánto querés gastar en comida por mes?'.tr, style: tema.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            diario == null
                ? 'Sin límite: las recetas quedan como son.'.tr
                : 'Unos ${pesos(diario)} por día. Lo que se pasa lo cambiamos por algo más barato.'.tr,
            style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant, fontFeatures: cifras),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text('Sin límite'.tr),
                selected: actual == null,
                onSelected: (_) => _poner(null),
              ),
              for (final m in paisActual.montosSugeridos)
                ChoiceChip(
                  label: Text(pesos(m), style: const TextStyle(fontFeatures: cifras)),
                  selected: actual == m,
                  onSelected: (_) => _poner(m),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _otro,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'Otro monto'.tr,
              prefixText: paisActual.simboloDespues ? null : '${paisActual.simbolo} ',
              suffixText: paisActual.simboloDespues ? paisActual.simbolo : null,
              helperText: 'Entre ${pesos(paisActual.presupuestoMinimo)} y ${pesos(paisActual.presupuestoMaximo)}.'.tr,
              suffixIcon: IconButton(
                tooltip: 'Usar este monto'.tr,
                icon: const Icon(Icons.check),
                onPressed: _usarOtro,
              ),
            ),
            onSubmitted: (_) => _usarOtro(),
          ),
        ],
      ),
    );
  }

  void _usarOtro() {
    final v = double.tryParse(_otro.text);
    if (v == null || v < paisActual.presupuestoMinimo || v > paisActual.presupuestoMaximo) return;
    _poner(v);
    FocusScope.of(context).unfocus();
  }
}
