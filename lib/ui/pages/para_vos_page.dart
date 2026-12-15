import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/ajustador_receta.dart';
import '../../logic/calculo_calorico.dart';
import '../../logic/presupuesto.dart';
import '../../logic/texto.dart';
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
    final recetas = ref.watch(paraVosProvider);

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
      (AsyncData(value: final Perfil p), AsyncData(value: final ResultadoParaVos r)) =>
        _Lista(perfil: p, resultado: r, alIrAPerfil: alIrAPerfil),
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
  const _Lista({required this.perfil, required this.resultado, required this.alIrAPerfil});

  final Perfil perfil;
  final ResultadoParaVos resultado;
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
                  if (presupuestoDiario(perfil) case final d?)
                    TextSpan(
                      text: ' · ${pesos(d)} por día',
                      style: const TextStyle(fontFeatures: cifras),
                    ),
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
    for (final a in resultado.recetas) {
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
        detalleDestacado: a.fueAjustada || (a.personalizacion?.fuePersonalizada ?? false),
        kcal: a.kcal,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => DetalleRecetaPage(
            receta: a.personalizacion?.original ?? a.receta,
            desdeParaVos: true,
          ),
        )),
      ));
    }
    if (resultado.ocultas.isNotEmpty) {
      final n = resultado.ocultas.length;
      final alimentos = <String>{
        for (final o in resultado.ocultas)
          for (final i in o.bloqueantes) minuscula(i.nombre),
      }.toList();
      hijos.add(Padding(
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 0),
        child: Text(
          n == 1
              ? 'Una receta no aparece porque lleva ${enumerar(alimentos)}, que no comés.'
              : '$n recetas no aparecen porque llevan ${enumerar(alimentos)}, que no comés.',
          style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ));
      hijos.add(Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton(onPressed: alIrAPerfil, child: const Text('Ver alimentos que evitás')),
        ),
      ));
    }
    if (resultado.recetas.isEmpty) {
      hijos.add(Padding(
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 0),
        child: Text('No quedan recetas con lo que comés. Probá elegir reemplazos.',
            style: tema.textTheme.titleMedium),
      ));
    }
    return SliverList.list(children: hijos);
  }

  String _detalle(RecetaAjustada a) {
    final partes = [
      if (a.personalizacion?.fuePersonalizada ?? false) a.personalizacion!.resumen,
      if (a.fueAjustada) a.resumenCambios,
    ];
    final costo = a.excedePresupuesto
        ? '${pesos(a.costo)}, más de lo que querés gastar'
        : pesos(a.costo);
    if (partes.isEmpty) return '$costo · Tal cual la receta original';
    final cambios = partes.join('; ');
    final texto = '$costo · ${cambios[0].toUpperCase()}${cambios.substring(1)}';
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
