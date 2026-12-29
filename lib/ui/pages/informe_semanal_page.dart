import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/analisis_dia.dart';
import '../../logic/informe_semanal.dart';
import '../../models/diario.dart';
import '../../models/pais.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import 'mi_dia_page.dart';
import '../widgets/hoja.dart';
import '../../l10n/traducir.dart';

/// Promedios de la semana del diario: calorías de cada día y cuánto se
/// cubrió, en promedio, de cada nutriente.
class InformeSemanalPage extends ConsumerStatefulWidget {
  const InformeSemanalPage({super.key, required this.semana, required this.alIrAPerfil});

  /// El lunes de la semana que se muestra al abrir.
  final DateTime semana;
  final VoidCallback alIrAPerfil;

  @override
  ConsumerState<InformeSemanalPage> createState() => _InformeSemanalPageState();
}

class _InformeSemanalPageState extends ConsumerState<InformeSemanalPage> {
  late DateTime _lunes = widget.semana;

  void _mover(int semanas) => setState(() => _lunes = DateTime(_lunes.year, _lunes.month, _lunes.day + 7 * semanas));

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final hoy = ref.watch(hoyProvider);
    final informe = ref.watch(informeSemanalProvider(claveFecha(_lunes)));
    final perfil = ref.watch(perfilProvider).value;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: Text('Informe semanal'.tr),
            actions: [
              if (informe.value case final i? when i.diasRegistrados > 0)
                IconButton(
                  tooltip: 'Copiar informe'.tr,
                  icon: const Icon(Icons.copy_all_outlined),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: informeEnTexto(i, _lunes)));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Informe copiado'.tr)));
                    }
                  },
                ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Semana anterior'.tr,
                    onPressed: () => _mover(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(semanaLegible(_lunes), textAlign: TextAlign.center, style: tema.textTheme.titleLarge),
                  ),
                  IconButton(
                    tooltip: 'Semana siguiente'.tr,
                    onPressed: inicioDeSemana(hoy).isAfter(_lunes) ? () => _mover(1) : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
          ),
          ...switch (informe) {
            AsyncData(value: null) => [
              SliverToBoxAdapter(
                child: FaltaPerfil(perfil: perfil, alIrAPerfil: widget.alIrAPerfil),
              ),
            ],
            AsyncData(value: final InformeSemanal i) when i.diasRegistrados == 0 => [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Text(
                    'Esta semana no tiene días anotados en el diario.'.tr,
                    style: tema.textTheme.bodyLarge?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                  ),
                ),
              ),
            ],
            AsyncData(value: final InformeSemanal i) => [
              SliverToBoxAdapter(child: _Resumen(i)),
              SliverToBoxAdapter(child: _GraficoKcal(i)),
              SliverToBoxAdapter(child: _Destacados(i)),
              ...seccionesDeNutrientes(
                context,
                i.promedios,
                notaExtra:
                    'Promedio por día de los ${i.diasRegistrados} días anotados; '
                    'los días sin nada anotado no cuentan.'.tr,
              ),
            ],
            AsyncError() => [
              SliverToBoxAdapter(
                child: Padding(padding: EdgeInsets.all(20), child: Text('No pudimos armar el informe.'.tr)),
              ),
            ],
            _ => [const SliverToBoxAdapter(child: SizedBox.shrink())],
          },
          const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
          const FinSeguro(),
        ],
      ),
    );
  }
}

class _Resumen extends StatelessWidget {
  const _Resumen(this.i);

  final InformeSemanal i;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    Widget dato(String valor, String etiqueta) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            valor,
            style: tema.textTheme.headlineMedium?.copyWith(color: esquema.primary, fontFeatures: cifras),
          ),
          Text(etiqueta, style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant)),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Row(
        children: [
          dato('${i.diasRegistrados} de 7'.tr, 'días anotados'.tr),
          dato('${i.kcalPromedio.round()}', 'kcal por día, en promedio\n(meta ${i.metaKcal.round()})'.tr),
        ],
      ),
    );
  }
}

/// Una columna por día: las kcal contra la meta, que es la línea punteada.
class _GraficoKcal extends StatelessWidget {
  const _GraficoKcal(this.i);

