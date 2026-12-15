import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/ajustador_receta.dart';
import '../../logic/calculo_calorico.dart';
import '../../models/perfil.dart';
import '../../models/receta.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import '../widgets/comunes.dart';
import 'detalle_receta_page.dart';

class ParaVosPage extends ConsumerWidget {
  const ParaVosPage({super.key, required this.alIrAPerfil});

  final VoidCallback alIrAPerfil;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perfil = ref.watch(perfilProvider);
    final recetas = ref.watch(recetasParaVosProvider);

    final Widget cuerpo = switch ((perfil, recetas)) {
      (AsyncError(), _) || (_, AsyncError()) => SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorConReintento(
            mensaje: 'No pudimos cargar tus recetas.',
            onReintentar: () {
              ref.invalidate(recetasProvider);
              ref.invalidate(perfilProvider);
            },
          ),
        ),
      (AsyncData(value: null), _) => SliverFillRemaining(
          hasScrollBody: false,
          child: _SinPerfil(alIrAPerfil: alIrAPerfil),
        ),
      (AsyncData(value: final Perfil p), AsyncData(value: final lista)) =>
        _Lista(perfil: p, recetas: lista, alIrAPerfil: alIrAPerfil),
      _ => const SliverFillRemaining(
          child: Center(child: CircularProgressIndicator()),
        ),
    };

    return CustomScrollView(
      slivers: [
        const SliverAppBar.large(title: Text('Para vos')),
        cuerpo,
        const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
      ],
    );
  }
}

class _Lista extends StatelessWidget {
  const _Lista({required this.perfil, required this.recetas, required this.alIrAPerfil});

  final Perfil perfil;
  final List<RecetaAjustada> recetas;
  final VoidCallback alIrAPerfil;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final hijos = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
        child: Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  const TextSpan(text: 'Tu día: '),
                  TextSpan(
                    text: '${metaDiaria(perfil).round()} kcal',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: cifras),
                  ),
                  TextSpan(text: ' · ${perfil.objetivo.etiqueta.toLowerCase()}'),
                ]),
                style: tema.textTheme.bodyLarge,
              ),
            ),
            TextButton(onPressed: alIrAPerfil, child: const Text('Cambiar')),
          ],
        ),
      ),
    ];

    TipoComida? actual;
    for (final a in recetas) {
      if (a.receta.tipoComida != actual) {
        actual = a.receta.tipoComida;
        hijos.add(EncabezadoSeccion(
          actual.etiqueta,
          extra: 'meta ${a.meta.round()} kcal',
        ));
      }
      hijos.add(FilaReceta(
        titulo: a.receta.titulo,
        detalle: _detalle(a),
        detalleDestacado: a.fueAjustada,
        kcal: a.kcal,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => DetalleRecetaPage(receta: a.receta, ajustada: a),
        )),
      ));
    }
    return SliverList.list(children: hijos);
  }

  String _detalle(RecetaAjustada a) {
    if (!a.fueAjustada) return 'Tal cual la receta original';
    final cambios = a.resumenCambios;
    final texto = cambios[0].toUpperCase() + cambios.substring(1);
    return a.alcanzoMeta ? texto : '$texto. Es lo más cerca que llega de tu meta.';
  }
}

class _SinPerfil extends StatelessWidget {
  const _SinPerfil({required this.alIrAPerfil});

  final VoidCallback alIrAPerfil;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Las recetas se adaptan a cuánto gastás y a tu objetivo.',
            style: tema.textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Cargá esos dos datos y acá vas a ver cada receta con las cantidades '
            'justas para vos: menos arroz si estás bajando de peso, más si estás '
            'entrenando fuerte.',
            style: tema.textTheme.bodyLarge?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: alIrAPerfil, child: const Text('Cargar mis datos')),
        ],
      ),
    );
  }
}
