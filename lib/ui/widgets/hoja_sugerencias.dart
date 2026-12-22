import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/analisis_dia.dart';
import '../../logic/nutrientes.dart';
import '../../logic/presupuesto.dart';
import '../../logic/sugerencias.dart';
import '../../logic/texto.dart';
import '../../state/providers.dart';
import '../tema/colores_nutrientes.dart';
import '../tema/tema.dart';
import 'hoja.dart';

/// Al tocar un nutriente: qué alimentos lo traen y cuánto da una porción de
/// cada uno.
///
/// Con [delDia], [r] es lo comido en un día: se dice cuánto falta y tocar un
/// alimento lo elige (devuelve la sugerencia) para anotarlo. Si no (una
/// receta, el promedio de la semana), solo informa.
Future<Sugerencia?> mostrarSugerencias(BuildContext context, ResultadoNutriente r, {bool delDia = false}) =>
    mostrarHoja<Sugerencia>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => HojaSugerencias(r: r, delDia: delDia),
    );

class HojaSugerencias extends ConsumerStatefulWidget {
  const HojaSugerencias({super.key, required this.r, required this.delDia});

  final ResultadoNutriente r;
  final bool delDia;

  @override
  ConsumerState<HojaSugerencias> createState() => _HojaSugerenciasState();
}

class _HojaSugerenciasState extends ConsumerState<HojaSugerencias> {
  OrdenSugerencias _orden = OrdenSugerencias.masAporta;

  /// Lo que conviene no sumar: la lista muestra de dónde viene, no qué comer.
  bool get _cuidado => widget.r.meta.tipo == TipoMeta.limitar || (widget.delDia && widget.r.pasaMaximo);

  String _situacion() {
    final r = widget.r;
    final u = r.nutriente.unidad;
    final meta = r.meta.valor;
    if (r.meta.tipo == TipoMeta.limitar) {
      return meta == null || meta == 0
          ? 'Conviene evitarlas. Estos son los alimentos que más tienen.'.tr
          : 'Conviene no pasar de ${cifraNutriente(meta)} $u por día. Estos son los alimentos que más tienen.'.tr;
    }
    if (meta == null) return 'No tiene una meta diaria. Estos son los alimentos que más tienen.'.tr;
    if (!widget.delDia) return 'Necesitás ${cifraNutriente(meta)} $u por día.'.tr;
    if (r.pasaMaximo) return 'Ya pasaste el máximo tolerable. Estos son los alimentos que más tienen.'.tr;
    if (r.total >= meta) return 'Ya llegaste a los ${cifraNutriente(meta)} $u del día.'.tr;
    return 'Te faltan ${cifraNutriente(meta - r.total)} $u para llegar a ${cifraNutriente(meta)}.'.tr;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final n = widget.r.nutriente;
    final catalogo = ref.watch(catalogoProvider).value;
    final evitados = {...?ref.watch(preferenciasProvider).value?.keys};
    final meta = _cuidado ? null : widget.r.meta.valor;
    final conOrden = !_cuidado && widget.r.meta.tipo == TipoMeta.alcanzar;
    final lista = catalogo == null
        ? const <Sugerencia>[]
        : sugerirAlimentos(n, catalogo,
            meta: meta, tope: widget.r.meta.maximo, evitados: evitados, orden: _orden, paraSumar: conOrden);
    final color = _cuidado ? esquema.error : colorDeNutriente(n, tema.brightness);
    final elegir = widget.delDia && !_cuidado;
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, control) => ListView(
        controller: control,
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(n.nombre, style: tema.textTheme.headlineSmall),
                const SizedBox(height: 6),
                Text(_situacion(), style: tema.textTheme.bodyLarge),
                if (elegir) ...[
                  const SizedBox(height: 4),
                  Text('Tocá un alimento para anotarlo en el día.'.tr, style: secundario),
                ],
              ],
            ),
          ),
          if (conOrden)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final (orden, texto) in [
                    (OrdenSugerencias.masAporta, 'Más aporta'.tr),
                    (OrdenSugerencias.masBarato, 'Más barato'.tr),
                    // Buscar energía con pocas calorías no tiene sentido.
                    if (n.clave != 'energia') (OrdenSugerencias.menosKcal, 'Menos calorías'.tr),
                  ])
                    ChoiceChip(
                      label: Text(texto),
                      selected: _orden == orden,
                      onSelected: (_) => setState(() => _orden = orden),
                    ),
                ],
              ),
            )
          else
            const SizedBox(height: 12),
          if (catalogo != null && lista.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text('No hay alimentos que aporten bastante en una porción.'.tr, style: secundario),
            ),
          for (final s in lista)
            ListTile(
              key: Key('sugerencia-${s.alimento.id}'),
              onTap: elegir ? () => Navigator.of(context).pop(s) : null,
              title: Text(s.alimento.nombre),
              subtitle: Text(
                [
                  '${cantidadLegible(s.porcion)} ${s.alimento.unidad}',
                  if (n.clave != 'energia') '${s.kcal.round()} kcal',
                  if (s.costo case final c?) pesosDetalle(c),
                ].join(' · '),
                style: secundario?.copyWith(fontFeatures: cifras),
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${cifraNutriente(s.aporte)} ${n.unidad}',
                    style: tema.textTheme.titleSmall?.copyWith(color: color, fontFeatures: cifras),
                  ),
                  if (meta != null && meta > 0)
                    Text(
                      '${(s.aporte / meta * 100).round()} % del día'.tr,
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: esquema.onSurfaceVariant,
                        fontFeatures: cifras,
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Text(
              'Cada cifra es de una porción común. Los cereales, las legumbres y las carnes '
              'están en crudo. No mostramos lo que marcaste que no comés.'.tr,
              style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

/// Abre las sugerencias sin elegir nada: para una receta o un promedio.
void verSugerencias(BuildContext context, ResultadoNutriente r) => mostrarSugerencias(context, r);
