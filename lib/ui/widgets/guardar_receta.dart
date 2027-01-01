import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/logros.dart';
import '../../logic/plan.dart';
import '../../models/dia.dart';
import '../../models/diario.dart';
import '../../models/receta.dart';
import '../../state/providers.dart';
import 'hoja.dart';
import 'porciones.dart';
import 'selector_cantidad.dart';

/// Cuántos días se planifican, con el de hoy.
const diasDelPlan = 7;

/// Pregunta para qué día, en qué comida y cuántas porciones, y la guarda: en
/// Mi día si es para hoy, en Tu semana si es para otro día. Devuelve si se
/// guardó. Si ya está en Mi día, también deja sacarla. Con [mover], esa entrada de hoy pasa a donde se elija.
Future<bool> guardarReceta(
  BuildContext context,
  WidgetRef ref,
  Receta receta, {
  required bool paraVos,
  EntradaReceta? mover,
  Map<String, String>? enCasa,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final dia = ref.read(diaProvider.notifier);
  final plan = ref.read(planProvider.notifier);
  final hoy = ref.read(hoyProvider);
  await Future.wait([ref.read(diaProvider.future), ref.read(planProvider.future)]);
  if (!context.mounted) return false;
  final elegido = await mostrarHoja<(DateTime?, EntradaReceta)>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _Guardar(
      receta: receta,
      inicial: mover ?? EntradaReceta(recetaId: receta.id, paraVos: paraVos, enCasa: paraVos ? enCasa : null),
      moviendo: mover != null,
    ),
  );
  if (elegido == null) return false;
  final (fecha, entrada) = elegido;
  if (fecha == null) {
    final deshacer = await dia.quitarReceta(receta.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('La sacaste de Mi día.'.tr),
        action: SnackBarAction(label: 'Deshacer'.tr, onPressed: deshacer),
        persist: false,
      ));
    return false;
  }
  final clave = claveFecha(fecha);
  final esHoy = fecha == hoy;
  if (mover != null) await dia.quitarEntrada(mover);
  await (esHoy ? dia.agregar(entrada) : plan.agregar(clave, entrada));
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(
        esHoy
            ? 'Guardada en Mi día. Marcala ahí cuando la comas.'.tr
            : 'Guardada para ${diaLegible(fecha, hoy).toLowerCase()}. La ves en Tu semana.'.tr,
      ),
      action: SnackBarAction(
        label: 'Deshacer'.tr,
        onPressed: () async {
          await (esHoy ? dia.quitarEntrada(entrada) : plan.quitarEntrada(clave, entrada));
          if (mover != null) await dia.agregar(mover);
        },
      ),
      persist: false,
    ));
  return true;
}

class _Guardar extends ConsumerStatefulWidget {
  const _Guardar({required this.receta, required this.inicial, required this.moviendo});

  final Receta receta;
  final EntradaReceta inicial;
  final bool moviendo;

  @override
  ConsumerState<_Guardar> createState() => _GuardarState();
}

class _GuardarState extends ConsumerState<_Guardar> {
  late final DateTime _hoy = ref.read(hoyProvider);
  late final List<DateTime> _dias = diasDesde(_hoy, diasDelPlan);

  /// Al principio, el primer día que todavía no la tiene.
  late DateTime _fecha = _dias.firstWhere((d) => !_yaEsta(d), orElse: () => _hoy);
  late EntradaReceta _e = widget.inicial;

  bool get _enMiDia => (ref.read(diaProvider).value ?? const <EntradaDia>[]).any(_esEsta);
  bool _esEsta(EntradaDia e) => e is EntradaReceta && e.recetaId == widget.receta.id;

  /// Los días que ya la tienen, para no repetirla sin querer.
  bool _yaEsta(DateTime d) => d == _hoy
      ? _enMiDia
      : (ref.read(planProvider).value?[claveFecha(d)] ?? const <EntradaDia>[]).any(_esEsta);

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final rinde = widget.receta.rinde.toDouble();
    final propia = lugarDe(widget.receta.tipoComida);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('¿Para cuándo?'.tr, style: tema.textTheme.headlineSmall),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final d in _dias)
                ChoiceChip(
                  key: Key('guardar-${claveFecha(d)}'),
                  avatar: _yaEsta(d) ? const Icon(Icons.bookmark_added, size: 18) : null,
                  tooltip: _yaEsta(d) ? 'Ya la elegiste para ese día'.tr : null,
                  label: Text(diaLegible(d, _hoy)),
                  showCheckmark: false,
                  selected: _fecha == d,
                  onSelected: (_) => setState(() => _fecha = d),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text('¿En qué comida?'.tr, style: tema.textTheme.titleMedium),
          const SizedBox(height: 4),
          ChipsComida(
            elegida: _e.comida ?? propia,
            alElegir: (c) => setState(() => _e = _e.conComida(c == propia ? null : c)),
          ),
          const SizedBox(height: 16),
          ContadorPorciones(
            valor: _e.porciones,
            alCambiar: (n) => setState(() => _e = _e.copyWith(porciones: n)),
          ),
          if (rinde > 1) ...[
            const SizedBox(height: 8),
            Text(
              'La receta rinde ${porcionesLegibles(rinde)}. Si guardás más de una, cuando comas te preguntamos cuántas.'.tr,
              style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(onPressed: () => Navigator.of(context).pop((_fecha, _e)), child: Text('Guardar'.tr)),
          if (_enMiDia && !widget.moviendo)
            TextButton(onPressed: () => Navigator.of(context).pop((null, _e)), child: Text('Sacar de Mi día'.tr)),
        ],
      ),
    );
  }
}
