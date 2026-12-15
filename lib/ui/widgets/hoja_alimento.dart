import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/presupuesto.dart';
import '../../logic/texto.dart';
import '../../models/alimento.dart';
import '../../models/preferencias.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';

/// Abre la hoja para decir qué pasa con un alimento.
Future<void> mostrarHojaAlimento(BuildContext context, Alimento alimento) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => HojaAlimento(alimento: alimento),
  );
}

/// Buscador del catálogo. Devuelve el alimento elegido, o null.
Future<Alimento?> elegirAlimento(BuildContext context, {bool ocultarEvitados = false}) {
  return showModalBottomSheet<Alimento>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _BuscadorAlimentos(ocultarEvitados: ocultarEvitados),
  );
}

/// Abre un buscador del catálogo y, al elegir, la hoja de ese alimento.
Future<void> mostrarBuscadorAlimentos(BuildContext context) async {
  final elegido = await elegirAlimento(context, ocultarEvitados: true);
  if (elegido != null && context.mounted) {
    await mostrarHojaAlimento(context, elegido);
  }
}

/// Elegir si el alimento no gusta o cae mal, y si se evita o se cambia por
/// otro del mismo grupo.
class HojaAlimento extends ConsumerStatefulWidget {
  const HojaAlimento({super.key, required this.alimento});

  final Alimento alimento;

  @override
  ConsumerState<HojaAlimento> createState() => _HojaAlimentoState();
}

/// Valor del grupo de opciones que significa "evitarlo, sin reemplazo".
const _evitar = '';

class _HojaAlimentoState extends ConsumerState<HojaAlimento> {
  Motivo _motivo = Motivo.noMeGusta;
  String _opcion = _evitar;
  bool _iniciado = false;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final catalogo = ref.watch(catalogoProvider).value;
    final preferencias = ref.watch(preferenciasProvider).value ?? const {};
    if (catalogo == null) return const SizedBox(height: 200);

    final actual = preferencias[widget.alimento.id];
    if (!_iniciado) {
      _iniciado = true;
      if (actual != null) {
        _motivo = actual.motivo;
        _opcion = actual.reemplazoId ?? _evitar;
      }
    }

    // Solo se ofrecen alimentos del mismo grupo que la persona no evite.
    final alternativas = catalogo
        .alternativas(widget.alimento.id)
        .where((a) => !preferencias.containsKey(a.id))
        .toList();
    final nombre = minuscula(widget.alimento.nombre);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(widget.alimento.nombre, style: tema.textTheme.headlineSmall),
          ),
          if (widget.alimento.precioPorKg case final precio? when precio > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
              child: Text(
                'Unos ${pesos(precio)} el ${widget.alimento.unidad == 'ml' ? 'litro' : 'kilo'}'
                '${widget.alimento.fuentePrecio == null ? '' : ' (${widget.alimento.fuentePrecio})'}',
                style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant, fontFeatures: cifras),
              ),
            ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: SegmentedButton<Motivo>(
              showSelectedIcon: false,
              segments: [
                for (final m in Motivo.values) ButtonSegment(value: m, label: Text(m.etiqueta)),
              ],
              selected: {_motivo},
              onSelectionChanged: (s) => setState(() => _motivo = s.first),
            ),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text('¿Qué hacemos?', style: tema.textTheme.titleMedium),
          ),
          const SizedBox(height: 4),
          RadioGroup<String>(
            groupValue: _opcion,
            onChanged: (v) => setState(() => _opcion = v ?? _evitar),
            child: Column(
              children: [
                RadioListTile<String>(
                  value: _evitar,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  title: const Text('No usarlo'),
                  subtitle: Text(
                    'Si la receta funciona sin $nombre, se saca. Si lo necesita, '
                    'la receta deja de aparecer en Para vos.',
                  ),
                ),
                for (final a in alternativas)
                  RadioListTile<String>(
                    value: a.id,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    title: Text('Cambiar por ${minuscula(a.nombre)}'),
                    subtitle: Text(
                      '${a.kcalPor100.round()} kcal cada 100 ${a.unidad} · '
                      '${_comparar(a.kcalPor100, widget.alimento.kcalPor100)}'
                      '${a.precioPorKg == null ? '' : ' · ${pesos(a.precioPorKg!)} el ${a.unidad == 'ml' ? 'litro' : 'kilo'}'}',
                      style: TextStyle(fontFeatures: cifras, color: esquema.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
          ),
          if (alternativas.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'No tenemos un reemplazo que cumpla el mismo papel en la receta.',
                style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
              ),
            ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                if (actual != null)
                  TextButton(
                    onPressed: () async {
                      await ref.read(preferenciasProvider.notifier).quitar(widget.alimento.id);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    child: const Text('Ya lo como'),
                  ),
                const Spacer(),
                FilledButton(
                  onPressed: () async {
                    await ref.read(preferenciasProvider.notifier).poner(
                          widget.alimento.id,
                          PreferenciaAlimento(
                            motivo: _motivo,
                            reemplazoId: _opcion == _evitar ? null : _opcion,
                          ),
                        );
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: const Text('Guardar'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _comparar(double otro, double base) {
    if (base == 0) return 'parecido';
    final r = otro / base;
    if (r < 0.8) return 'más liviano';
    if (r > 1.25) return 'más calórico';
    return 'parecido en calorías';
  }
}

class _BuscadorAlimentos extends ConsumerStatefulWidget {
  const _BuscadorAlimentos({required this.ocultarEvitados});

  final bool ocultarEvitados;

  @override
  ConsumerState<_BuscadorAlimentos> createState() => _BuscadorAlimentosState();
}

class _BuscadorAlimentosState extends ConsumerState<_BuscadorAlimentos> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final catalogo = ref.watch(catalogoProvider).value;
    final preferencias = ref.watch(preferenciasProvider).value ?? const {};
    final q = normalizar(_q);
    final lista = (catalogo?.todos ?? const <Alimento>[])
        .where((a) => !widget.ocultarEvitados || !preferencias.containsKey(a.id))
        .where((a) => q.isEmpty || normalizar(a.nombre).contains(q))
        .toList()
      ..sort((a, b) => a.nombre.compareTo(b.nombre));

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SearchBar(
              autoFocus: true,
              hintText: '¿Qué alimento?',
              leading: const Icon(Icons.search),
              elevation: const WidgetStatePropertyAll(0),
              onChanged: (v) => setState(() => _q = v.trim()),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: lista.length,
              itemBuilder: (context, i) => ListTile(
                title: Text(lista[i].nombre),
                trailing: Text(
                  '${lista[i].kcalPor100.round()} kcal / 100 ${lista[i].unidad}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontFeatures: cifras),
                ),
                onTap: () => Navigator.of(context).pop(lista[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
