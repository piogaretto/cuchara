import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/analisis_dia.dart';
import '../../logic/busqueda.dart';
import '../../logic/frecuentes.dart';
import '../../logic/logros.dart' show comidaDe, lugarDe;
import '../../logic/medidas.dart';
import '../../logic/nutrientes.dart';
import '../../logic/texto.dart';
import '../../models/alimento.dart';
import '../../models/dia.dart';
import '../../models/diario.dart';
import '../../models/perfil.dart';
import '../../models/receta.dart';
import '../../state/comunidad.dart';
import '../../state/juego.dart';
import '../../state/providers.dart';
import '../tema/colores_nutrientes.dart';
import '../tema/tema.dart';
import '../widgets/animaciones.dart';
import '../widgets/cambio_precio.dart';
import '../widgets/campo_busqueda.dart';
import '../widgets/comunes.dart';
import '../widgets/aporte_al_dia.dart';
import '../widgets/buscador_alimentos.dart';
import '../widgets/hoja_sugerencias.dart';
import '../widgets/lector_codigos.dart';
import 'bienvenida_page.dart';
import 'cargar_alimento_page.dart';
import 'escanear_page.dart';
import 'detalle_alimento_page.dart';
import 'detalle_receta_page.dart';
import 'diario_page.dart';
import 'lista_compras_page.dart';
import 'plan_page.dart';
import '../widgets/hoja.dart';
import '../widgets/no_va.dart';
import '../widgets/porciones.dart';
import '../widgets/repetir_dia.dart';
import '../widgets/selector_cantidad.dart';
import '../../l10n/traducir.dart';

/// Cómo se cambia la lista de un día: las guardadas o un día del diario.
abstract interface class EditorDia {
  Future<void> agregar(EntradaDia e);
  Future<void> reemplazar(int i, EntradaDia e);
  Future<void> quitar(int i);

  /// Vuelve a poner una entrada en su lugar (al deshacer).
  Future<void> insertar(int i, EntradaDia e);

  /// Si lo que se agrega es para hoy.
  bool get esHoy;
}

class EditorGuardadas implements EditorDia {
  const EditorGuardadas(this.n);

  final DiaNotifier n;

  @override
  bool get esHoy => true;

  @override
  Future<void> agregar(EntradaDia e) => n.agregar(e);

  @override
  Future<void> reemplazar(int i, EntradaDia e) => n.reemplazar(i, e);

  @override
  Future<void> quitar(int i) => n.quitar(i);

  @override
  Future<void> insertar(int i, EntradaDia e) => n.insertar(i, e);
}

/// Edita un día del diario (`aaaa-mm-dd`).
class EditorDiario implements EditorDia {
  const EditorDiario(this.n, this.fecha, {required this.esHoy});

  final DiarioNotifier n;
  final String fecha;

  @override
  final bool esHoy;

  @override
  Future<void> agregar(EntradaDia e) => n.agregar(fecha, e);

  @override
  Future<void> reemplazar(int i, EntradaDia e) => n.reemplazar(fecha, i, e);

  @override
  Future<void> quitar(int i) => n.quitar(fecha, i);

  @override
  Future<void> insertar(int i, EntradaDia e) => n.insertar(fecha, i, e);
}

/// Edita un día de la semana planificada.
class EditorPlan implements EditorDia {
  const EditorPlan(this.n, this.fecha);

  final PlanNotifier n;
  final String fecha;

  @override
  bool get esHoy => false;

  @override
  Future<void> agregar(EntradaDia e) => n.agregar(fecha, e);

  @override
  Future<void> reemplazar(int i, EntradaDia e) => n.reemplazar(fecha, i, e);

  @override
  Future<void> quitar(int i) => n.quitar(fecha, i);

  @override
  Future<void> insertar(int i, EntradaDia e) => n.insertar(fecha, i, e);
}

/// Lo que la persona comió hoy y cuánto cubre de cada nutriente. Arriba,
/// las recetas guardadas desde Para vos, para marcarlas cuando se comen.
/// Es el diario de hoy: todo lo que se anota acá suma a la racha y los puntos.
class MiDiaPage extends ConsumerWidget {
  const MiDiaPage({super.key, required this.alIrAPerfil});

