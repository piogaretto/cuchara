import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/health_connect.dart';
import '../../models/diario.dart';
import '../../state/entrenamientos.dart';
import '../../state/peso.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import '../widgets/comunes.dart';
import '../widgets/hoja.dart';
import '../widgets/peso.dart';
import '../../l10n/traducir.dart';

/// Todo el peso: la gráfica con más tiempo, las pesadas una por una y de
/// dónde sale cada una, y los interruptores del ajuste y de Health Connect.
class PesoPage extends ConsumerStatefulWidget {
  const PesoPage({super.key});

  @override
  ConsumerState<PesoPage> createState() => _PesoPageState();
}

enum _Rango {
  mes('1 mes', 30),
  tres('3 meses', 91),
  anio('1 año', 365);

  const _Rango(this._etiqueta, this.dias);
  final String _etiqueta;
  String get etiqueta => _etiqueta.tr;
  final int dias;
}

class _PesoPageState extends ConsumerState<PesoPage> {
  _Rango _rango = _Rango.mes;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final resumen = ref.watch(resumenPesoProvider).value;
    final ajuste = ref.watch(ajustePesoProvider).value;
    final hoy = ref.watch(hoyProvider);
    final estadoHc = ref.watch(estadoHealthConnectProvider).value;
    final hayHc = estadoHc == EstadoHealthConnect.sinPermiso || estadoHc == EstadoHealthConnect.conPermiso;
    final hcListo = ref.watch(pesoHealthConnectListoProvider).value ?? false;
    final secundario = tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => mostrarAnotarPeso(context, ref),
        icon: const Icon(Icons.add),
        label: Text('Anotar peso'.tr),
      ),
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: Text('Tu peso'.tr)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            sliver: SliverList.list(
              children: [
                if (resumen != null)
                  Bloque(
                    titulo: 'Tendencia'.tr,
                    icono: Icons.show_chart,
                    children: [
                      SegmentedButton<_Rango>(
                        showSelectedIcon: false,
                        segments: [for (final r in _Rango.values) ButtonSegment(value: r, label: Text(r.etiqueta))],
                        selected: {_rango},
                        onSelectionChanged: (s) => setState(() => _rango = s.first),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 200,
                        child: GraficaPeso(
                          resumen: resumen,
                          desde: DateTime(hoy.year, hoy.month, hoy.day - _rango.dias),
                          hasta: hoy,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Los puntos son tus pesadas y la línea, la tendencia: un promedio que no salta con el '
                        'agua, la sal o lo que comiste ayer. Es la que usamos para tu meta.'.tr,
                        style: secundario,
                      ),
                    ],
                  ),
                Bloque(
                  titulo: 'Tu meta según tu peso'.tr,
                  icono: Icons.tune,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Ajustar mi meta sola'.tr),
                      subtitle: Text('Una vez por semana, según el ritmo al que bajás o subís.'.tr),
                      value: ajuste?.activo ?? true,
                      onChanged: ajuste == null
                          ? null
                          : (v) async {
                              await ref.read(ajustePesoProvider.notifier).poner(ajuste.copiar(activo: v));
                              await revisarPeso(ref);
                            },
                    ),
                    const EstadoAjuste(),
                    const SizedBox(height: 8),
                    Text(
                      'Corregimos la mitad de la diferencia por semana, hasta 500 kcal en total, y nunca te '
                      'dejamos por debajo de 1200 kcal en un día sin entrenar.'.tr,
                      style: secundario,
                    ),
                  ],
                ),
                if (hayHc)
                  Bloque(
                    titulo: 'Health Connect',
                    icono: Icons.favorite_outline,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Traer mi peso'.tr),
                        subtitle: Text('De tu balanza, Samsung Health u otra app que lo comparta.'.tr),
                        value: hcListo,
                        onChanged: (v) => activarPesoHealthConnect(context, ref, v),
                      ),
                      Text(
                        'Si un día anotás a mano, vale lo tuyo. Si la balanza anotó varias veces, la primera.'.tr,
                        style: secundario,
                      ),
                    ],
                  ),
                if (resumen != null)
                  Bloque(
                    titulo: 'Pesadas'.tr,
                    icono: Icons.list,
                    children: [
                      for (final r in resumen.pesadas.reversed.take(60))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(kgLegible(r.kg), style: const TextStyle(fontFeatures: cifras)),
                          subtitle: Text(
                            '${fechaLegible(r.fecha, hoy)} · ${r.aMano ? 'anotado a mano'.tr : nombreApp(r.origen!)}',
                          ),
                          trailing: r.aMano
                              ? IconButton(
                                  tooltip: 'Borrar'.tr,
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () async {
                                    await ref.read(pesosManualesProvider.notifier).borrar(r.fecha);
                                    await revisarPeso(ref);
                                  },
                                )
                              : null,
                        ),
                    ],
                  ),
                const SizedBox(height: 72),
              ],
            ),
          ),
          const FinSeguro(),
        ],
      ),
    );
  }
}
