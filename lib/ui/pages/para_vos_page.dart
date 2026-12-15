import 'dart:math';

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
import '../widgets/hoja_presupuesto.dart';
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

class _Lista extends ConsumerWidget {
  const _Lista({required this.perfil, required this.resultado, required this.alIrAPerfil});

  final Perfil perfil;
  final ResultadoParaVos resultado;
  final VoidCallback alIrAPerfil;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final guiaVista = ref.watch(guiaParaVosVistaProvider).value ?? true;

    // Las recetas vienen ordenadas por comida: se agrupan en bloques.
    final grupos = <TipoComida, List<RecetaAjustada>>{};
    for (final a in resultado.recetas) {
      grupos.putIfAbsent(a.receta.tipoComida, () => []).add(a);
    }

    final hijos = <Widget>[
      _ResumenDia(perfil: perfil, alIrAPerfil: alIrAPerfil),
      if (!guiaVista && resultado.recetas.isNotEmpty)
        _Guia(onCerrar: () => ref.read(guiaParaVosVistaProvider.notifier).cerrar()),
      for (final MapEntry(key: comida, value: recetas) in grupos.entries)
        _BloqueComida(comida: comida, recetas: recetas),
    ];

    if (resultado.ocultas.isNotEmpty) {
      final n = resultado.ocultas.length;
      final alimentos = <String>{
        for (final o in resultado.ocultas)
          for (final i in o.bloqueantes) minuscula(i.nombre),
      }.toList();
      hijos.add(Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 8, 0),
        child: Row(
          children: [
            Icon(Icons.visibility_off_outlined, size: 20, color: tema.colorScheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                n == 1
                    ? 'Una receta no aparece: lleva ${enumerar(alimentos)}.'
                    : '$n recetas no aparecen: llevan ${enumerar(alimentos)}.',
                style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ),
            TextButton(onPressed: alIrAPerfil, child: const Text('Ver')),
          ],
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
}

/// La meta del día en grande, con lo demás en una línea chica.
class _ResumenDia extends StatelessWidget {
  const _ResumenDia({required this.perfil, required this.alIrAPerfil});

  final Perfil perfil;
  final VoidCallback alIrAPerfil;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final diario = presupuestoDiario(perfil);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tu meta de hoy',
                    style: tema.textTheme.labelLarge?.copyWith(color: esquema.onSurfaceVariant)),
                Text(
                  '${metaDiaria(perfil).round()} kcal',
                  style: tema.textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1,
                    color: esquema.primary,
                    fontFeatures: cifras,
                  ),
                ),
                Text(
                  perfil.objetivo.etiqueta,
                  style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
                ),
                const SizedBox(height: 4),
                ActionChip(
                  avatar: const Icon(Icons.savings_outlined, size: 18),
                  label: Text(
                    diario == null
                        ? 'Sin límite de presupuesto'
                        : '${pesos(perfil.presupuestoMensual!)} al mes · ${pesos(diario)} por día',
                    style: const TextStyle(fontFeatures: cifras),
                  ),
                  onPressed: () => mostrarHojaPresupuesto(context),
                ),
              ],
            ),
          ),
          IconButton.filledTonal(
            onPressed: alIrAPerfil,
            tooltip: 'Cambiar',
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
    );
  }
}

/// Una sola explicación, la primera vez: después se cierra y no vuelve.
class _Guia extends StatelessWidget {
  const _Guia({required this.onCerrar});

  final VoidCallback onCerrar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Material(
        color: esquema.secondaryContainer,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(
            children: [
              Icon(Icons.auto_awesome_outlined, color: esquema.onSecondaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Cada receta ya viene con las cantidades para tu meta. Tocá una para cocinarla.',
                  style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSecondaryContainer),
                ),
              ),
              IconButton(
                onPressed: onCerrar,
                tooltip: 'Entendido',
                icon: Icon(Icons.close, color: esquema.onSecondaryContainer),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData iconoDeComida(TipoComida c) => switch (c) {
      TipoComida.desayuno => Icons.free_breakfast_outlined,
      TipoComida.almuerzo => Icons.lunch_dining_outlined,
      TipoComida.merienda => Icons.bakery_dining_outlined,
      TipoComida.cena => Icons.dinner_dining_outlined,
      TipoComida.snack => Icons.cookie_outlined,
    };

/// Una comida del día: encabezado con ícono y meta, y una sola receta.
/// Los dados sortean otra de las que encajan; la lista las muestra todas.
class _BloqueComida extends ConsumerWidget {
  const _BloqueComida({required this.comida, required this.recetas});

  final TipoComida comida;
  final List<RecetaAjustada> recetas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final elegidaId = ref.watch(eleccionesProvider).value?[comida.name];
    final indice = recetas.indexWhere((a) => a.receta.id == elegidaId).clamp(0, recetas.length - 1);
    final elegida = recetas[indice];
    final notifier = ref.read(eleccionesProvider.notifier);

    void sortear() {
      final otras = [for (final a in recetas) if (a != elegida) a];
      notifier.elegir(comida, otras[_azar.nextInt(otras.length)].receta.id);
    }

    Future<void> verOpciones() async {
      final id = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (context) => _Opciones(comida: comida, recetas: recetas, elegida: elegida),
      );
      if (id != null) await notifier.elegir(comida, id);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 0, 12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: esquema.primaryContainer,
                  foregroundColor: esquema.onPrimaryContainer,
                  child: Icon(iconoDeComida(comida), size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(comida.etiqueta, style: tema.textTheme.titleLarge),
                      Text(
                        'meta ${elegida.meta.round()} kcal',
                        style: tema.textTheme.bodySmall?.copyWith(
                          color: esquema.onSurfaceVariant,
                          fontFeatures: cifras,
                        ),
                      ),
                    ],
                  ),
                ),
                if (recetas.length > 1) ...[
                  IconButton(
                    tooltip: 'Otra opción',
                    onPressed: sortear,
                    icon: const Icon(Icons.casino_outlined),
                  ),
                  IconButton(
                    tooltip: 'Ver las ${recetas.length} opciones',
                    onPressed: verOpciones,
                    icon: const Icon(Icons.format_list_bulleted),
                  ),
                ],
              ],
            ),
          ),
          Material(
            color: esquema.surfaceContainerLow,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200),
              child: _FilaParaVos(elegida, key: ValueKey(elegida.receta.id)),
            ),
          ),
        ],
      ),
    );
  }
}