  final VoidCallback alIrAPerfil;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fecha = ref.watch(hoyProvider);
    final hoy = claveFecha(fecha);
    final ayer = DateTime(fecha.year, fecha.month, fecha.day - 1);
    final comido = ref.watch(diarioProvider).value?[hoy] ?? const <EntradaDia>[];
    return CustomScrollView(
      slivers: [
        SliverAppBar.large(
          title: Text('Mi día'.tr),
          actions: [
            IconButton(
              tooltip: 'Lista de compras'.tr,
              icon: const Icon(Icons.shopping_cart_outlined),
              onPressed: () => abrirListaCompras(context),
            ),
            IconButton(
              tooltip: 'Diario'.tr,
              icon: const Icon(Icons.event_note_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => DiarioPage(alIrAPerfil: alIrAPerfil)),
              ),
            ),
          ],
        ),
        const _Guardadas(),
        const SliverToBoxAdapter(child: _TuSemana()),
        if (comido.isNotEmpty || (ref.watch(diaProvider).value?.isNotEmpty ?? false))
          SliverToBoxAdapter(child: EncabezadoSeccion('Comido hoy'.tr)),
        ...contenidoDelDia(
          context,
          ref,
          entradas: comido,
          consumos: ref.watch(consumosDelDiarioProvider(hoy)).value,
          analisis: ref.watch(analisisDiarioProvider(hoy)),
          editor: EditorDiario(ref.read(diarioProvider.notifier), hoy, esHoy: true),
          alIrAPerfil: alIrAPerfil,
          textoVacio: 'Todavía no anotaste nada hoy. Guardá recetas desde Para vos y marcalas '
              'acá cuando las comas, o sumá lo que comiste con los botones de abajo. '
              'Cada comida anotada suma a tu racha.'.tr,
          masBotones: [
            if (ref.watch(diarioProvider).value?[claveFecha(ayer)] case final deAyer? when deAyer.isNotEmpty)
              TextButton.icon(
                onPressed: () => repetirDia(context, ref, deAyer),
                icon: const Icon(Icons.replay),
                label: Text('Repetir lo de ayer'.tr),
              ),
          ],
        ),
        const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
        const FinSeguro(),
      ],
    );
  }
}

void abrirListaCompras(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ListaComprasPage()));

/// Las recetas guardadas, cada una con su "La comí" que la pasa al diario
/// de hoy. Tocar la fila abre la receta, para cocinarla; los puntitos cambian
/// las porciones o la sacan de las guardadas.
class _Guardadas extends ConsumerWidget {
  const _Guardadas();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guardadas = ref.watch(diaProvider).value ?? const <EntradaDia>[];
    if (guardadas.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());
    final recetas = {for (final r in ref.watch(recetasDisponiblesProvider).value ?? const <Receta>[]) r.id: r};
    final catalogo = ref.watch(catalogoProvider).value;
    final consumos = ref.watch(consumosGuardadasProvider).value;
    final editor = EditorGuardadas(ref.read(diaProvider.notifier));
    final tema = Theme.of(context);

    Future<void> comer(BuildContext boton, int i) async {
      // Con varias porciones guardadas (se cocinó de más), cuántas comió.
      double? porciones;
      if (guardadas[i] case EntradaReceta(porciones: final hay) when hay > 1) {
        porciones = await pedirPorciones(
          context,
          titulo: '¿Cuánto comiste?'.tr,
          boton: 'Anotar'.tr,
          maximo: hay,
          detalle: (n) => n < hay
              ? 'Quedan guardadas ${porcionesLegibles(hay - n)} para otro momento.'.tr
              : 'No queda nada guardado.'.tr,
        );
        if (porciones == null || !context.mounted) return;
      }
      HapticFeedback.lightImpact();
      if (boton.mounted) mostrarPuntos(boton, 10);
      final messenger = ScaffoldMessenger.of(context);
      final antes = await ref.read(lugaresHechosHoyProvider.future);
      final deshacer = await comerGuardada(ref, i, porciones: porciones);
      if (deshacer == null) return;
      final todas = await ref.read(comidasDelDiaProvider.future);
      final despues = await ref.read(lugaresHechosHoyProvider.future);
      final redondo = todas.isNotEmpty && todas.difference(antes).isNotEmpty && todas.difference(despues).isEmpty;
      if (redondo && context.mounted) lanzarConfeti(context);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(
            redondo ? '¡Día redondo! Anotaste todas las comidas de hoy.'.tr : 'Anotada en lo que comiste hoy.'.tr,
          ),
          action: SnackBarAction(label: 'Deshacer'.tr, onPressed: deshacer),
          persist: false,
        ));
    }

    void editar(int i) =>
        editarEntrada(context, editor, i, guardadas[i], catalogo, quitarTexto: 'Sacar de guardadas'.tr);

    return SliverList.list(
      children: [
        EncabezadoSeccion('Guardadas'.tr),
        for (var i = 0; i < guardadas.length; i++)
          InkWell(
            onTap: () => switch (guardadas[i]) {
              final EntradaReceta e when recetas[e.recetaId] != null => _abrirReceta(context, recetas[e.recetaId]!, e),
              _ => editar(i),
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 4, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(nombreDeEntrada(guardadas[i], recetas, catalogo), style: tema.textTheme.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          [
                            switch (guardadas[i]) {
                              EntradaReceta(:final porciones, :final comida) =>
                                [porcionesLegibles(porciones), ?comida?.etiqueta].join(' · '),
                              final EntradaAlimento e => _cantidadAnotada(e, catalogo),
                            },
                            if (consumos != null && i < consumos.length)
                              '${consumos[i].fold<double>(0, (s, c) => s + c.alimento.kcalPor100 * c.cantidad / 100).round()} kcal',
                          ].join(' · '),
                          style: tema.textTheme.bodyMedium?.copyWith(
                            color: tema.colorScheme.onSurfaceVariant,
                            fontFeatures: cifras,
                          ),
                        ),
                        AvisoCambioPrecio(guardadas[i], guardada: true, fecha: claveFecha(ref.watch(hoyProvider))),
                        if (guardadas[i] case EntradaReceta(:final recetaId)) AvisoNoVa(recetas[recetaId]),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Builder(
                    builder: (boton) => FilledButton.tonalIcon(
                      onPressed: () => comer(boton, i),
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: Text('La comí'.tr),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cambiar porciones o sacarla'.tr,
                    onPressed: () => editar(i),
                    icon: const Icon(Icons.more_vert),
                  ),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: () => abrirListaCompras(context),
              icon: const Icon(Icons.shopping_cart_outlined),
              label: Text('Lista de compras'.tr),
            ),
          ),
        ),
      ],
    );
  }
}

