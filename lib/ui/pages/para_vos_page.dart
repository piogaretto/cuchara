import 'dart:math';

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/ajustador_receta.dart';
import '../../logic/busqueda.dart';
import '../../logic/calculo_calorico.dart';
import '../../logic/logros.dart';
import '../../logic/macros.dart';
import '../../logic/presupuesto.dart';
import '../../logic/texto.dart';
import '../../models/dia.dart';
import '../../models/diario.dart';
import '../../models/necesidad.dart';
import '../../models/perfil.dart';
import '../../models/receta.dart';
import '../../state/juego.dart';
import '../../state/entrenamientos.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import '../widgets/animaciones.dart';
import '../widgets/cambio_precio.dart';
import '../widgets/campo_busqueda.dart';
import '../widgets/comunes.dart';
import '../widgets/guardar_receta.dart';
import '../widgets/hoja_presupuesto.dart';
import '../widgets/necesidades.dart';
import '../widgets/pasos_hoy.dart';
import '../widgets/recordatorios.dart';
import '../widgets/respaldo.dart';
import 'bienvenida_page.dart';
import 'detalle_receta_page.dart';
import 'logros_page.dart';
import '../widgets/hoja.dart';
import '../../l10n/traducir.dart';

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
            mensaje: 'No pudimos cargar tus recetas.'.tr,
            onReintentar: () {
              ref.invalidate(recetasProvider);
              ref.invalidate(perfilProvider);
            },
          ),
        ),
      (AsyncValue(hasValue: true, value: null), _) => SliverFillRemaining(
          hasScrollBody: false,
          child: _SinPerfil(alIrAPerfil: alIrAPerfil),
        ),
      // Al recargar (ej.: llegó un entrenamiento) se sigue viendo lo anterior.
      (AsyncValue(value: final Perfil p), AsyncValue(value: final ResultadoParaVos r)) =>
        _Lista(perfil: p, resultado: r, alIrAPerfil: alIrAPerfil),
      _ => const SliverFillRemaining(
          child: Center(child: CircularProgressIndicator()),
        ),
    };

    return CustomScrollView(
      slivers: [
        SliverAppBar.large(title: Text('Para vos'.tr)),
        cuerpo,
        const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
        const FinSeguro(),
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
      Entrada(child: _ResumenDia(perfil: perfil, comidas: {for (final t in grupos.keys) lugarDe(t)}, alIrAPerfil: alIrAPerfil)),
      if (perfil.bajarSiendoMenor) _AvisoMenor(perfil: perfil),
      if (!guiaVista && resultado.recetas.isNotEmpty)
        _Guia(onCerrar: () => ref.read(guiaParaVosVistaProvider.notifier).cerrar()),
      // Después de la guía, una vez: ofrecer los recordatorios.
      if (guiaVista && resultado.recetas.isNotEmpty) const OfrecerRecordatorios(),
      for (final (i, MapEntry(key: comida, value: recetas)) in grupos.entries.indexed)
        Entrada(
          orden: i + 1,
          child: _BloqueComida(comida: comida, recetas: recetas),
        ),
    ];

    // Las que no van con sus necesidades no se nombran una por una: para
    // alguien vegetariano serían todas las carnes.
    final porNecesidad = resultado.ocultas.where((o) => o.bloqueadaPorNecesidad).length;
    final ocultas = resultado.ocultas.where((o) => !o.bloqueadaPorNecesidad).toList();
    if (porNecesidad > 0) {
      hijos.add(_AvisoOcultas(
        porNecesidad == 1
            ? 'Dejamos afuera una receta que no va con lo que necesitás.'.tr
            : 'Dejamos afuera $porNecesidad recetas que no van con lo que necesitás.'.tr,
        alVer: alIrAPerfil,
      ));
    }
    if (ocultas.isNotEmpty) {
      final n = ocultas.length;
      final alimentos = <String>{
        for (final o in ocultas)
          for (final i in o.bloqueantes) minuscula(i.nombre),
      }.toList();
      hijos.add(_AvisoOcultas(
        n == 1
            ? 'Una receta no aparece: lleva ${enumerar(alimentos)}.'.tr
            : '$n recetas no aparecen: llevan ${enumerar(alimentos)}.'.tr,
        alVer: alIrAPerfil,
      ));
    }
    if (resultado.recetas.isEmpty) {
      hijos.add(Padding(
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 0),
        child: Text('No quedan recetas con lo que comés. Probá elegir reemplazos.'.tr,
            style: tema.textTheme.titleMedium),
      ));
    }
    return SliverList.list(children: hijos);
  }
}

