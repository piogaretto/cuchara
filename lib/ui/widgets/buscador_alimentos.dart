import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/buscar_alimentos.dart';
import '../../logic/medidas.dart';
import '../../models/alimento.dart';
import '../../models/dia.dart';
import '../../state/alimentos_propios.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import 'campo_busqueda.dart';
import 'comunes.dart';

/// Buscador del catálogo, por nombre o por tipo de alimento. Al tocar uno,
/// cierra la hoja y lo devuelve, salvo que se diga otra cosa con [alTocar].
class BuscadorAlimentos extends ConsumerStatefulWidget {
  const BuscadorAlimentos({super.key, required this.pregunta, this.excluir = const {}, this.pie, this.alTocar, this.alSumar,
      this.frecuentes = const [], this.alTocarFrecuente, this.alSumarFrecuente, this.alCargar, this.alEscanear});

  final String pregunta;

  /// Ids que no se muestran.
  final Set<String> excluir;

  /// Texto al final de la lista.
  final String? pie;

  /// Qué hacer al tocar un alimento, en vez de devolverlo.
  final void Function(Alimento)? alTocar;

  /// Si está, cada fila lleva un "+" para sumarlo sin abrirlo.
  final void Function(Alimento)? alSumar;

  /// Lo que la persona más anota: va arriba de todo, sin buscar nada.
  final List<EntradaAlimento> frecuentes;
  final void Function(Alimento, EntradaAlimento)? alTocarFrecuente;

  /// Sumar uno de los [frecuentes] con la misma cantidad que la última vez.
  final void Function(EntradaAlimento)? alSumarFrecuente;

  /// Cargar a mano un alimento que no está, con lo que se buscó. Si está, la
  /// lista incluye los que ya cargó la persona.
  final void Function(String)? alCargar;

  /// Buscar por el código de barras. Si está, lleva un botón al lado.
  final VoidCallback? alEscanear;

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
    final ocultos = ref.watch(propiosOcultosProvider);
    final lista = buscarAlimentos(
      (catalogo?.todos ?? const <Alimento>[]).where((a) =>
          !widget.excluir.contains(a.id) &&
          (!a.esPropio || (widget.alCargar != null && !ocultos.contains(a.id)))),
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

    final frecuentes = <(Alimento, EntradaAlimento)>[
      if (_q.isEmpty && _categoria == null)
        for (final e in widget.frecuentes)
          if (catalogo?.buscar(e.alimentoId) case final a? when !ocultos.contains(a.id)) (a, e),
    ];
    final arriba = [
      if (frecuentes.isNotEmpty) ...[
        EncabezadoSeccion('Lo que más anotás'.tr),
        for (final (a, e) in frecuentes)
          ListTile(
            key: Key('frecuente-${a.id}'),
            title: Text(a.nombre),
            subtitle: Text(cantidadDeAlimento(a, e.cantidad, medida: e.medida, unidades: e.unidades), style: secundario),
            contentPadding: const EdgeInsets.only(left: 16, right: 8),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${(a.kcalPor100 * e.cantidad / 100).round()} kcal', style: secundario),
                IconButton(
                  tooltip: 'Agregar lo mismo que la última vez'.tr,
                  icon: const Icon(Icons.add_circle),
                  color: Theme.of(context).colorScheme.primary,
                  onPressed: () => widget.alSumarFrecuente?.call(e),
                ),
              ],
            ),
            onTap: () => widget.alTocarFrecuente?.call(a, e),
          ),
        EncabezadoSeccion('Todos los alimentos'.tr),
      ],
    ];

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: CampoBusqueda(
                    autofoco: true,
                    pregunta: widget.pregunta,
                    alCambiar: (v) => _cambiar(() => _q = v),
                  ),
                ),
                if (widget.alEscanear case final escanear?) ...[
                  const SizedBox(width: 8),
                  _BotonEscanear(escanear),
                ],
              ],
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
              itemCount: arriba.length + lista.length + 1,
              itemBuilder: (context, n) {
                if (n < arriba.length) return arriba[n];
                final i = n - arriba.length;
                if (i == lista.length) {
                  final texto = [?pie, ?widget.pie].join('\n\n');
                  return Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (texto.isNotEmpty) Text(texto, style: secundario),
                        if (widget.alCargar case final cargar?) ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => cargar(_q.trim()),
                            icon: const Icon(Icons.edit_note),
                            label: Text('¿No está? Cargalo vos'.tr),
                          ),
                        ],
                      ],
                    ),
                  );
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

/// Icono y palabra, uno arriba del otro: entra al lado del buscador también
/// en un teléfono angosto.
class _BotonEscanear extends StatelessWidget {
  const _BotonEscanear(this.alTocar);

  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Material(
      color: tema.colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_codigoDeBarras, size: 22, color: tema.colorScheme.onSecondaryContainer),
              Text(
                'Escanear'.tr,
                style: tema.textTheme.labelMedium?.copyWith(color: tema.colorScheme.onSecondaryContainer),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// El `barcode_viewfinder` de Cupertino: los iconos de Material no traen un
/// código de barras.
const _codigoDeBarras = IconData(0xf587, fontFamily: 'CupertinoIcons', fontPackage: 'cupertino_icons');