/// La entrada a la semana planificada, con cuánto hay elegido.
class _TuSemana extends ConsumerWidget {
  const _TuSemana();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hoy = claveFecha(ref.watch(hoyProvider));
    final plan = ref.watch(planProvider).value ?? const {};
    final n = plan.entries.where((e) => e.key.compareTo(hoy) > 0).fold<int>(0, (s, e) => s + e.value.length);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Card.filled(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: const Icon(Icons.calendar_month_outlined),
          title: Text('Tu semana'.tr),
          subtitle: Text(switch (n) {
            0 => 'Elegí de antemano qué comer cada día.'.tr,
            1 => '1 comida planificada para los próximos días.'.tr,
            _ => '$n comidas planificadas para los próximos días.'.tr,
          }),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => abrirPlan(context),
        ),
      ),
    );
  }
}

/// Las entradas de un día, los botones para sumar y las barras de cada
/// nutriente. Lo comparten Mi día y el diario.
List<Widget> contenidoDelDia(
  BuildContext context,
  WidgetRef ref, {
  required List<EntradaDia> entradas,
  required List<List<Consumo>>? consumos,
  required AsyncValue<List<ResultadoNutriente>?> analisis,
  required EditorDia editor,
  required VoidCallback alIrAPerfil,
  required String textoVacio,
  List<Widget> masBotones = const [],
}) {
  final tema = Theme.of(context);
  final recetas = {for (final r in ref.watch(recetasDisponiblesProvider).value ?? const <Receta>[]) r.id: r};
  final catalogo = ref.watch(catalogoProvider).value;
  final perfil = ref.watch(perfilProvider).value;
  final secundario = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant);

  return [
    SliverList.list(
      children: [
        if (entradas.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(textoVacio, style: secundario),
          ),
        for (var i = 0; i < entradas.length; i++)
          _FilaEntrada(
            entrada: entradas[i],
            nombre: nombreDeEntrada(entradas[i], recetas, catalogo),
            cantidad: switch (entradas[i]) {
              final EntradaAlimento e =>
                [_cantidadAnotada(e, catalogo), if (e.comida != null) e.comida!.etiqueta].join(' · '),
              final EntradaReceta e => comidaDe(e, recetas[e.recetaId]?.tipoComida)?.etiqueta ?? '',
            },
            fecha: editor is EditorDiario ? editor.fecha : null,
            kcal: consumos == null || i >= consumos.length
                ? 0
                : consumos[i].fold<double>(0, (s, c) => s + c.alimento.kcalPor100 * c.cantidad / 100),
            onTap: () => editarEntrada(
              context,
              editor,
              i,
              entradas[i],
              catalogo,
              receta: switch (entradas[i]) {
                EntradaReceta(:final recetaId) => recetas[recetaId],
                _ => null,
              },
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => agregarRecetaAlDia(context, editor),
                icon: const Icon(Icons.restaurant_menu),
                label: Text('Agregar receta'.tr),
              ),
              OutlinedButton.icon(
                onPressed: () => _agregarAlimento(context, editor),
                icon: const Icon(Icons.add),
                label: Text('Agregar alimento'.tr),
              ),
              ...masBotones,
            ],
          ),
        ),
      ],
    ),
    ...switch (analisis) {
      AsyncValue(value: final List<ResultadoNutriente> r) => seccionesDeNutrientes(
          context,
          r,
          alTocar: (n) => _sumarDeSugerencia(context, editor, n),
          plegadas: true,
        ),
      AsyncValue(hasValue: true, value: null) => [
          SliverToBoxAdapter(child: FaltaPerfil(perfil: perfil, alIrAPerfil: alIrAPerfil)),
        ],
      AsyncError() => [
          SliverToBoxAdapter(
            child: Padding(padding: EdgeInsets.all(20), child: Text('No pudimos calcular los nutrientes.'.tr)),
          ),
        ],
      _ => [const SliverToBoxAdapter(child: SizedBox.shrink())],
    },
  ];
}