/// Un menor que había elegido bajar de peso antes de que no se pudiera: se le
/// cuenta una vez el cambio. Al cerrarlo queda guardado el objetivo nuevo.
class _AvisoMenor extends ConsumerWidget {
  const _AvisoMenor({required this.perfil});

  final Perfil perfil;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final color = tema.colorScheme.onSecondaryContainer;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Material(
        color: tema.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Tu objetivo ahora es mantener'.tr, style: tema.textTheme.titleMedium?.copyWith(color: color)),
              const SizedBox(height: 4),
              Text(
                'Hasta los 18 no buscamos bajar de peso: todavía estás creciendo. Si te preocupa tu peso, hablalo con un médico o nutricionista.'.tr,
                style: tema.textTheme.bodyMedium?.copyWith(color: color),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => ref.read(perfilProvider.notifier).guardar(perfil.conObjetivoDeSuEdad),
                  child: Text('Entendido'.tr),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Por qué faltan recetas, con el acceso al perfil.
class _AvisoOcultas extends StatelessWidget {
  const _AvisoOcultas(this.texto, {required this.alVer});

  final String texto;
  final VoidCallback alVer;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 8, 0),
      child: Row(
        children: [
          Icon(Icons.visibility_off_outlined, size: 20, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Text(texto,
                style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant)),
          ),
          TextButton(onPressed: alVer, child: Text('Ver'.tr)),
        ],
      ),
    );
  }
}

/// El progreso del día en un anillo (comidas hechas), la meta en grande y,
/// abajo, la racha, el nivel y el presupuesto.
class _ResumenDia extends ConsumerWidget {
  const _ResumenDia({required this.perfil, required this.comidas, required this.alIrAPerfil});

  final Perfil perfil;
  final Set<TipoComida> comidas;
  final VoidCallback alIrAPerfil;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final diario = presupuestoDiario(perfil);
    final hechas = (ref.watch(lugaresHechosHoyProvider).value ?? const {}).intersection(comidas).length;
    final juego = ref.watch(juegoProvider).value;
    final racha = juego?.estadisticas.racha ?? 0;
    final total = comidas.isEmpty ? 1 : comidas.length;
    // Con Health Connect, la meta suma lo que ya se entrenó hoy.
    final perfilHoy = ref.watch(perfilHoyProvider).value ?? perfil;
    // Sin peso no hay meta de proteína.
    final macrosHoy = perfilHoy.pesoKg == null ? null : macrosDe(perfilHoy);
    // Lo que queda del día, una vez que se anotó algo.
    final comido = ref.watch(comidoHoyProvider).value ?? (kcal: 0.0, proteina: 0.0);
    final empezo = comido.kcal >= 1;
    final meta = metaDiaria(perfilHoy).round();
    final quedan = meta - comido.kcal.round();
    final proteinaQueda = macrosHoy == null ? 0 : max(0, (macrosHoy.proteina - comido.proteina).round());
    final entrenado = ref.watch(entrenamientosProvider(claveFecha(ref.watch(hoyProvider)))).value;

