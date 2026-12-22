import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/buscar_alimentos.dart';
import '../../models/alimento.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import 'campo_busqueda.dart';

/// Buscador del catálogo, por nombre o por tipo de alimento. Al tocar uno,
/// cierra la hoja y lo devuelve, salvo que se diga otra cosa con [alTocar].
class BuscadorAlimentos extends ConsumerStatefulWidget {
  const BuscadorAlimentos({super.key, required this.pregunta, this.excluir = const {}, this.pie, this.alTocar, this.alSumar});

  final String pregunta;

  /// Ids que no se muestran.
  final Set<String> excluir;

  /// Texto al final de la lista.
  final String? pie;

  /// Qué hacer al tocar un alimento, en vez de devolverlo.
  final void Function(Alimento)? alTocar;

  /// Si está, cada fila lleva un "+" para sumarlo sin abrirlo.
  final void Function(Alimento)? alSumar;

  @override
  ConsumerState<BuscadorAlimentos> createState() => _BuscadorAlimentosState();
}

class _BuscadorAlimentosState extends ConsumerState<BuscadorAlimentos> {
  final _scroll = ScrollController();
  String _q = '';
  CategoriaAlimento? _categoria;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Lo que mejor coincide queda arriba: hay que volver al principio.
  void _cambiar(VoidCallback cambio) {
    setState(cambio);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final catalogo = ref.watch(catalogoProvider).value;
    final lista = buscarAlimentos(
      (catalogo?.todos ?? const <Alimento>[]).where((a) => !widget.excluir.contains(a.id)),
      _q,
      categoria: _categoria,
    );
    final secundario = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant, fontFeatures: cifras);
    final pie = lista.isNotEmpty
        ? null
        : _categoria == null
            ? 'No encontramos ese alimento.'.tr
            : 'No está en ${_categoria!.etiqueta}. Tocá de nuevo ese filtro para buscar en todos.'.tr;

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: CampoBusqueda(
              autofoco: true,
              pregunta: widget.pregunta,
              alCambiar: (v) => _cambiar(() => _q = v),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final c in CategoriaAlimento.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(c.etiqueta),
                      selected: _categoria == c,
                      onSelected: (v) => _cambiar(() => _categoria = v ? c : null),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: lista.length + 1,
              itemBuilder: (context, i) {
                if (i == lista.length) {
                  final texto = [?pie, ?widget.pie].join('\n\n');
                  return Padding(padding: const EdgeInsets.all(20), child: Text(texto, style: secundario));
                }
                final a = lista[i];
                return ListTile(
                  title: Text(a.nombre),
                  contentPadding: widget.alSumar == null ? null : const EdgeInsets.only(left: 16, right: 8),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${a.kcalPor100.round()} kcal / 100 ${a.unidad}'.tr, style: secundario),
                      if (widget.alSumar case final sumar?)
                        IconButton(
                          tooltip: 'Agregar sin abrir'.tr,
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () => sumar(a),
                        ),
                    ],
                  ),
                  onTap: () => widget.alTocar == null ? Navigator.of(context).pop(a) : widget.alTocar!(a),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