/// Pide los datos del cuerpo que hacen falta para calcular los nutrientes.
class FaltaPerfil extends StatelessWidget {
  const FaltaPerfil({super.key, required this.perfil, required this.alIrAPerfil});

  final Perfil? perfil;
  final VoidCallback alIrAPerfil;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 40, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('¿Cuánto necesita tu cuerpo?'.tr, style: tema.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            perfil == null
                ? 'Completá tu perfil con sexo, edad y peso para ver qué parte de cada nutriente cubrís.'.tr
                : 'Falta tu sexo, edad o peso en el perfil. Con eso calculamos lo que necesitás de cada nutriente.'.tr,
            style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              if (perfil == null) {
                abrirBienvenida(context);
                return;
              }
              Navigator.of(context).popUntil((r) => r.isFirst);
              alIrAPerfil();
            },
            child: Text('Completar perfil'.tr),
          ),
        ],
      ),
    );
  }
}

/// Las barras de todos los nutrientes, por sección, con las fuentes al pie.
/// Tocar una muestra alimentos que lo traen; [alTocar] cambia qué se hace.
/// Con [plegadas], queda a la vista lo general y el resto se abre al tocarlo.
List<Widget> seccionesDeNutrientes(
  BuildContext context,
  List<ResultadoNutriente> resultados, {
  String? notaExtra,
  void Function(ResultadoNutriente)? alTocar,
  bool plegadas = false,
}) {
  final tocar = alTocar ?? (ResultadoNutriente r) => verSugerencias(context, r);
  final tema = Theme.of(context);
  final incompletos = resultados.where((r) => r.sinDato.isNotEmpty && r.total > 0).length;
  return [
    SliverToBoxAdapter(child: _Anillos(resultados, alTocar: tocar)),
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Text(
          'Tocá un nutriente para ver qué alimentos lo tienen.'.tr,
          style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ),
    ),
    for (final seccion in Seccion.values)
      if (plegadas && seccion != Seccion.general)
        SliverToBoxAdapter(
          child: _SeccionPlegada(
            seccion,
            [for (final r in resultados) if (r.nutriente.seccion == seccion) r],
            alTocar: tocar,
          ),
        )
      else ...[
        SliverToBoxAdapter(
          child: EncabezadoSeccion(seccion.etiqueta, color: colorDeSeccion(seccion, tema.brightness)),
        ),
        SliverList.list(
          children: [
            for (final r in resultados.where((r) => r.nutriente.seccion == seccion)) BarraNutriente(r, alTocar: () => tocar(r)),
          ],
        ),
      ],
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
        child: Text(
          [
            ?notaExtra,
            'Requerimientos: Ingestas Dietéticas de Referencia (DRI) de las Academias '
                'Nacionales de EE. UU. Proteína y aminoácidos según tu peso; carbohidratos '
                'y grasas según tu meta de calorías (50 % y 30 %).'.tr,
            'Composición de los alimentos: USDA SR28, TACO (NEPA/UNICAMP) y BLS (Max Rubner-Institut); '
                    'las comidas caseras se calculan con una receta común.'.tr,
            if (incompletos > 0)
              'El asterisco marca nutrientes sin dato para algún alimento: el total real puede ser algo mayor.'.tr,
          ].join(' '),
          style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ),
    ),
  ];
}

String nombreDeEntrada(EntradaDia e, Map<String, Receta> recetas, Catalogo? catalogo) => switch (e) {
      EntradaReceta(:final recetaId) => recetas[recetaId]?.titulo ?? 'Receta que ya no existe'.tr,
      EntradaAlimento(:final alimentoId) => catalogo?.buscar(alimentoId)?.nombre ?? 'Alimento que ya no existe'.tr,
    };

/// "2 medianos (88 g)" si se anotó por unidad, "88 g" si no.
String _cantidadAnotada(EntradaAlimento e, Catalogo? catalogo) => switch (catalogo?.buscar(e.alimentoId)) {
      null => '${cantidadLegible(e.cantidad)} g',
      final a => cantidadDeAlimento(a, e.cantidad, medida: e.medida, unidades: e.unidades),
    };

/// Tocar una receta del buscador abre su detalle, con todo lo que se ve en
/// Para vos; de ahí se agrega o se vuelve a la búsqueda.
Future<void> agregarRecetaAlDia(BuildContext context, EditorDia editor) async {
  final entrada = await mostrarHoja<EntradaReceta>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _ElegirReceta(deHoy: editor.esHoy),
  );
  if (entrada != null) await editor.agregar(entrada);
}

/// La comida que se propone al anotar un alimento: la de la hora, si es hoy.
TipoComida? _comidaSugerida(BuildContext context, EditorDia editor) =>
    editor.esHoy ? comidaDeLaHora(ProviderScope.containerOf(context).read(relojProvider)()) : null;

