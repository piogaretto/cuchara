import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/texto.dart';
import '../../models/preferencias.dart';
import '../../models/receta.dart';
import '../../state/providers.dart';
import '../../data/comunidad.dart';
import '../../state/comunidad.dart';
import '../widgets/comunes.dart';
import 'comunidad/acciones_comunidad.dart';
import 'comunidad/cuenta_page.dart';
import 'comunidad/editor_receta_page.dart';
import 'detalle_receta_page.dart';

class ExplorarPage extends ConsumerStatefulWidget {
  const ExplorarPage({super.key});

  @override
  ConsumerState<ExplorarPage> createState() => _ExplorarPageState();
}

class _ExplorarPageState extends ConsumerState<ExplorarPage> {
  String _busqueda = '';
  TipoComida? _tipo;

  /// Oficiales (las que vienen con la app) o de la comunidad.
  bool _comunidad = false;
  OrdenComunidad _orden = OrdenComunidad.populares;

  bool _coincide(Receta r) {
    if (_tipo != null && r.tipoComida != _tipo) return false;
    if (_busqueda.isEmpty) return true;
    final q = normalizar(_busqueda);
    return normalizar(r.titulo).contains(q) ||
        r.etiquetas.any((e) => normalizar(e).contains(q)) ||
        r.ingredientes.any((i) => normalizar(i.nombre).contains(q));
  }

  String _detalle(Receta r) => [
        r.tipoComida.etiqueta,
        if (r.tiempoMinutos != null) '${r.tiempoMinutos} min',
        if (r.etiquetas.isNotEmpty) r.etiquetas.first,
      ].join(' · ');

  @override
  Widget build(BuildContext context) {
    final hayComunidad = ref.watch(comunidadDisponibleProvider);
    final comunidad = hayComunidad && _comunidad;
    final recetas = comunidad ? ref.watch(comunidadProvider(_orden)) : ref.watch(recetasProvider);
    final preferencias = ref.watch(preferenciasProvider).value ?? const {};

    final Widget cuerpo = switch (recetas) {
      AsyncData(value: final lista) => _resultados(lista.where(_coincide).toList(), preferencias),
      AsyncError() => SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorConReintento(
            mensaje: 'No pudimos cargar las recetas.',
            onReintentar: () => ref.invalidate(comunidad ? comunidadProvider(_orden) : recetasProvider),
          ),
        ),
      _ => const SliverFillRemaining(child: Center(child: CircularProgressIndicator())),
    };

    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        const SliverAppBar.large(title: Text('Explorar')),
        if (hayComunidad)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Oficiales')),
                  ButtonSegment(value: true, label: Text('Comunidad')),
                ],
                selected: {_comunidad},
                onSelectionChanged: (v) => setState(() => _comunidad = v.first),
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SearchBar(
              hintText: 'Buscar receta o ingrediente',
              leading: const Icon(Icons.search),
              elevation: const WidgetStatePropertyAll(0),
              onChanged: (v) => setState(() => _busqueda = v.trim()),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                if (comunidad) ...[
                  for (final o in OrdenComunidad.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(o.etiqueta),
                        selected: _orden == o,
                        onSelected: (_) => setState(() => _orden = o),
                      ),
                    ),
                  const SizedBox(height: 24, child: VerticalDivider(width: 16)),
                ],
                for (final t in TipoComida.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(t.etiqueta),
                      selected: _tipo == t,
                      onSelected: (sel) => setState(() => _tipo = sel ? t : null),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (comunidad)
          SliverToBoxAdapter(
            child: ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Subir una receta'),
              onTap: _subir,
            ),
          ),
        cuerpo,
        const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
      ],
    );
  }

  Future<void> _subir() async {
    if (!await asegurarCuenta(context, ref, motivo: 'Entrá para subir tus recetas.')) return;
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditorRecetaPage()));
  }

  Widget _resultados(List<Receta> lista, Preferencias preferencias) {
    if (lista.isEmpty) {
      final tema = Theme.of(context);
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Nada con eso todavía.', style: tema.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                _comunidad && _tipo == null && _busqueda.isEmpty
                    ? 'La comunidad recién arranca. Subí la primera receta.'
                    : _tipo == null
                    ? 'Probá con otro ingrediente o con el nombre de la receta.'
                    : 'Probá sacando el filtro de ${_tipo!.etiqueta.toLowerCase()}.',
                style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.only(top: 8),
      sliver: SliverList.builder(
        itemCount: lista.length,
        itemBuilder: (context, i) {
          final r = lista[i];
          final evitados = [
            for (final ing in r.ingredientes)
              if (preferencias.containsKey(ing.alimento.id)) minuscula(ing.nombre),
          ];
          final normal = r.esDeComunidad ? detalleComunidad(r, ref.watch(interaccionesProvider).value) : _detalle(r);
          return FilaReceta(
            titulo: r.titulo,
            detalle: evitados.isEmpty ? normal : 'Lleva ${enumerar(evitados)}, que no comés',
            detalleDestacado: evitados.isNotEmpty,
            kcal: r.kcal,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => DetalleRecetaPage(receta: r),
            )),
          );
        },
      ),
    );
  }
}
