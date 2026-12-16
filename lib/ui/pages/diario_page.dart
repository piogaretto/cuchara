import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/dia.dart';
import '../../models/diario.dart';
import '../../state/providers.dart';
import 'informe_semanal_page.dart';
import 'mi_dia_page.dart';
import '../widgets/hoja.dart';
import '../../l10n/traducir.dart';

class _EditorDiario implements EditorDia {
  const _EditorDiario(this.n, this.fecha);

  final DiarioNotifier n;
  final String fecha;

  @override
  Future<void> agregar(EntradaDia e) => n.agregar(fecha, e);

  @override
  Future<void> reemplazar(int i, EntradaDia e) => n.reemplazar(fecha, i, e);

  @override
  Future<void> quitar(int i) => n.quitar(fecha, i);
}

/// El diario: lo que se comió de verdad, anotado día por día. Es opcional;
/// sirve para sacar promedios cuando no se come lo mismo todos los días.
class DiarioPage extends ConsumerStatefulWidget {
  const DiarioPage({super.key, required this.alIrAPerfil});

  final VoidCallback alIrAPerfil;

  @override
  ConsumerState<DiarioPage> createState() => _DiarioPageState();
}

class _DiarioPageState extends ConsumerState<DiarioPage> {
  late DateTime _fecha = ref.read(hoyProvider);

  void _mover(int dias) => setState(() => _fecha = DateTime(_fecha.year, _fecha.month, _fecha.day + dias));

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final hoy = ref.watch(hoyProvider);
    final clave = claveFecha(_fecha);
    final entradas = ref.watch(diarioProvider).value?[clave] ?? const <EntradaDia>[];
    final plan = ref.watch(diaProvider).value ?? const <EntradaDia>[];
    final notifier = ref.read(diarioProvider.notifier);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: Text('Diario'.tr),
            actions: [
              TextButton.icon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => InformeSemanalPage(semana: inicioDeSemana(_fecha), alIrAPerfil: widget.alIrAPerfil),
                )),
                icon: const Icon(Icons.insights_outlined),
                label: Text('Informe semanal'.tr),
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Día anterior'.tr,
                    onPressed: () => _mover(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      fechaLegible(_fecha, hoy),
                      textAlign: TextAlign.center,
                      style: tema.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Día siguiente'.tr,
                    onPressed: _fecha.isBefore(hoy) ? () => _mover(1) : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
          ),
          if (entradas.isEmpty && plan.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => notifier.agregarVarias(clave, plan),
                    icon: const Icon(Icons.content_copy_outlined),
                    label: Text('Anotar lo de Mi día'.tr),
                  ),
                ),
              ),
            ),
          ...contenidoDelDia(
            context,
            ref,
            entradas: entradas,
            consumos: ref.watch(consumosDelDiarioProvider(clave)).value,
            analisis: ref.watch(analisisDiarioProvider(clave)),
            editor: _EditorDiario(notifier, clave),
            alIrAPerfil: widget.alIrAPerfil,
            textoVacio: 'Anotá lo que comiste este día. Con varios días anotados, el informe '
                'semanal te muestra el promedio de cada nutriente.'.tr,
          ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
          const FinSeguro(),
        ],
      ),
    );
  }
}
