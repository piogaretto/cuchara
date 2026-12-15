import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/ajustador_receta.dart';
import '../../logic/calculo_calorico.dart';
import '../../state/providers.dart';
import '../widgets/tarjeta_receta.dart';
import 'detalle_receta_page.dart';

class ParaVosPage extends ConsumerWidget {
  const ParaVosPage({super.key, required this.alIrAPerfil});

  final VoidCallback alIrAPerfil;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perfil = ref.watch(perfilProvider);
    final recetas = ref.watch(recetasParaVosProvider);

    return perfil.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (perfil) {
        if (perfil == null) {
          return _SinPerfil(alIrAPerfil: alIrAPerfil);
        }
        return recetas.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (lista) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Para vos', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 4),
              Text(
                'Meta: ${metaDiaria(perfil).round()} kcal por día '
                '(${perfil.objetivo.etiqueta.toLowerCase()})',
              ),
              const SizedBox(height: 16),
              for (final ajustada in lista)
                TarjetaReceta(
                  receta: ajustada.receta,
                  kcal: ajustada.kcal,
                  detalle: _resumen(ajustada),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => DetalleRecetaPage(
                      receta: ajustada.receta,
                      ajustada: ajustada,
                    ),
                  )),
                ),
            ],
          ),
        );
      },
    );
  }

  String _resumen(RecetaAjustada a) {
    final meta = 'Meta ${a.meta.round()} kcal';
    if (!a.fueAjustada) return '$meta · receta original';
    final cambio = a.kcal < a.kcalOriginal ? 'más liviana' : 'más abundante';
    final aviso = a.alcanzoMeta ? '' : ' · lo más cerca posible';
    return '$meta · ajustada, $cambio (antes ${a.kcalOriginal.round()})$aviso';
  }
}

class _SinPerfil extends StatelessWidget {
  const _SinPerfil({required this.alIrAPerfil});

  final VoidCallback alIrAPerfil;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.tune, size: 48),
            const SizedBox(height: 16),
            const Text(
              'Contanos tu gasto diario y tu objetivo para adaptar las recetas a vos.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: alIrAPerfil, child: const Text('Completar perfil')),
          ],
        ),
      ),
    );
  }
}
