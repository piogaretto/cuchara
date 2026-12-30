import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/frecuentes.dart';
import '../../logic/logros.dart';
import '../../logic/medidas.dart';
import '../../models/dia.dart';
import '../../models/diario.dart';
import '../../models/receta.dart';
import '../../state/comunidad.dart';
import '../../state/juego.dart';
import '../../state/providers.dart';
import '../pages/mi_dia_page.dart';
import 'hoja.dart';
import 'porciones.dart';

/// Anota hoy lo mismo que otro día ([entradas]). Vienen tildadas las comidas
/// que ya pasaron y todavía no se anotaron; el resto se tilda a mano.
Future<void> repetirDia(BuildContext context, WidgetRef ref, List<EntradaDia> entradas) async {
  final messenger = ScaffoldMessenger.of(context);
  final diario = ref.read(diarioProvider.notifier);
  final hoy = claveFecha(ref.read(hoyProvider));
  final elegidas = await mostrarHoja<List<EntradaDia>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _Repetir(entradas),
  );
  if (elegidas == null || elegidas.isEmpty) return;
  HapticFeedback.lightImpact();
  final deshacer = await diario.agregarVarias(hoy, [
    for (final e in elegidas)
      // Sin las metas de ayer: se ajusta a las de hoy.
      e is EntradaReceta ? EntradaReceta(recetaId: e.recetaId, porciones: e.porciones, paraVos: e.paraVos) : e,
  ]);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(elegidas.length == 1 ? 'Anotaste 1 cosa de ayer.'.tr : 'Anotaste ${elegidas.length} cosas de ayer.'.tr),
      action: SnackBarAction(label: 'Deshacer'.tr, onPressed: deshacer),
      persist: false,
    ));
}

class _Repetir extends ConsumerStatefulWidget {
  const _Repetir(this.entradas);

  final List<EntradaDia> entradas;

  @override
  ConsumerState<_Repetir> createState() => _RepetirState();
}

class _RepetirState extends ConsumerState<_Repetir> {
  late final _recetas = {
    for (final r in ref.read(recetasDisponiblesProvider).value ?? const <Receta>[]) r.id: r,
  };
  late final Set<int> _elegidas = _primeras();

  TipoComida? _comida(EntradaDia e) => switch (e) {
        EntradaReceta(:final recetaId) => _recetas[recetaId]?.tipoComida,
        EntradaAlimento(:final comida) => comida,
      };

  Set<int> _primeras() {
    final hechas = ref.read(lugaresHechosHoyProvider).value ?? const <TipoComida>{};
    final ahora = comidasPrincipales.indexOf(comidaDeLaHora(ref.read(relojProvider)()));
    return {
      for (final (i, e) in widget.entradas.indexed)
        if (_comida(e) case final c?
            when !hechas.contains(lugarDe(c)) && comidasPrincipales.indexOf(lugarDe(c)) <= ahora)
          i,
    };
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final catalogo = ref.watch(catalogoProvider).value;
    final todas = _elegidas.length == widget.entradas.length;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 12, 4),
            child: Row(
              children: [
                Expanded(child: Text('Repetir lo de ayer'.tr, style: tema.textTheme.headlineSmall)),
                TextButton(
                  onPressed: () => setState(() => todas
                      ? _elegidas.clear()
                      : _elegidas.addAll([for (var i = 0; i < widget.entradas.length; i++) i])),
                  child: Text(todas ? 'Nada'.tr : 'Todo'.tr),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final (i, e) in widget.entradas.indexed)
                  CheckboxListTile(
                    value: _elegidas.contains(i),
                    onChanged: (si) => setState(() => si! ? _elegidas.add(i) : _elegidas.remove(i)),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(nombreDeEntrada(e, _recetas, catalogo)),
                    subtitle: Text([
                      switch (e) {
                        EntradaReceta(:final porciones) => porcionesLegibles(porciones),
                        EntradaAlimento(:final alimentoId, :final cantidad, :final medida, :final unidades) =>
                          switch (catalogo?.buscar(alimentoId)) {
                            null => '',
                            final a => cantidadDeAlimento(a, cantidad, medida: medida, unidades: unidades),
                          },
                      },
                      ?_comida(e)?.etiqueta,
                    ].where((t) => t.isNotEmpty).join(' · ')),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: FilledButton(
              onPressed: _elegidas.isEmpty
                  ? null
                  : () => Navigator.of(context).pop([
                        for (final (i, e) in widget.entradas.indexed)
                          if (_elegidas.contains(i)) e,
                      ]),
              child: Text(_elegidas.isEmpty ? 'Elegí qué repetir'.tr : 'Anotar en hoy'.tr),
            ),
          ),
        ],
      ),
    );
  }
}