    void verLogros() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LogrosPage()));

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Semantics(
                label: '$hechas de $total comidas hechas hoy'.tr,
                excludeSemantics: true,
                child: AnilloProgreso(
                  valor: hechas / total,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Rebote(
                        clave: hechas,
                        child: Text(
                          hechas == total ? '¡Listo!'.tr : '$hechas/$total',
                          style: tema.textTheme.titleLarge?.copyWith(fontFeatures: cifras, color: esquema.primary),
                        ),
                      ),
                      Text('comidas'.tr, style: tema.textTheme.labelSmall?.copyWith(color: esquema.onSurfaceVariant)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        !empezo
                            ? 'Tu meta de hoy'.tr
                            : quedan >= 0
                                ? 'Te quedan'.tr
                                : 'Pasaste tu meta por'.tr,
                        style: tema.textTheme.labelLarge?.copyWith(color: esquema.onSurfaceVariant)),
                    NumeroAnimado(
                      quedan.abs(),
                      sufijo: ' kcal',
                      style: tema.textTheme.headlineMedium!.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1,
                        color: esquema.primary,
                      ),
                    ),
                    if (macrosHoy != null)
                      Text(
                        proteinaQueda == 0
                            ? 'y llegaste a tu proteína'.tr
                            : quedan >= 0
                                ? 'y $proteinaQueda g de proteína'.tr
                                : 'y te faltan $proteinaQueda g de proteína'.tr,
                        style: tema.textTheme.titleSmall?.copyWith(color: esquema.primary, fontFeatures: cifras),
                      ),
                    Text(
                      [
                        if (empezo) 'meta $meta kcal'.tr,
                        if (perfil.embarazo)
                          'Embarazo'.tr
                        else if (perfil.lactancia)
                          'Dando el pecho'.tr
                        else
                          perfil.objetivo.etiqueta,
                        if (entrenado != null)
                          entrenado.kcal < 1 ? 'sin entrenar aún'.tr : '+${entrenado.kcal.round()} kcal entrenando'.tr,
                      ].join(' · '),
                      style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant, fontFeatures: cifras),
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                onPressed: alIrAPerfil,
                tooltip: 'Cambiar'.tr,
                icon: const Icon(Icons.tune),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              const ChipPasos(),
              if (perfil.necesidades.isNotEmpty)
                ActionChip(
                  tooltip: 'Lo que necesitás'.tr,
                  avatar: const Icon(Icons.check, size: 18),
                  label: Text([
                    nombreNecesidad(Necesidad.values.firstWhere(perfil.necesidades.contains)),
                    if (perfil.necesidades.length > 1) '+${perfil.necesidades.length - 1}',
                  ].join(' ')),
                  onPressed: alIrAPerfil,
                ),
              // Racha y nivel en uno solo: lo primero de la pantalla es la comida.
              ActionChip(
                tooltip: 'Racha y logros'.tr,
                avatar: Icon(
                  Icons.local_fire_department,
                  size: 18,
                  color: racha > 0 && (juego?.estadisticas.rachaHoy ?? false) ? esquema.primary : esquema.outline,
                ),
                label: Text(
                  [
                    if (racha > 0 || juego == null) racha == 1 ? '1 día'.tr : '$racha días'.tr,
                    if (juego != null) 'Nivel ${juego.nivel.numero}'.tr,
                  ].join(' · '),
                  style: const TextStyle(fontFeatures: cifras),
                ),
                onPressed: verLogros,
              ),
              ActionChip(
                avatar: const Icon(Icons.savings_outlined, size: 18),
                label: Text(
                  diario == null
                      ? 'Presupuesto'.tr
                      : '${pesos(perfil.presupuestoMensual!)} al mes'.tr,
                  style: const TextStyle(fontFeatures: cifras),
                ),
                onPressed: () => mostrarHojaPresupuesto(context),
              ),
            ],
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
                  'Cada receta ya viene con las cantidades para tu meta. Tocá una para cocinarla.'.tr,
                  style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSecondaryContainer),
                ),
              ),
              IconButton(
                onPressed: onCerrar,
                tooltip: 'Entendido'.tr,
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
    // Hecha: ya hay una receta de esta comida en el diario de hoy (se
    // anota en Mi día). Acá solo se muestra.
    final hecha = (ref.watch(comidasHechasHoyProvider).value ?? const <TipoComida>{}).contains(comida);

    final recetaId = (elegida.personalizacion?.original ?? elegida.receta).id;
    final guardada = (ref.watch(diaProvider).value ?? const <EntradaDia>[])
        .any((e) => e is EntradaReceta && e.recetaId == recetaId);

    // Pasa la que se acaba de guardar a otro día u otra comida.
    Future<void> otroDia() async {
      final e = (ref.read(diaProvider).value ?? const <EntradaDia>[])
          .whereType<EntradaReceta>()
          .where((e) => e.recetaId == recetaId)
          .firstOrNull;
      if (e == null || !context.mounted) return;
      await guardarReceta(context, ref, elegida.personalizacion?.original ?? elegida.receta, paraVos: true, mover: e);
    }

    Future<void> guardar() async {
      HapticFeedback.selectionClick();
      final messenger = ScaffoldMessenger.of(context);
      final deshacer = await ref.read(diaProvider.notifier).alternarReceta(recetaId);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(guardada
              ? 'La sacaste de Mi día.'.tr
              : 'Guardada en Mi día. Cuando la comas, marcala ahí y suma a tu racha.'.tr),
          action: deshacer != null
              ? SnackBarAction(label: 'Deshacer'.tr, onPressed: deshacer)
              : SnackBarAction(label: 'Otro día'.tr, onPressed: otroDia),
          persist: false,
        ));
    }

    // Los dados sortean entre las que mejor llegan a las kcal, a la
    // proteína y al presupuesto, no entre todas.
    void sortear() {
      final otras = [for (final a in paraSortear(recetas)) if (a != elegida) a];
      notifier.elegir(comida, otras[_azar.nextInt(otras.length)].receta.id);
    }

    Future<void> verOpciones() async {
      final id = await mostrarHoja<String>(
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
                AnimatedSwitcher(
                  duration: duracion(context, 350),
                  transitionBuilder: (hijo, a) => ScaleTransition(
                    scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
                    child: hijo,
                  ),
                  child: CircleAvatar(
                    key: ValueKey(hecha),
                    radius: 18,
                    backgroundColor: hecha ? esquema.primary : esquema.primaryContainer,
                    foregroundColor: hecha ? esquema.onPrimary : esquema.onPrimaryContainer,
                    child: Icon(hecha ? Icons.check : iconoDeComida(comida), size: 20),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(comida.etiqueta, style: tema.textTheme.titleLarge),
                      Text(
                        elegida.metaProteina == null
                            ? 'meta ${elegida.meta.round()} kcal'.tr
                            : 'meta ${elegida.meta.round()} kcal y ${elegida.metaProteina!.round()} g de proteína'.tr,
                        style: tema.textTheme.bodySmall?.copyWith(
                          color: esquema.onSurfaceVariant,
                          fontFeatures: cifras,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          AnimatedContainer(
            duration: duracion(context, 300),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              color: esquema.surfaceContainerLow,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: hecha ? esquema.primary : Colors.transparent, width: 2),
            ),
            child: Material(
              type: MaterialType.transparency,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  AnimatedSwitcher(
                    duration: duracion(context, 280),
                    transitionBuilder: (hijo, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position: Tween(begin: const Offset(0.06, 0), end: Offset.zero).animate(a),
                        child: hijo,
                      ),
                    ),
                    child: _FilaParaVos(elegida, key: ValueKey(elegida.receta.id)),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(12, 0, 12, recetas.length > 1 ? 4 : 12),
                    child: _BotonGuardar(guardada: guardada, onPressed: guardar),
                  ),
                  if (recetas.length > 1)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextButton.icon(
                              onPressed: sortear,
                              icon: const Icon(Icons.casino_outlined, size: 20),
                              label: Text('Otra'.tr),
                            ),
                          ),
                          Expanded(
                            child: TextButton.icon(
                              onPressed: verOpciones,
                              icon: const Icon(Icons.format_list_bulleted, size: 20),
                              label: Text('Ver las ${recetas.length}'.tr),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

final _azar = Random();

/// Guarda la receta en Mi día, para marcarla ahí cuando se coma. Para vos
/// es el catálogo del día: acá no se anota lo comido.
class _BotonGuardar extends StatelessWidget {
  const _BotonGuardar({required this.guardada, required this.onPressed});

  final bool guardada;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final color = guardada ? esquema.onPrimary : esquema.primary;
    return Semantics(
      button: true,
      toggled: guardada,
      label: guardada ? 'Guardada en Mi día. Tocá para sacarla'.tr : 'Guardar en Mi día'.tr,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: duracion(context, 250),
        curve: Curves.easeOut,
        height: 44,
        decoration: BoxDecoration(
          color: guardada ? esquema.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: esquema.primary, width: 1.5),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onPressed,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Rebote(
                  clave: guardada,
                  child: Icon(guardada ? Icons.bookmark_added : Icons.bookmark_add_outlined, size: 20, color: color),
                ),
                const SizedBox(width: 8),
                Text(
                  guardada ? 'Guardada en Mi día'.tr : 'Guardar en Mi día'.tr,
                  style: tema.textTheme.labelLarge?.copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Todas las recetas que encajan en una comida, para elegir una.
class _Opciones extends ConsumerStatefulWidget {
  const _Opciones({required this.comida, required this.recetas, required this.elegida});

  final TipoComida comida;
  final List<RecetaAjustada> recetas;
  final RecetaAjustada elegida;

  @override
  ConsumerState<_Opciones> createState() => _OpcionesState();
}

class _OpcionesState extends ConsumerState<_Opciones> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final porReceta = {for (final a in widget.recetas) a.receta: a};
    final favoritas = ref.watch(favoritasProvider).value ?? const <String>{};
    bool favorita(RecetaAjustada a) => favoritas.contains((a.personalizacion?.original ?? a.receta).id);
    final halladas = [for (final r in buscarRecetas(porReceta.keys, _q)) porReceta[r]!];
    // Las favoritas primero; en cada parte, el orden de siempre.
    final lista = [...halladas.where(favorita), ...halladas.where((a) => !favorita(a))];
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text('Opciones para ${minuscula(widget.comida.etiqueta)}'.tr, style: tema.textTheme.titleLarge),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: CampoBusqueda(
              pregunta: 'Buscar receta o ingrediente'.tr,
              alCambiar: (v) => setState(() => _q = v),
            ),
          ),
          Expanded(
            child: lista.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('Nada con eso todavía.'.tr, textAlign: TextAlign.center),
                  )
                : ListView.builder(
                    // Otra búsqueda, otra lista: arranca desde arriba.
                    key: ValueKey(_q),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: lista.length,
                    itemBuilder: (context, i) => _FilaParaVos(
                      lista[i],
                      seleccionada: lista[i] == widget.elegida,
                      favorita: favorita(lista[i]),
                      onTap: () => Navigator.of(context).pop(lista[i].receta.id),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Nombre, minutos, una marca corta si algún ingrediente cambió y las kcal.
/// Que las cantidades están ajustadas lo dicen todas: se cuenta en el detalle.
class _FilaParaVos extends StatelessWidget {
  const _FilaParaVos(this.a, {super.key, this.onTap, this.seleccionada = false, this.favorita = false});

  final RecetaAjustada a;

  /// Sin [onTap], abre la receta.
  final VoidCallback? onTap;

  /// Marca la opción que se está mostrando, en la lista de opciones.
  final bool seleccionada;
  final bool favorita;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final marcas = [
      if (a.personalizacion?.cambios.any((c) => !c.porPrecio) ?? false) 'Con reemplazo'.tr,
      if (a.personalizacion?.fueAbaratada ?? false) 'Más barata'.tr,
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
                      if (favorita)
                        Icon(Icons.favorite, size: 16, color: esquema.primary, semanticLabel: 'Favorita'.tr),
                      for (final m in marcas) _Marca(m),
                      if (a.receta.tiempoMinutos case final min?)
                        Text(
                          '$min min',
                          style: tema.textTheme.bodySmall?.copyWith(
                            color: esquema.onSurfaceVariant,
                            fontFeatures: cifras,
                          ),
                        ),
                      if (a.metaProteina != null)
                        Text(
                          '${a.proteina.round()} g de proteína'.tr,
                          style: tema.textTheme.bodySmall?.copyWith(
                            color: a.alcanzoProteina ? esquema.onSurfaceVariant : esquema.tertiary,
                            fontFeatures: cifras,
                          ),
                        ),
                      Text(
                        a.excedePresupuesto ? '${pesos(a.costo)}, pasa tu presupuesto'.tr : pesos(a.costo),
                        style: tema.textTheme.bodySmall?.copyWith(
                          color: a.excedePresupuesto ? esquema.error : esquema.onSurfaceVariant,
                          fontFeatures: cifras,
                        ),
                      ),
                    ],
                  ),
                  if (textoCambioPorPrecio(a.personalizacion?.cambios) case final cambio?) ...[
                    const SizedBox(height: 4),
                    Text(cambio, style: tema.textTheme.bodyMedium?.copyWith(color: esquema.primary)),
                  ],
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

class _SinPerfil extends ConsumerWidget {
  const _SinPerfil({required this.alIrAPerfil});

  final VoidCallback alIrAPerfil;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
          Text('Recetas con las cantidades justas para vos.'.tr, style: tema.textTheme.headlineSmall),
          const SizedBox(height: 28),
          paso(1, 'Contanos tu objetivo y cómo sos: son cuatro preguntas.'.tr),
          paso(2, 'Te armamos el día: desayuno, almuerzo, merienda y cena.'.tr),
          paso(3, 'Cada receta llega con las cantidades ya ajustadas.'.tr),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => abrirBienvenida(context), child: Text('Empezar'.tr)),
          const SizedBox(height: 4),
          TextButton(onPressed: alIrAPerfil, child: Text('Prefiero cargar todo a mano'.tr)),
          TextButton(
            onPressed: () => recuperarCopia(context, ref),
            child: Text('Ya usaba Cuchara: recuperar una copia'.tr),
          ),
        ],
      ),
    );
  }
}
