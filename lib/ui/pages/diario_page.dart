import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/dia.dart';
import '../../models/diario.dart';
import '../../state/providers.dart';
import 'informe_semanal_page.dart';
import 'mi_dia_page.dart';
import '../widgets/gasto_real.dart';
import '../widgets/calendario.dart';
import '../widgets/hoja.dart';
import '../../l10n/traducir.dart';

/// El diario: lo que se comió, día por día. Hoy es lo mismo que Mi día;
/// acá se pueden ver y corregir los días anteriores y sacar el informe.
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
    final notifier = ref.read(diarioProvider.notifier);

    Future<void> elegir() async {
      final d = await elegirDia(
        context,
        elegido: _fecha,
        hoy: hoy,
        marcados: {
          for (final e in (ref.read(diarioProvider).value ?? const <String, List<EntradaDia>>{}).entries)
            if (e.value.isNotEmpty) e.key,
        },
      );
      if (d != null && mounted) setState(() => _fecha = d);
    }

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
                    child: Center(
                      child: TextButton.icon(
                        onPressed: elegir,
                        iconAlignment: IconAlignment.end,
                        icon: const Icon(Icons.calendar_month_outlined),
                        label: Text(fechaLegible(_fecha, hoy), style: tema.textTheme.titleLarge),
                      ),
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
          SliverToBoxAdapter(child: PreguntaDia(_fecha, padding: const EdgeInsets.fromLTRB(16, 0, 16, 12))),
          ...contenidoDelDia(
            context,
            ref,
            entradas: entradas,
            consumos: ref.watch(consumosDelDiarioProvider(clave)).value,
            analisis: ref.watch(analisisDiarioProvider(clave)),
            editor: EditorDiario(notifier, clave, esHoy: _fecha == hoy),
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