final _azar = Random();

/// Todas las recetas que encajan en una comida, para elegir una.
class _Opciones extends StatelessWidget {
  const _Opciones({required this.comida, required this.recetas, required this.elegida});

  final TipoComida comida;
  final List<RecetaAjustada> recetas;
  final RecetaAjustada elegida;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('Opciones para ${minuscula(comida.etiqueta)}', style: tema.textTheme.titleLarge),
          ),
          for (final a in recetas)
            _FilaParaVos(
              a,
              seleccionada: a == elegida,
              onTap: () => Navigator.of(context).pop(a.receta.id),
            ),
        ],
      ),
    );
  }
}

/// Nombre, una marca corta si la receta cambió y las kcal. El porqué del
/// cambio se cuenta en el detalle, no acá.
class _FilaParaVos extends StatelessWidget {
  const _FilaParaVos(this.a, {super.key, this.onTap, this.seleccionada = false});

  final RecetaAjustada a;

  /// Sin [onTap], abre la receta.
  final VoidCallback? onTap;

  /// Marca la opción que se está mostrando, en la lista de opciones.
  final bool seleccionada;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final marcas = [
      if (a.personalizacion?.cambios.any((c) => !c.porPrecio) ?? false) 'Con reemplazo',
      if (a.personalizacion?.fueAbaratada ?? false) 'Más barata',
      if (a.fueAjustada) 'Ajustada',
    ];
    return InkWell(
      onTap: onTap ??
          () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => DetalleRecetaPage(
                  receta: a.personalizacion?.original ?? a.receta,
                  desdeParaVos: true,
                ),
              )),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.receta.titulo, style: tema.textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final m in marcas) _Marca(m),
                      Text(
                        a.excedePresupuesto ? '${pesos(a.costo)}, pasa tu presupuesto' : pesos(a.costo),
                        style: tema.textTheme.bodySmall?.copyWith(
                          color: a.excedePresupuesto ? esquema.error : esquema.onSurfaceVariant,
                          fontFeatures: cifras,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Kcal(a.kcal),
            const SizedBox(width: 4),
            Icon(
              onTap == null ? Icons.chevron_right : (seleccionada ? Icons.check_circle : Icons.radio_button_unchecked),
              color: seleccionada ? esquema.primary : esquema.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _Marca extends StatelessWidget {
  const _Marca(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: esquema.secondaryContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          texto,
          style: tema.textTheme.labelSmall?.copyWith(color: esquema.onSecondaryContainer),
        ),
      ),
    );
  }
}

class _SinPerfil extends StatelessWidget {
  const _SinPerfil({required this.alIrAPerfil});

  final VoidCallback alIrAPerfil;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    Widget paso(int n, String texto) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: esquema.primaryContainer,
                foregroundColor: esquema.onPrimaryContainer,
                child: Text('$n', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 16),
              Expanded(child: Text(texto, style: tema.textTheme.bodyLarge)),
            ],
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Recetas con las cantidades justas para vos.', style: tema.textTheme.headlineSmall),
          const SizedBox(height: 28),
          paso(1, 'Contanos cuánto gastás por día y tu objetivo.'),
          paso(2, 'Te armamos el día: desayuno, almuerzo, merienda y cena.'),
          paso(3, 'Cada receta llega con las cantidades ya ajustadas.'),
          const SizedBox(height: 12),
          FilledButton(onPressed: alIrAPerfil, child: const Text('Cargar mis datos')),
        ],
      ),
    );
  }
}