/// Igual que con las recetas: tocar un alimento muestra sus macros, precio y
/// nutrientes antes de agregarlo. Arriba, los que más se anotan.
Future<void> _agregarAlimento(BuildContext context, EditorDia editor) async {
  final c = ProviderScope.containerOf(context);
  final comida = _comidaSugerida(context, editor);
  final entrada = await mostrarHoja<EntradaAlimento>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (hoja) {
      Future<void> ver(Alimento a, [EntradaAlimento? inicial]) async {
        final e = await Navigator.of(hoja).push<EntradaAlimento>(
          MaterialPageRoute(builder: (_) => DetalleAlimentoPage(alimento: a, inicial: inicial, comida: comida)),
        );
        if (e != null && hoja.mounted) Navigator.of(hoja).pop(e);
      }

      return BuscadorAlimentos(
        pregunta: '¿Qué alimento?'.tr,
        frecuentes: alimentosFrecuentes(c.read(diarioProvider).value ?? const {}, c.read(hoyProvider)),
        alTocar: ver,
        alSumar: (a) async {
          final e = await _pedirCantidad(hoja, ControlCantidad(a)..comida = comida);
          if (e != null && hoja.mounted) Navigator.of(hoja).pop(e);
        },
        alTocarFrecuente: ver,
        alSumarFrecuente: (e) => Navigator.of(hoja).pop(e.conComida(comida)),
        alCargar: (nombre) async {
          final a = await Navigator.of(hoja).push<Alimento>(
            MaterialPageRoute(builder: (_) => CargarAlimentoPage(nombre: nombre)),
          );
          if (a != null && hoja.mounted) await ver(a);
        },
        alEscanear: c.read(lectorCodigosProvider) == null
            ? null
            : () async {
                final a = await Navigator.of(hoja).push<Alimento>(
                  MaterialPageRoute(builder: (_) => const EscanearPage()),
                );
                if (a != null && hoja.mounted) await ver(a);
              },
      );
    },
  );
  if (entrada != null) await editor.agregar(entrada);
}

/// Las sugerencias para un nutriente del día: la elegida se anota, con la
/// porción ya puesta para cambiarla.
Future<void> _sumarDeSugerencia(BuildContext context, EditorDia editor, ResultadoNutriente r) async {
  final s = await mostrarSugerencias(context, r, delDia: true);
  if (s == null || !context.mounted) return;
  final a = s.alimento;
  final e = await _pedirCantidad(context, ControlCantidad.aproximado(a, s.porcion)..comida = _comidaSugerida(context, editor), sumaA: r);
  if (e == null) return;
  await editor.agregar(e);
  final cantidad = cantidadDeAlimento(a, e.cantidad, medida: e.medida, unidades: e.unidades);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Anotaste ${minuscula(a.nombre)}: $cantidad.'.tr)),
  );
}

/// La receta tal como se guardó o se comió, para cocinarla.
void _abrirReceta(BuildContext context, Receta r, EntradaReceta e, {bool deHoy = true}) =>
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => DetalleRecetaPage(
        receta: r,
        desdeParaVos: e.paraVos,
        comida: e.comida,
        porciones: e.porciones.ceil(),
        deHoy: deHoy,
      ),
    ));

/// Con [receta], la hoja de porciones también la puede abrir.
Future<void> editarEntrada(BuildContext context, EditorDia editor, int i, EntradaDia e, Catalogo? catalogo,
    {String? quitarTexto, Receta? receta}) async {
  final quitarDice = quitarTexto ?? 'Quitar del día'.tr;
  final messenger = ScaffoldMessenger.of(context);
  final recetas = ProviderScope.containerOf(context).read(recetasDisponiblesProvider).value ?? const <Receta>[];
  final nombre = nombreDeEntrada(e, {for (final r in recetas) r.id: r}, catalogo);

  Future<void> quitar() async {
    await editor.quitar(i);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Quitaste ${minuscula(nombre)}.'.tr),
        action: SnackBarAction(label: 'Deshacer'.tr, onPressed: () => editor.insertar(i, e)),
        persist: false,
      ));
  }

  switch (e) {
    case EntradaAlimento(:final alimentoId):
      final alimento = catalogo?.buscar(alimentoId);
      if (alimento == null) return quitar();
      final nueva = await _pedirCantidad(context, ControlCantidad.de(alimento, e), quitarTexto: quitarDice);
      if (nueva == null) return;
      return nueva.cantidad == 0 ? quitar() : editor.reemplazar(i, nueva);
    case EntradaReceta():
      final nueva = await mostrarHoja<EntradaReceta?>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (hoja) => _EditarReceta(
          entrada: e,
          tipo: recetas.where((r) => r.id == e.recetaId).firstOrNull?.tipoComida,
          quitarTexto: quitarDice,
          alVer: receta == null
              ? null
              : () {
                  Navigator.of(hoja).pop();
                  _abrirReceta(context, receta, e, deHoy: editor.esHoy);
                },
        ),
      );
      if (nueva == null) return;
      return nueva.porciones == 0 ? quitar() : editor.reemplazar(i, nueva);
  }
}

