import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/compartir.dart';
import '../../l10n/traducir.dart';
import '../../logic/analisis_dia.dart';
import '../../logic/lista_compras.dart';
import '../../logic/plan.dart';
import '../../logic/presupuesto.dart';
import '../../models/diario.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import '../widgets/comunes.dart';
import '../widgets/guardar_receta.dart';
import '../widgets/hoja.dart';
import 'plan_page.dart';

/// Lo que hay que comprar para comer lo que la persona guardó para el día,
/// para uno o varios días iguales. Lo que ya comió hoy no se compra para hoy,
/// pero sí para los días que siguen. Junta cada
/// alimento de todas las recetas, lo ordena por pasillo y dice cuánto sale.
/// Lo que ya está en casa se tilda y deja de sumar.
class ListaComprasPage extends ConsumerStatefulWidget {
  const ListaComprasPage({super.key, this.dias = 1});

  final int dias;

  @override
  ConsumerState<ListaComprasPage> createState() => _ListaComprasPageState();
}

class _ListaComprasPageState extends ConsumerState<ListaComprasPage> {
  late int _dias = widget.dias;

  static const _opciones = [1, 3, 7, 30];

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final consumos = ref.watch(consumosParaComprarProvider);
    final tengo = ref.watch(tengoProvider).value ?? const <String>{};
    final hoy = ref.watch(hoyProvider);
    final plan = ref.watch(consumosDelPlanProvider).value ?? const {};
    // Los días de la compra, sin hoy: el plan llega a una semana.
    final dias = [for (final d in diasDesde(hoy, min(_dias, diasDelPlan)).skip(1)) claveFecha(d)];
    final conPlan = dias.any((d) => plan[d]?.isNotEmpty ?? false);
    final sinPlanificar = dias.where((d) => plan[d]?.isEmpty ?? true).length;
    final items = consumos.whenData((c) {
      if (!conPlan) return armarListaCompras(c.guardadas, yaComidas: c.comidas, dias: _dias);
      // Para un mes, la semana planificada las veces que entra.
      final veces = _dias > diasDelPlan ? _dias / diasDelPlan : 1.0;
      return armarListaCompras(
        [
          for (final comida in [...c.guardadas, for (final d in dias) ...?plan[d]])
            [for (final x in comida) Consumo(x.alimento, x.cantidad * veces)],
        ],
        dias: _dias,
        planificados: true,
      );
    }).value;
    final faltan = items?.where((i) => !tengo.contains(i.alimento.id)).toList() ?? const [];
    final total = faltan.fold<double>(0, (s, i) => s + i.costo);
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant);

    Future<void> copiar() async {
      await Clipboard.setData(ClipboardData(text: listaComoTexto(items ?? const [], tengo: tengo)));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Lista copiada. Pegala en WhatsApp o en tus notas.'.tr)));
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: Text('Lista de compras'.tr),
            actions: [
              if (items != null && items.isNotEmpty) ...[
                IconButton(
                  tooltip: 'Compartir lista'.tr,
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () => ref.read(compartirProvider)(
                    listaComoTexto(items, tengo: tengo),
                    asunto: 'Lista de compras'.tr,
                  ),
                ),
                IconButton(tooltip: 'Copiar lista'.tr, icon: const Icon(Icons.copy_all_outlined), onPressed: copiar),
              ],
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    conPlan
                        ? 'Todo lo que lleva tu semana planificada, junto y por pasillo.'.tr
                        : _dias == 1
                        ? 'Todo lo que llevan las recetas que guardaste, junto y por pasillo. Lo que ya comiste no se suma.'.tr
                        : 'Todo lo que lleva tu día, junto y por pasillo. Lo que ya comiste hoy se suma solo para los días que siguen.'.tr,
                    style: secundario,
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<int>(
                    segments: [
                      for (final d in _opciones)
                        ButtonSegment(
                          value: d,
                          label: Text(switch (d) {
                            1 => 'Hoy'.tr,
                            7 => 'Semana'.tr,
                            30 => 'Mes'.tr,
                            _ => '$d días'.tr,
                          }),
                        ),
                    ],
                    selected: {_dias},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) => setState(() => _dias = s.first),
                  ),
                  if (_dias > 1) ...[
                    const SizedBox(height: 8),
                    Text(
                      !conPlan
                          ? 'Para comer lo mismo $_dias días.'.tr
                          : [
                              if (_dias > diasDelPlan) 'Repitiendo tu semana todo el mes.'.tr,
                              if (sinPlanificar == 1) 'Hay 1 día sin nada elegido.'.tr,
                              if (sinPlanificar > 1) 'Hay $sinPlanificar días sin nada elegido.'.tr,
                              if (_dias <= diasDelPlan && sinPlanificar == 0) 'Con lo que elegiste para cada día.'.tr,
                            ].join(' '),
                      style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                    ),
                    if (!conPlan || sinPlanificar > 0)
                      TextButton.icon(
                        onPressed: () => abrirPlan(context),
                        icon: const Icon(Icons.calendar_month_outlined),
                        label: Text(conPlan ? 'Completar tu semana'.tr : 'Elegir algo distinto para cada día'.tr),
                      ),
                  ],
                ],
              ),
            ),
          ),
          if (items == null)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          else if (items.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 32, 20, 0),
                child: Text(
                  'Todavía no hay nada para comprar. Guardá recetas desde Para vos y acá aparece '
                          'lo que hace falta.'
                      .tr,
                  style: secundario,
                ),
              ),
            )
          else ...[
            SliverToBoxAdapter(
              child: _Total(total: total, faltan: faltan.length, todos: items.length),
            ),
            if (faltan.any((i) => i.venceAntes))
              SliverToBoxAdapter(child: _AvisoVencen(faltan.where((i) => i.venceAntes).length)),
            for (final p in Pasillo.values)
              if (items.any((i) => i.pasillo == p)) ...[
                SliverToBoxAdapter(child: EncabezadoSeccion(p.etiqueta)),
                SliverList.list(
                  children: [
                    for (final i in items.where((i) => i.pasillo == p))
                      _Fila(
                        item: i,
                        tengo: tengo.contains(i.alimento.id),
                        alTocar: () {
                          HapticFeedback.selectionClick();
                          ref.read(tengoProvider.notifier).alternar(i.alimento.id);
                        },
                      ),
                  ],
                ),
              ],
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tildá lo que ya tenés en casa y deja de sumar. Las cantidades están '
                              'redondeadas hacia arriba y los precios son los de referencia o los tuyos.'
                          .tr,
                      style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                    ),
                    if (tengo.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () => ref.read(tengoProvider.notifier).vaciar(),
                        icon: const Icon(Icons.restart_alt),
                        label: Text('Empezar otra compra'.tr),
                      ),
                      Text(
                        'Destilda todo. Si pasa una semana sin que tildes nada, empieza de cero sola.'.tr,
                        style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
          const FinSeguro(),
        ],
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.total, required this.faltan, required this.todos});

  final double total;
  final int faltan;
  final int todos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: DecoratedBox(
        decoration: BoxDecoration(color: tema.colorScheme.secondaryContainer, borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Row(
            children: [
              Icon(Icons.shopping_basket_outlined, color: tema.colorScheme.onSecondaryContainer),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      faltan == todos
                          ? (todos == 1 ? '1 cosa para comprar'.tr : '$todos cosas para comprar'.tr)
                          : 'Te faltan $faltan de $todos'.tr,
                      style: tema.textTheme.titleMedium?.copyWith(color: tema.colorScheme.onSecondaryContainer),
                    ),
                    Text(
                      'Total aproximado'.tr,
                      style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSecondaryContainer),
                    ),
                  ],
                ),
              ),
              Text(
                pesos(total),
                style: tema.textTheme.headlineSmall?.copyWith(
                  color: tema.colorScheme.onSecondaryContainer,
                  fontFeatures: cifras,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Avisa que algunas cosas no aguantan hasta el final de la compra.
class _AvisoVencen extends StatelessWidget {
  const _AvisoVencen(this.cuantas);

  final int cuantas;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: DecoratedBox(
        decoration: BoxDecoration(color: tema.colorScheme.errorContainer, borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.schedule, color: tema.colorScheme.onErrorContainer),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  cuantas == 1
                      ? '1 cosa vence antes. Abajo te decimos cómo comprarla para que no se eche a perder.'.tr
                      : '$cuantas cosas vencen antes. Abajo te decimos cómo comprarlas para que no se echen a perder.'
                            .tr,
                  style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onErrorContainer),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.item, required this.tengo, required this.alTocar});

  final ItemCompra item;
  final bool tengo;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final apagado = tema.colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: alTocar,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 20, 4),
        child: Row(
          children: [
            Checkbox(value: tengo, onChanged: (_) => alTocar()),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.alimento.nombre,
                    style: tema.textTheme.titleMedium?.copyWith(
                      decoration: tengo ? TextDecoration.lineThrough : null,
                      color: tengo ? apagado : null,
                    ),
                  ),
                  Text(
                    item.cantidadTexto,
                    style: tema.textTheme.bodyMedium?.copyWith(color: apagado, fontFeatures: cifras),
                  ),
                  if (item.aviso != null && !tengo)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: Icon(Icons.schedule, size: 16, color: tema.colorScheme.error),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              item.aviso!,
                              style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.error),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (item.tienePrecio)
              Text(
                pesosDetalle(item.costo),
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: apagado,
                  fontFeatures: cifras,
                  decoration: tengo ? TextDecoration.lineThrough : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
