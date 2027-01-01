import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/pantalla.dart';
import '../../l10n/traducir.dart';
import '../../logic/pasos.dart';
import '../../models/receta.dart';
import '../tema/tema.dart';
import '../widgets/hoja.dart';
import '../widgets/no_va.dart';

/// Lo tildado al cocinar cada receta, mientras la app está abierta: salir a
/// mirar otra cosa no lo pierde.
final _tildadoProvider = Provider((ref) => <String, Set<String>>{});

/// La receta para tener al lado de la cocina: letra grande, pantalla siempre
/// prendida y todo para ir tildando.
class CocinaPage extends ConsumerStatefulWidget {
  const CocinaPage({super.key, required this.id, required this.titulo, required this.porciones, required this.ingredientes, required this.pasos, this.receta, this.cambio});

  /// Lo tildado se recuerda por receta y porciones.
  final String id;
  final String titulo;
  final int porciones;
  final List<({String cantidad, String nombre})> ingredientes;
  final List<List<TramoPaso>> pasos;

  /// Para avisar si no va con lo que la persona necesita.
  final Receta? receta;

  /// Lo que el presupuesto cambió, si algo.
  final String? cambio;

  @override
  ConsumerState<CocinaPage> createState() => _CocinaPageState();
}

class _CocinaPageState extends ConsumerState<CocinaPage> {
  late final _pantalla = ref.read(pantallaEncendidaProvider);
  late final Set<String> _hechos = ref.read(_tildadoProvider).putIfAbsent(widget.id, () => {});

  @override
  void initState() {
    super.initState();
    _pantalla(true);
  }

  @override
  void dispose() {
    _pantalla(false);
    super.dispose();
  }

  void _alternar(String clave) {
    HapticFeedback.selectionClick();
    setState(() => _hechos.contains(clave) ? _hechos.remove(clave) : _hechos.add(clave));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final listo = widget.pasos.isNotEmpty && [for (var i = 0; i < widget.pasos.length; i++) 'p$i'].every(_hechos.contains);
    final siguiente = [for (var i = 0; i < widget.pasos.length; i++) i].where((i) => !_hechos.contains('p$i')).firstOrNull;

    Widget fila(String clave, {required Widget hijo}) {
      final hecho = _hechos.contains(clave);
      return Semantics(
        checked: hecho,
        child: InkWell(
          key: Key('cocina-$clave'),
          onTap: () => _alternar(clave),
          borderRadius: BorderRadius.circular(16),
          child: AnimatedOpacity(
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200),
            opacity: hecho ? 0.45 : 1,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    hecho ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 30,
                    color: hecho ? esquema.primary : esquema.outline,
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: hijo),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.titulo),
        actions: [
          if (_hechos.isNotEmpty)
            IconButton(
              tooltip: 'Empezar de nuevo'.tr,
              icon: const Icon(Icons.restart_alt),
              onPressed: () => setState(_hechos.clear),
            ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
            sliver: SliverList.list(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: AvisoNoVa(widget.receta),
                ),
                if (widget.cambio case final cambio?)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                    child: Text(cambio, style: tema.textTheme.titleMedium?.copyWith(color: esquema.primary)),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                  child: Text(
                    [
                      widget.porciones == 1 ? 'Para 1 porción'.tr : 'Para ${widget.porciones} porciones'.tr,
                      'La pantalla no se apaga mientras cocinás.'.tr,
                    ].join('. '),
                    style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text('Ingredientes'.tr, style: tema.textTheme.headlineSmall),
                ),
                for (final (i, ing) in widget.ingredientes.indexed)
                  fila(
                    'i$i',
                    hijo: Text.rich(
                      TextSpan(children: [
                        if (ing.cantidad.isNotEmpty)
                          TextSpan(text: '${ing.cantidad}  ', style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: cifras)),
                        TextSpan(text: ing.nombre),
                      ]),
                      style: tema.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w400),
                    ),
                  ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text('Preparación'.tr, style: tema.textTheme.headlineSmall),
                ),
                const SizedBox(height: 8),
                for (final (i, paso) in widget.pasos.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: i == siguiente ? esquema.secondaryContainer : null,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: fila(
                          'p$i',
                          hijo: Text.rich(
                            TextSpan(children: [
                              TextSpan(text: '${i + 1}. '),
                              for (final t in paso)
                                TextSpan(
                                  text: t.texto,
                                  style: t.estado == EstadoTramo.cantidad
                                      ? TextStyle(
                                          fontWeight: FontWeight.w400,
                                          color: i == siguiente ? null : esquema.onSurfaceVariant,
                                          fontFeatures: cifras,
                                        )
                                      : null,
                                ),
                            ]),
                            style: tema.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w500,
                              height: 1.35,
                              color: i == siguiente ? esquema.onSecondaryContainer : null,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (listo) ...[
                  const SizedBox(height: 12),
                  Text('¡Listo! Que aproveche.'.tr, textAlign: TextAlign.center, style: tema.textTheme.titleLarge),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text('Volver a la receta'.tr)),
                ],
              ],
            ),
          ),
          const FinSeguro(),
        ],
      ),
    );
  }
}
