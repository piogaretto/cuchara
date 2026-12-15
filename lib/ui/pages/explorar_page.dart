import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/texto.dart';
import '../../models/preferencias.dart';
import '../../models/receta.dart';
import '../../state/providers.dart';
import '../widgets/comunes.dart';
import 'detalle_receta_page.dart';

class ExplorarPage extends ConsumerStatefulWidget {
  const ExplorarPage({super.key});

  @override
  ConsumerState<ExplorarPage> createState() => _ExplorarPageState();
}

class _ExplorarPageState extends ConsumerState<ExplorarPage> {
  String _busqueda = '';
  TipoComida? _tipo;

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
    final recetas = ref.watch(recetasProvider);
    final preferencias = ref.watch(preferenciasProvider).value ?? const {};

    final Widget cuerpo = switch (recetas) {
      AsyncData(value: final lista) => _resultados(lista.where(_coincide).toList(), preferencias),
      AsyncError() => SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorConReintento(
            mensaje: 'No pudimos cargar las recetas.',
            onReintentar: () => ref.invalidate(recetasProvider),
          ),
        ),
      _ => const SliverFillRemaining(child: Center(child: CircularProgressIndicator())),
    };

    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        const SliverAppBar.large(title: Text('Explorar')),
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
        cuerpo,
        const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
      ],
    );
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
                _tipo == null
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
          return FilaReceta(
            titulo: r.titulo,
            detalle: evitados.isEmpty ? _detalle(r) : 'Lleva ${enumerar(evitados)}, que no comés',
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