/// Pide cuánto de un alimento, en unidades o por peso. Devuelve una entrada
/// con cantidad 0 si se pidió quitar.
/// Con [sumaA], mientras se escribe muestra cuánto suma a ese nutriente del día.
Future<EntradaAlimento?> _pedirCantidad(
  BuildContext context,
  ControlCantidad control, {
  String? quitarTexto,
  ResultadoNutriente? sumaA,
}) {
  final a = control.alimento;
  return mostrarHoja<EntradaAlimento>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      void listo() {
        if (control.cantidad > 0) Navigator.of(context).pop(control.entrada);
      }

      return Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(a.nombre, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            CampoCantidad(control: control, autofocus: true, alEnviar: listo),
            if (a.medidas.isNotEmpty) ...[
              const SizedBox(height: 12),
              FilaMedidas(control: control),
              const SizedBox(height: 8),
              ListenableBuilder(
                listenable: control,
                builder: (context, _) => Text(
                  control.medida == null ? 'Elegí una medida si no lo pesaste.'.tr : control.legible,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant, fontFeatures: cifras),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text('¿En qué comida?'.tr, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            FilaComidas(control: control),
            if (sumaA != null) ...[
              const SizedBox(height: 16),
              // En un teléfono chico con el teclado abierto se desplaza esto,
              // y los botones quedan siempre a la vista.
              Flexible(
                child: SingleChildScrollView(
                  child: ListenableBuilder(
                    listenable: control,
                    builder: (_, _) => AporteAlDia(r: sumaA, alimento: a, cantidad: control.cantidad),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                if (quitarTexto != null)
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(EntradaAlimento(alimentoId: a.id, cantidad: 0)),
                    child: Text(quitarTexto),
                  ),
                const Spacer(),
                FilledButton(onPressed: listo, child: Text('Listo'.tr)),
              ],
            ),
          ],
        ),
      );
    },
  );
}

class _FilaEntrada extends StatelessWidget {
  const _FilaEntrada({
    required this.entrada,
    required this.nombre,
    required this.cantidad,
    required this.fecha,
    required this.kcal,
    required this.onTap,
  });

  final EntradaDia entrada;
  final String nombre;

  /// De un alimento: "2 medianos (88 g) · Cena". De una receta, la comida.
  final String cantidad;

  /// El día del diario.
  final String? fecha;
  final double kcal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final detalle = switch (entrada) {
      EntradaReceta(:final porciones, :final paraVos) =>
        '${cantidadLegible(porciones)} ${porciones == 1 ? 'porción'.tr : 'porciones'.tr} · ${paraVos ? 'versión para vos'.tr : 'receta original'.tr}'
            '${cantidad.isEmpty ? '' : ' · $cantidad'}',
      EntradaAlimento() => cantidad,
    };
    return FilaReceta(
      titulo: nombre,
      detalle: detalle,
      kcal: kcal,
      onTap: onTap,
      pie: AvisoCambioPrecio(entrada, fecha: fecha),
    );
  }

}

class _EditarReceta extends StatefulWidget {
  const _EditarReceta({required this.entrada, required this.tipo, required this.quitarTexto, this.alVer});

  final EntradaReceta entrada;

  /// La comida de la receta. null: ya no existe.
  final TipoComida? tipo;
  final String quitarTexto;

  /// Abre la receta. null: no se ofrece.
  final VoidCallback? alVer;

  @override
  State<_EditarReceta> createState() => _EditarRecetaState();
}

