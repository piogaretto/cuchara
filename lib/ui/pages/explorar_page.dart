import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/receta.dart';
import '../../state/providers.dart';
import '../widgets/tarjeta_receta.dart';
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
    final q = _busqueda.toLowerCase();
    return r.titulo.toLowerCase().contains(q) ||
        r.etiquetas.any((e) => e.toLowerCase().contains(q)) ||
        r.ingredientes.any((i) => i.nombre.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final recetas = ref.watch(recetasProvider);
    return recetas.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (lista) {
        final filtradas = lista.where(_coincide).toList();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Explorar', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 12),
            TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Buscar por nombre, ingrediente o etiqueta',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _busqueda = v.trim()),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Todas'),
                  selected: _tipo == null,
                  onSelected: (_) => setState(() => _tipo = null),
                ),
                for (final t in TipoComida.values)
                  ChoiceChip(
                    label: Text(t.etiqueta),
                    selected: _tipo == t,
                    onSelected: (_) => setState(() => _tipo = t),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (filtradas.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('No encontramos recetas.')),
              ),
            for (final r in filtradas)
              TarjetaReceta(
                receta: r,
                kcal: r.kcal,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => DetalleRecetaPage(receta: r),
                )),
              ),
          ],
        );
      },
    );
  }
}