  final InformeSemanal i;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    const alto = 120.0;
    final tope = [i.metaKcal * 1.25, for (final d in i.dias) d.kcal].reduce((a, b) => a > b ? a : b);
    final yMeta = alto * i.metaKcal / tope;
    return Semantics(
      label: 'Calorías de cada día'.tr,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
        child: Column(
          children: [
            SizedBox(
              height: alto,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: yMeta,
                    child: Container(height: 1.5, color: esquema.outline),
                  ),
                  Positioned(
                    right: 0,
                    bottom: yMeta + 4,
                    child: Text('meta'.tr, style: tema.textTheme.labelSmall?.copyWith(color: esquema.onSurfaceVariant)),
                  ),
                  Positioned.fill(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final d in i.dias)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Container(
                                height: d.registrado ? (alto * d.kcal / tope).clamp(3.0, alto) : 3,
                                decoration: BoxDecoration(
                                  color: d.registrado ? esquema.primary : esquema.surfaceContainerHighest,
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final d in i.dias)
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          diaCorto(d.fecha),
                          style: tema.textTheme.labelMedium?.copyWith(color: esquema.onSurfaceVariant),
                        ),
                        Text(
                          d.registrado ? '${d.kcal.round()}' : '–',
                          style: tema.textTheme.labelSmall?.copyWith(fontFeatures: cifras),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Lo que más faltó y lo que se pasó: lo primero que conviene mirar.
class _Destacados extends StatelessWidget {
  const _Destacados(this.i);

  final InformeSemanal i;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final faltan = i.faltantes();
    final excesos = i.excesos();
    if (faltan.isEmpty && excesos.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
        child: Text(
          'Llegaste a más del 70 % de todo y no te pasaste de ningún límite.'.tr,
          style: tema.textTheme.titleMedium,
        ),
      );
    }
    Widget bloque(String titulo, IconData icono, Color color, List<ResultadoNutriente> rs) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icono, size: 20, color: color),
              const SizedBox(width: 8),
              Text(titulo, style: tema.textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in rs)
                Chip(
                  label: Text(
                    r.fraccion == null
                        ? '${r.nutriente.nombre} ${r.total.toStringAsFixed(1).replaceAll('.', paisActual.decimal)} ${r.nutriente.unidad}'
                        : '${r.nutriente.nombre} ${(r.fraccion! * 100).round()} %',
                    style: const TextStyle(fontFeatures: cifras),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (faltan.isNotEmpty) bloque('Te faltó'.tr, Icons.trending_down, esquema.primary, faltan),
        if (excesos.isNotEmpty) bloque('Te pasaste'.tr, Icons.warning_amber_outlined, esquema.error, excesos),
      ],
    );
  }
}

/// El informe en texto, para pegarlo en un mensaje o una nota.
String informeEnTexto(InformeSemanal i, DateTime lunes) {
  String pct(ResultadoNutriente r) => r.fraccion == null ? '' : ' (${(r.fraccion! * 100).round()} %)';
  final lineas = [
    'Informe semanal de Cuchara: ${semanaLegible(lunes)}'.tr,
    '${i.diasRegistrados} de 7 días anotados. Promedio: ${i.kcalPromedio.round()} kcal por día (meta ${i.metaKcal.round()}).'.tr,
    for (final d in i.dias)
      '${diaCorto(d.fecha)} ${d.fecha.day}: ${d.registrado ? '${d.kcal.round()} kcal' : 'sin anotar'.tr}',
    if (i.faltantes().isNotEmpty) 'Te faltó: ${i.faltantes().map((r) => '${r.nutriente.nombre}${pct(r)}').join(', ')}.'.tr,
    if (i.excesos().isNotEmpty) 'Te pasaste: ${i.excesos().map((r) => '${r.nutriente.nombre}${pct(r)}').join(', ')}.'.tr,
    '',
    'Promedio por día de cada nutriente:'.tr,
    for (final r in i.promedios)
      '${r.nutriente.nombre}: ${r.total.toStringAsFixed(r.total >= 10 ? 0 : 1)} ${r.nutriente.unidad}${pct(r)}',
  ];
  return lineas.join('\n');
}