class _EditarRecetaState extends State<_EditarReceta> {
  late EntradaReceta _e = widget.entrada;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ContadorPorciones(valor: _e.porciones, alCambiar: (n) => setState(() => _e = _e.copyWith(porciones: n))),
          if (widget.tipo case final tipo?) ...[
            const SizedBox(height: 16),
            Text('¿En qué comida?'.tr, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            ChipsComida(
              elegida: _e.comida ?? lugarDe(tipo),
              alElegir: (c) => setState(() => _e = _e.conComida(c == lugarDe(tipo) ? null : c)),
            ),
          ],
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, label: Text('Para vos'.tr)),
              ButtonSegment(value: false, label: Text('Original'.tr)),
            ],
            selected: {_e.paraVos},
            onSelectionChanged: (s) => setState(() => _e = _e.copyWith(paraVos: s.first)),
          ),
          if (widget.alVer != null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: widget.alVer,
              icon: const Icon(Icons.menu_book_outlined),
              label: Text('Ver la receta'.tr),
            ),
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(_e.copyWith(porciones: 0)),
                child: Text(widget.quitarTexto),
              ),
              const Spacer(),
              FilledButton(onPressed: () => Navigator.of(context).pop(_e), child: Text('Listo'.tr)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Elegir una receta para el día: con buscador arriba (ver [buscarRecetas])
/// y la lista por comida.
/// Tocar una la abre; el "+" la agrega directo.
class _ElegirReceta extends ConsumerStatefulWidget {
  const _ElegirReceta({required this.deHoy});

  final bool deHoy;

  @override
  ConsumerState<_ElegirReceta> createState() => _ElegirRecetaState();
}

class _ElegirRecetaState extends ConsumerState<_ElegirReceta> {
  String _q = '';

  Future<void> _ver(Receta r) async {
    final e = await Navigator.of(context).push<EntradaReceta>(MaterialPageRoute(
      builder: (_) => DetalleRecetaPage(receta: r, desdeParaVos: true, paraAgregar: true, deHoy: widget.deHoy),
    ));
    if (e != null && mounted) Navigator.of(context).pop(e);
  }

  @override
  Widget build(BuildContext context) {
    final todas = ref.watch(recetasDisponiblesProvider).value ?? const <Receta>[];
    final recetas = buscarRecetas(todas, _q);
    final favoritas = ref.watch(favoritasProvider).value ?? const <String>{};
    final porId = {for (final r in todas) r.id: r};
    final frecuentes = [
      for (final e in recetasFrecuentes(ref.watch(diarioProvider).value ?? const {}, ref.watch(hoyProvider)))
        if (!favoritas.contains(e.recetaId)) ?porId[e.recetaId],
    ];
    Widget fila(Receta r, String detalle) => FilaReceta(
          titulo: r.titulo,
          detalle: detalle,
          kcal: r.kcal,
          pie: AvisoNoVa(r),
          onTap: () => _ver(r),
          accion: IconButton(
            tooltip: 'Agregar sin abrir'.tr,
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () => Navigator.of(context).pop(EntradaReceta(recetaId: r.id)),
          ),
        );
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: CampoBusqueda(
              pregunta: 'Buscar receta o ingrediente'.tr,
              alCambiar: (v) => setState(() => _q = v),
            ),
          ),
          Expanded(
            child: recetas.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('Nada con eso todavía.'.tr, textAlign: TextAlign.center),
                    ),
                  )
                : ListView(
                    // Otra búsqueda, otra lista: arranca desde arriba.
                    key: ValueKey(_q),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    children: _q.isEmpty
                        ? [
                            for (final (titulo, propias) in [
                              ('Tus favoritas'.tr, [for (final r in recetas) if (favoritas.contains(r.id)) r]),
                              ('Las que más comés'.tr, frecuentes),
                            ])
                              if (propias.isNotEmpty) ...[
                                EncabezadoSeccion(titulo),
                                for (final r in propias) fila(r, r.descripcion),
                              ],
                            for (final t in TipoComida.values)
                              if (recetas.any((r) => r.tipoComida == t)) ...[
                                EncabezadoSeccion(t.etiqueta),
                                for (final r in recetas.where((r) => r.tipoComida == t)) fila(r, r.descripcion),
                              ],
                          ]
                        // Al buscar, lo que mejor calza va primero, sea de la comida que sea.
                        : [for (final r in recetas) fila(r, '${r.tipoComida.etiqueta} · ${r.descripcion}')],
                  ),
          ),
        ],
      ),
    );
  }
}

/// Un grupo de nutrientes cerrado, con cuántos ya están cubiertos.
class _SeccionPlegada extends StatelessWidget {
  const _SeccionPlegada(this.seccion, this.resultados, {required this.alTocar});

  final Seccion seccion;
  final List<ResultadoNutriente> resultados;
  final void Function(ResultadoNutriente) alTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final conMeta = resultados.where((r) => r.meta.tipo == TipoMeta.alcanzar).toList();
    final cubiertos = conMeta.where((r) => (r.fraccion ?? 0) >= 1).length;
    return ExpansionTile(
      key: PageStorageKey('seccion-${seccion.name}'),
      shape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: 20),
      leading: Icon(Icons.circle, size: 10, color: colorDeSeccion(seccion, tema.brightness)),
      minTileHeight: 56,
      title: Text(seccion.etiqueta, style: tema.textTheme.titleMedium),
      subtitle: conMeta.isEmpty
          ? null
          : Text(
              'Cubriste $cubiertos de ${conMeta.length}'.tr,
              style: tema.textTheme.bodySmall?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
                fontFeatures: cifras,
              ),
            ),
      children: [for (final r in resultados) BarraNutriente(r, alTocar: () => alTocar(r))],
    );
  }
}

/// Una barra por nutriente: cuánto hay, contra cuánto se necesita.
class BarraNutriente extends StatelessWidget {
  const BarraNutriente(this.r, {super.key, this.alTocar});

