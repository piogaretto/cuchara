import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/presupuesto.dart';
import '../../logic/texto.dart';
import '../../models/alimento.dart';
import '../../models/preferencias.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import 'mi_precio.dart';
import 'hoja.dart';
import '../../l10n/traducir.dart';

/// Abre la hoja para decir qué pasa con un alimento.
Future<void> mostrarHojaAlimento(BuildContext context, Alimento alimento) {
  return mostrarHoja<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => HojaAlimento(alimento: alimento),
  );
}

/// Buscador del catálogo. Devuelve el alimento elegido, o null.
Future<Alimento?> elegirAlimento(BuildContext context, {bool ocultarEvitados = false}) {
  return mostrarHoja<Alimento>(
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

/// Valores del grupo de opciones que no son un alimento.
const _auto = '';
const _evitar = '-';

class _HojaAlimentoState extends ConsumerState<HojaAlimento> {
  Motivo _motivo = Motivo.noMeGusta;
  String _opcion = _auto;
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
        _opcion = actual.reemplazoId ?? (actual.sinReemplazo ? _evitar : _auto);
      }
    }

    // Solo se ofrecen alimentos del mismo grupo que la persona no evite.
    final alternativas = catalogo
        .alternativas(widget.alimento.id, cualquierForma: true)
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
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 12, 0),
            child: PrecioDelAlimento(alimentoId: widget.alimento.id),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: SegmentedButton<Motivo>(
              showSelectedIcon: false,
              segments: [for (final m in Motivo.values) ButtonSegment(value: m, label: Text(m.etiqueta))],
              selected: {_motivo},
              onSelectionChanged: (s) => setState(() => _motivo = s.first),
            ),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text('¿Qué hacemos?'.tr, style: tema.textTheme.titleMedium),
          ),
          const SizedBox(height: 4),
          RadioGroup<String>(
            groupValue: _opcion,
            onChanged: (v) => setState(() => _opcion = v ?? _auto),
            child: Column(
              children: [
                if (alternativas.isNotEmpty)
                  RadioListTile<String>(
                    value: _auto,
                    contentPadding: EdgeInsets.symmetric(horizontal: 12),
                    title: Text('Que la app lo reemplace'.tr),
                    subtitle: Text(
                      'En cada receta usamos lo que mejor encaje: algo del mismo tipo, '
                      'parecido en proteína y calorías, y más barato si cargaste presupuesto.'.tr,
                    ),
                  ),
                RadioListTile<String>(
                  value: _evitar,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  title: Text('Sacarlo, sin reemplazo'.tr),
                  subtitle: Text(
                    'Si la receta funciona sin $nombre, se saca. Si lo necesita, '
                    'la receta deja de aparecer en Para vos.'.tr,
                  ),
                ),
                if (alternativas.isNotEmpty)
                  ExpansionTile(
                    initiallyExpanded: alternativas.any((a) => a.id == _opcion),
                    tilePadding: const EdgeInsets.symmetric(horizontal: 24),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    title: Text('Elegir el reemplazo yo'.tr, style: tema.textTheme.bodyLarge),
                    subtitle: Text('Opcional'.tr, style: TextStyle(color: esquema.onSurfaceVariant)),
                    children: [
                      for (final a in alternativas)
                        RadioListTile<String>(
                          value: a.id,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                          title: Text('Cambiar por ${minuscula(a.nombre)}'.tr),
                          subtitle: Text(
                            '${a.kcalPor100.round()} kcal cada 100 ${a.unidad} · '
                            '${_comparar(a.kcalPor100, widget.alimento.kcalPor100)}'
                            '${a.precioPorKg == null ? '' : ' · ${pesos(a.precioPorKg!)} el ${a.unidad == 'ml' ? 'litro'.tr : 'kilo'.tr}'.tr}'.tr,
                            style: TextStyle(fontFeatures: cifras, color: esquema.onSurfaceVariant),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          if (alternativas.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'No tenemos un reemplazo que cumpla el mismo papel en la receta.'.tr,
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
                    child: Text('Ya lo como'.tr),
                  ),
                const Spacer(),
                FilledButton(
                  onPressed: () async {
                    await ref
                        .read(preferenciasProvider.notifier)
                        .poner(
                          widget.alimento.id,
                          PreferenciaAlimento(
                            motivo: _motivo,
                            reemplazoId: _opcion == _evitar || _opcion == _auto ? null : _opcion,
                            sinReemplazo: _opcion == _evitar || alternativas.isEmpty,
                          ),
                        );
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: Text('Guardar'.tr),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _comparar(double otro, double base) {
    if (base == 0) return 'parecido'.tr;
    final r = otro / base;
    if (r < 0.8) return 'más liviano'.tr;
    if (r > 1.25) return 'más calórico'.tr;
    return 'parecido en calorías'.tr;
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
    final lista =
        (catalogo?.todos ?? const <Alimento>[])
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
              hintText: '¿Qué alimento?'.tr,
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
                  '${lista[i].kcalPor100.round()} kcal / 100 ${lista[i].unidad}'.tr,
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
