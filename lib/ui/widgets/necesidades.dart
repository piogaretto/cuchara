import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/necesidades.dart';
import '../../models/necesidad.dart';
import 'comunes.dart';
import 'hoja.dart';

/// Cómo se nombra una necesidad fuera de su grupo: "Maní" solo no dice que
/// es una alergia.
String nombreNecesidad(Necesidad n) => switch (n) {
      Necesidad.sinHuevo => 'Sin huevo'.tr,
      Necesidad.sinMani => 'Sin maní'.tr,
      Necesidad.sinFrutosSecos => 'Sin frutos secos'.tr,
      Necesidad.sinSoja => 'Sin soja'.tr,
      Necesidad.sinPescado => 'Sin pescado'.tr,
      Necesidad.sinMariscos => 'Sin mariscos'.tr,
      Necesidad.sinSesamo => 'Sin sésamo'.tr,
      Necesidad.sinLeche => 'Sin leche'.tr,
      _ => n.etiqueta,
    };

/// En el perfil: lo que la persona necesita, y el botón para cambiarlo.
class BloqueNecesidades extends StatelessWidget {
  const BloqueNecesidades({super.key, required this.elegidas, required this.onCambio});

  final Set<Necesidad> elegidas;
  final ValueChanged<Set<Necesidad>> onCambio;

  @override
  Widget build(BuildContext context) {
    final orden = [for (final n in Necesidad.values) if (elegidas.contains(n)) n];
    return Bloque(
      titulo: 'Lo que necesitás'.tr,
      icono: Icons.tune,
      bajada: orden.isEmpty
          ? 'Vegetariana, celíaca, presión alta, embarazo, poco tiempo… Contanos y las recetas se adaptan.'.tr
          : 'Las recetas ya lo tienen en cuenta.'.tr,
      children: [
        if (orden.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final n in orden)
                InputChip(
                  label: Text(nombreNecesidad(n)),
                  deleteButtonTooltipMessage: 'Quitar'.tr,
                  onDeleted: () => onCambio({...elegidas}..remove(n)),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => NecesidadesPage(elegidas: elegidas, onCambio: onCambio)),
          ),
          icon: Icon(orden.isEmpty ? Icons.add : Icons.edit_outlined),
          label: Text(orden.isEmpty ? 'Elegir'.tr : 'Cambiar'.tr),
        ),
      ],
    );
  }
}

/// Todas las necesidades, por grupo. Cada toque se aplica al momento.
class NecesidadesPage extends StatefulWidget {
  const NecesidadesPage({super.key, required this.elegidas, required this.onCambio});

  final Set<Necesidad> elegidas;
  final ValueChanged<Set<Necesidad>> onCambio;

  @override
  State<NecesidadesPage> createState() => _NecesidadesPageState();
}

class _NecesidadesPageState extends State<NecesidadesPage> {
  late Set<Necesidad> _elegidas = widget.elegidas;

  void _alternar(Necesidad n) {
    setState(() => _elegidas = alternarNecesidad(_elegidas, n));
    widget.onCambio(_elegidas);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final suave = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: Text('Lo que necesitás'.tr)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            sliver: SliverList.list(
              children: [
                Text('Marcá todo lo que vaya con vos. Podés cambiarlo cuando quieras.'.tr, style: suave),
                for (final g in GrupoNecesidad.values) ...[
                  const SizedBox(height: 24),
                  Text(g.etiqueta, style: tema.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final n in Necesidad.values)
                        if (n.grupo == g)
                          FilterChip(
                            label: Text(n.etiqueta),
                            selected: _elegidas.contains(n),
                            onSelected: (_) => _alternar(n),
                          ),
                    ],
                  ),
                  for (final n in Necesidad.values)
                    if (n.grupo == g && _elegidas.contains(n))
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(
                              text: '${n.etiqueta}: ',
                              style: TextStyle(fontWeight: FontWeight.w600, color: tema.colorScheme.onSurface),
                            ),
                            TextSpan(text: n.descripcion),
                          ]),
                          style: suave,
                        ),
                      ),
                ],
                const SizedBox(height: 28),
                Text(
                  'Revisamos los ingredientes, no las trazas ni las marcas: si tenés una alergia o sos celíaco, '
                  'leé siempre la etiqueta. Cuchara te orienta, pero no reemplaza a tu médico o nutricionista.'.tr,
                  style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const FinSeguro(),
        ],
      ),
    );
  }
}

/// Los filtros de Explorar. Cada toque llama a [onCambio], con cuántas
/// recetas quedan ([cuantas]) en el botón.
Future<void> mostrarFiltros(
  BuildContext context, {
  required FiltrosReceta filtros,
  required ValueChanged<FiltrosReceta> onCambio,
  required int Function(FiltrosReceta) cuantas,
}) =>
    mostrarHoja<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _HojaFiltros(filtros: filtros, onCambio: onCambio, cuantas: cuantas),
    );

class _HojaFiltros extends StatefulWidget {
  const _HojaFiltros({required this.filtros, required this.onCambio, required this.cuantas});

  final FiltrosReceta filtros;
  final ValueChanged<FiltrosReceta> onCambio;
  final int Function(FiltrosReceta) cuantas;

  @override
  State<_HojaFiltros> createState() => _HojaFiltrosState();
}

class _HojaFiltrosState extends State<_HojaFiltros> {
  late FiltrosReceta _f = widget.filtros;

  void _poner(FiltrosReceta f) {
    setState(() => _f = f);
    widget.onCambio(f);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final quedan = widget.cuantas(_f);

    Widget grupo(String titulo, List<Widget> chips) => Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: tema.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: chips),
            ],
          ),
        );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, control) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              controller: control,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              children: [
                Text('Filtros'.tr, style: tema.textTheme.headlineSmall),
                grupo('Tu objetivo'.tr, [
                  for (final o in FiltroReceta.values)
                    FilterChip(
                      label: Text(o.etiqueta),
                      selected: _f.objetivos.contains(o),
                      // De a uno: una receta no es para subir y para bajar.
                      onSelected: (si) => _poner(FiltrosReceta(objetivos: si ? {o} : {}, necesidades: _f.necesidades)),
                    ),
                ]),
                for (final g in GrupoNecesidad.values)
                  grupo(g == GrupoNecesidad.etapa ? 'Embarazo'.tr : g.etiqueta, [
                    for (final n in FiltrosReceta.necesidadesFiltrables)
                      if (n.grupo == g)
                        FilterChip(
                          label: Text(n == Necesidad.embarazo1 ? 'Apta en el embarazo'.tr : nombreNecesidad(n)),
                          selected: _f.necesidades.contains(n),
                          onSelected: (_) => _poner(FiltrosReceta(
                            objetivos: _f.objetivos,
                            necesidades: alternarNecesidad(_f.necesidades, n),
                          )),
                        ),
                  ]),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Row(
              children: [
                TextButton(
                  onPressed: _f.vacio ? null : () => _poner(const FiltrosReceta()),
                  child: Text('Limpiar'.tr),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(quedan == 1 ? 'Ver 1 receta'.tr : 'Ver $quedan recetas'.tr),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