  final ResultadoNutriente r;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final n = r.nutriente;
    final fraccion = r.fraccion;
    final incompleto = r.sinDato.isNotEmpty && r.total > 0;
    final alerta = r.pasaMaximo || r.pasaLimite;
    final color = alerta ? esquema.error : colorDeNutriente(n, tema.brightness);
    final cumplido = !alerta && r.meta.tipo == TipoMeta.alcanzar && (fraccion ?? 0) >= 1;
    final numeros = tema.textTheme.bodyMedium?.copyWith(fontFeatures: cifras);

    final cantidad = r.meta.valor == null
        ? '${cifraNutriente(r.total)} ${n.unidad}'
        : '${cifraNutriente(r.total)} / ${cifraNutriente(r.meta.valor!)} ${n.unidad}';

    String? nota;
    if (r.pasaMaximo) {
      nota = 'Pasa el máximo tolerable (${cifraNutriente(r.meta.maximo!)} ${n.unidad}).'.tr;
    } else if (r.pasaLimite) {
      nota = r.meta.valor == 0 ? 'Conviene evitarlas.'.tr : 'Pasa el límite recomendado.'.tr;
    } else if (r.meta.tipo == TipoMeta.limitar) {
      nota = 'Límite, no meta.'.tr;
    }

    return Semantics(
      label: '${n.nombre}: $cantidad${fraccion == null ? '' : ', ${(fraccion * 100).round()} por ciento'.tr}',
      excludeSemantics: true,
      button: alTocar != null,
      onTap: alTocar,
      child: InkWell(
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(child: Text('${n.nombre}${incompleto ? ' *' : ''}', style: tema.textTheme.bodyLarge)),
                        if (cumplido) ...[
                          const SizedBox(width: 6),
                          Rebote(clave: cumplido, child: Icon(Icons.check_circle, size: 16, color: color)),
                        ],
                      ],
                    ),
                  ),
                  Text(cantidad, style: numeros?.copyWith(color: esquema.onSurfaceVariant)),
                  if (fraccion != null)
                    SizedBox(
                      width: 56,
                      child: Text(
                        '${(fraccion * 100).round()} %',
                        textAlign: TextAlign.end,
                        style: tema.textTheme.titleSmall?.copyWith(
                          fontFeatures: cifras,
                          color: alerta || cumplido || fraccion >= 0.5 ? color : null,
                        ),
                      ),
                    ),
                ],
              ),
              if (fraccion != null) ...[
                const SizedBox(height: 6),
                _Barra(fraccion: fraccion, color: color, fondo: color.withValues(alpha: 0.14)),
              ],
              if (nota != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(nota, style: tema.textTheme.bodySmall?.copyWith(color: alerta ? esquema.error : esquema.onSurfaceVariant)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Barra extends StatelessWidget {
  const _Barra({required this.fraccion, required this.color, required this.fondo});

  final double fraccion;
  final Color color;
  final Color fondo;

  @override
  Widget build(BuildContext context) {
    final animar = !MediaQuery.disableAnimationsOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 10,
        child: DecoratedBox(
          decoration: BoxDecoration(color: fondo),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: fraccion.clamp(0.0, 1.0)),
              duration: animar ? const Duration(milliseconds: 450) : Duration.zero,
              curve: Curves.easeOutExpo,
              builder: (context, v, _) => FractionallySizedBox(
                widthFactor: v,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    gradient: LinearGradient(colors: [color.withValues(alpha: 0.55), color]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Energía y los tres macros en anillos de colores, arriba de las barras.
class _Anillos extends StatelessWidget {
  const _Anillos(this.resultados, {required this.alTocar});

  final List<ResultadoNutriente> resultados;
  final void Function(ResultadoNutriente) alTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    Widget anillo(String clave, String etiqueta) {
      final r = resultados.where((r) => r.nutriente.clave == clave).firstOrNull;
      if (r == null) return const Expanded(child: SizedBox.shrink());
      final f = r.fraccion ?? 0;
      final color = colorDeNutriente(r.nutriente, tema.brightness);
      return Expanded(
        child: Semantics(
          label: '$etiqueta: ${(f * 100).round()} por ciento'.tr,
          excludeSemantics: true,
          button: true,
          onTap: () => alTocar(r),
          child: InkWell(
            onTap: () => alTocar(r),
            borderRadius: BorderRadius.circular(12),
            child: Column(
              children: [
                AnilloProgreso(
                  valor: f,
                  tamano: 68,
                  grosor: 7,
                  color: color,
                  child: NumeroAnimado(
                    (f * 100).round(),
                    sufijo: '%',
                    style: tema.textTheme.titleSmall!.copyWith(color: color),
                  ),
                ),
                const SizedBox(height: 6),
                Text(etiqueta, style: tema.textTheme.labelMedium?.copyWith(color: esquema.onSurfaceVariant)),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 24, 12, 0),
      child: Row(
        children: [
          anillo('energia', 'Energía'.tr),
          anillo('proteina', 'Proteína'.tr),
          anillo('carbohidratos', 'Carbos'.tr),
          anillo('grasa', 'Grasas'.tr),
        ],
      ),
    );
  }
}
