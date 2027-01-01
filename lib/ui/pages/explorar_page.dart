import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/comunidad.dart';
import '../../logic/busqueda.dart';
import '../../logic/necesidades.dart';
import '../../logic/texto.dart';
import '../../models/preferencias.dart';
import '../../models/receta.dart';
import '../../state/comunidad.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import '../widgets/animaciones.dart';
import '../widgets/campo_busqueda.dart';
import '../widgets/comunes.dart';
import '../widgets/estrellas.dart';
import '../widgets/necesidades.dart';
import 'comunidad/cuenta_page.dart';
import 'comunidad/editor_receta_page.dart';
import 'con_lo_que_tengo_page.dart';
import 'detalle_receta_page.dart';
import '../widgets/hoja.dart';
import '../../l10n/traducir.dart';

enum Origen {
  todas('Todas'),
  gente('De la gente'),
  cuchara('De Cuchara');

  const Origen(this._etiqueta);
  final String _etiqueta;
  String get etiqueta => _etiqueta.tr;
}

enum OrdenExplorar {
  valoradas('Mejor valoradas', Icons.star_rounded),
  nuevas('Más nuevas', Icons.schedule_rounded),
  livianas('Menos calorías', Icons.local_fire_department_outlined),
  baratas('Más baratas', Icons.savings_outlined);

  const OrdenExplorar(this._etiqueta, this.icono);
  final String _etiqueta;
  String get etiqueta => _etiqueta.tr;
  final IconData icono;
}

/// Todas las recetas juntas, las de Cuchara y las de la gente: arriba las
/// más valoradas, abajo la lista entera con filtros y orden.
class ExplorarPage extends ConsumerStatefulWidget {
  const ExplorarPage({super.key});

  @override
  ConsumerState<ExplorarPage> createState() => _ExplorarPageState();
}

class _ExplorarPageState extends ConsumerState<ExplorarPage> {
  String _busqueda = '';
  TipoComida? _tipo;
  Origen _origen = Origen.todas;
  FiltrosReceta _filtros = const FiltrosReceta();

  /// Solo las que van con las necesidades del perfil. Prendido de entrada:
  /// a una persona celíaca no se le muestra gluten salvo que lo pida.
  bool _vaConmigo = true;
  bool _soloFavoritas = false;
  OrdenExplorar _orden = OrdenExplorar.valoradas;

  bool get _filtrando => _busqueda.isNotEmpty || _tipo != null || _origen != Origen.todas || _soloFavoritas || !_filtros.vacio;

  bool _coincide(Receta r) => _coincideCon(r, _filtros);

  bool _coincideCon(Receta r, FiltrosReceta filtros) {
    if (_soloFavoritas && !(ref.read(favoritasProvider).value ?? const {}).contains(r.id)) return false;
    if (_tipo != null && r.tipoComida != _tipo) return false;
    if (_origen == Origen.gente && !r.esDeComunidad) return false;
    if (_origen == Origen.cuchara && r.esDeComunidad) return false;
    return filtros.admite(r);
  }

  /// Ordena sin perder el orden original en los empates (List.sort no es estable).
  List<Receta> _ordenar(List<Receta> lista, Map<String, Puntaje> puntajes) {
    final indice = {for (final (i, r) in lista.indexed) r: i};
    int Function(Receta, Receta) criterio = switch (_orden) {
      OrdenExplorar.valoradas => (a, b) =>
          (puntajes[b.ref]?.ranking ?? 0).compareTo(puntajes[a.ref]?.ranking ?? 0),
      // Las de la gente ya vienen de la más nueva a la más vieja; las de
      // Cuchara no tienen fecha y van después.
      OrdenExplorar.nuevas => (a, b) => (b.esDeComunidad ? 1 : 0).compareTo(a.esDeComunidad ? 1 : 0),
      OrdenExplorar.livianas => (a, b) => a.kcal.compareTo(b.kcal),
      OrdenExplorar.baratas => (a, b) => a.costo.compareTo(b.costo),
    };
    return [...lista]..sort((a, b) {
        final c = criterio(a, b);
        return c != 0 ? c : indice[a]!.compareTo(indice[b]!);
      });
  }

  Future<void> _subir() async {
    if (!await asegurarCuenta(context, ref, motivo: 'Entrá para compartir tus recetas.'.tr)) return;
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditorRecetaPage(compartir: true)));
  }

  void _abrir(Receta r) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetalleRecetaPage(receta: r, desdeParaVos: true)));

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final hayComunidad = ref.watch(comunidadDisponibleProvider);
    final oficiales = ref.watch(recetasProvider);
    final comunidad = hayComunidad ? ref.watch(comunidadProvider) : const AsyncData(<Receta>[]);
    final puntajes = hayComunidad ? ref.watch(puntajesProvider) : const <String, Puntaje>{};
    final preferencias = ref.watch(preferenciasEfectivasProvider).value ?? const {};
    final favoritas = ref.watch(favoritasProvider).value ?? const <String>{};
    final vaConmigo = ref.watch(vaConmigoProvider).value;

    var todas = <Receta>[];
    final Widget cuerpo;
    if (oficiales case AsyncData(value: final ofi)) {
      todas = [...comunidad.value ?? const <Receta>[], ...ofi];
      if (_vaConmigo && vaConmigo != null) todas.retainWhere(vaConmigo);
      final lista = _ordenar(buscarRecetas(todas.where(_coincide), _busqueda), puntajes);
      final destacadas = hayComunidad && !_filtrando
          ? (_ordenar(todas, puntajes)..retainWhere((r) => (puntajes[r.ref]?.cantidad ?? 0) > 0)).take(3).toList()
          : const <Receta>[];
      cuerpo = SliverMainAxisGroup(slivers: [
        if (destacadas.isNotEmpty) ...[
          SliverToBoxAdapter(child: EncabezadoSeccion('Las más valoradas'.tr)),
          SliverList.builder(
            itemCount: destacadas.length,
            itemBuilder: (_, i) => Entrada(
              orden: i,
              child: _FilaDestacada(
                puesto: i + 1,
                receta: destacadas[i],
                puntaje: puntajes[destacadas[i].ref],
                onTap: () => _abrir(destacadas[i]),
              ),
            ),
          ),
        ],
        SliverToBoxAdapter(
          child: _EncabezadoLista(
            titulo: _filtrando ? 'Resultados'.tr : 'Todas las recetas'.tr,
            cantidad: lista.length,
            orden: hayComunidad ? _orden : null,
            onOrden: (o) => setState(() => _orden = o),
          ),
        ),
        if (comunidad is AsyncError)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'No pudimos traer las recetas de la gente. Mostramos las de Cuchara.'.tr,
                style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.error),
              ),
            ),
          ),
        if (comunidad.isLoading && hayComunidad)
          const SliverToBoxAdapter(child: LinearProgressIndicator(minHeight: 2)),
        if (lista.isEmpty)
          SliverToBoxAdapter(child: _vacio())
        else
          SliverList.builder(
            itemCount: lista.length,
            itemBuilder: (_, i) {
              final r = lista[i];
              final evitados = [
                for (final ing in r.ingredientes)
                  if (ing.cantidad > 0 && preferencias.containsKey(ing.alimento.id)) minuscula(ing.nombre),
              ];
              final porNecesidad = r.ingredientes
                  .any((i) => i.cantidad > 0 && preferencias[i.alimento.id]?.motivo == Motivo.necesidad);
              // Las primeras entran escalonadas; las que aparecen al bajar, sin demora.
              return Entrada(
                orden: i < 8 ? i + 2 : 0,
                child: _FilaExplorar(
                  receta: r,
                  puntaje: puntajes[r.ref],
                  favorita: favoritas.contains(r.id),
                  aviso: evitados.isEmpty
                      ? null
                      : !porNecesidad
                          ? 'Lleva ${enumerar(evitados)}, que no comés'.tr
                          : (vaConmigo?.call(r) ?? true)
                              ? 'Te cambiamos ${enumerar(evitados)}'.tr
                              : 'Lleva ${enumerar(evitados)}, que no va con vos'.tr,
                  conAutor: hayComunidad,
                  onTap: () => _abrir(r),
                ),
              );
            },
          ),
      ]);
    } else if (oficiales is AsyncError) {
      cuerpo = SliverFillRemaining(
        hasScrollBody: false,
        child: ErrorConReintento(
          mensaje: 'No pudimos cargar las recetas.'.tr,
          onReintentar: () => ref.invalidate(recetasProvider),
        ),
      );
    } else {
      cuerpo = const SliverFillRemaining(child: Center(child: CircularProgressIndicator()));
    }

    return RefreshIndicator(
      onRefresh: () async {
        if (hayComunidad) refrescarComunidad(ref);
        await ref.read(comunidadProvider.future).catchError((_) => <Receta>[]);
      },
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverAppBar.large(
            title: Text('Explorar'.tr),
            actions: [
              if (hayComunidad)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: FilledButton.tonalIcon(
                    onPressed: _subir,
                    icon: const Icon(Icons.add),
                    label: Text('Subir receta'.tr),
                  ),
                ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: CampoBusqueda(
                pregunta: hayComunidad ? 'Receta, ingrediente o persona'.tr : 'Buscar receta o ingrediente'.tr,
                alCambiar: (v) => setState(() => _busqueda = v),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: OutlinedButton.icon(
                onPressed: () =>
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ConLoQueTengoPage())),
                icon: const Icon(Icons.kitchen_outlined),
                label: Text('Con lo que tengo'.tr),
              ),
            ),
          ),
          if (hayComunidad)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: SegmentedButton<Origen>(
                  showSelectedIcon: false,
                  segments: [for (final o in Origen.values) ButtonSegment(value: o, label: Text(o.etiqueta))],
                  selected: {_origen},
                  onSelectionChanged: (v) => setState(() => _origen = v.first),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      avatar: const Icon(Icons.tune, size: 18),
                      showCheckmark: false,
                      label: Text(_filtros.vacio ? 'Filtros'.tr : 'Filtros (${_filtros.cantidad})'.tr),
                      selected: !_filtros.vacio,
                      onSelected: (_) => mostrarFiltros(
                        context,
                        filtros: _filtros,
                        onCambio: (f) => setState(() => _filtros = f),
                        cuantas: (f) => buscarRecetas(
                          todas.where((r) => _coincideCon(r, f)),
                          _busqueda,
                        ).length,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      avatar: Icon(_soloFavoritas ? Icons.favorite : Icons.favorite_border, size: 18),
                      showCheckmark: false,
                      label: Text('Favoritas'.tr),
                      selected: _soloFavoritas,
                      onSelected: (si) => setState(() => _soloFavoritas = si),
                    ),
                  ),
                  if (vaConmigo != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text('Va conmigo'.tr),
                        selected: _vaConmigo,
                        onSelected: (si) => setState(() => _vaConmigo = si),
                      ),
                    ),
                  for (final t in TipoComida.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(t.etiqueta),
                        selected: _tipo == t,
                        onSelected: (sel) => setState(() => _tipo = sel ? t : null),
                      ),
                    ),
                ],
              ),
            ),
          ),
          cuerpo,
          const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
          const FinSeguro(),
        ],
      ),
    );
  }

  Widget _vacio() {
    final tema = Theme.of(context);
    if (_soloFavoritas && (ref.read(favoritasProvider).value ?? const {}).isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Todavía no tenés favoritas.'.tr, style: tema.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Abrí una receta y tocá el corazón para tenerla siempre a mano acá.'.tr,
              style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      );
    }
    final soloGente = _origen == Origen.gente && _tipo == null && _busqueda.isEmpty && _filtros.vacio;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Nada con eso todavía.'.tr, style: tema.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            soloGente
                ? 'La comunidad recién arranca. Compartí la primera receta.'.tr
                : !_filtros.vacio
                    ? 'Probá sacando algún filtro.'.tr
                    : _tipo == null
                    ? 'Probá con otro ingrediente o con el nombre de la receta.'.tr
                    : 'Probá sacando el filtro de ${_tipo!.etiqueta.toLowerCase()}.'.tr,
            style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
          if (soloGente) ...[
            const SizedBox(height: 12),
            FilledButton.tonalIcon(onPressed: _subir, icon: const Icon(Icons.add), label: Text('Compartir una receta'.tr)),
          ],
        ],
      ),
    );
  }
}

/// "Todas las recetas · 42" con el orden a la derecha.
class _EncabezadoLista extends StatelessWidget {
  const _EncabezadoLista({required this.titulo, required this.cantidad, this.orden, required this.onOrden});

  final String titulo;
  final int cantidad;
  final OrdenExplorar? orden;
  final ValueChanged<OrdenExplorar> onOrden;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: titulo, style: tema.textTheme.titleSmall?.copyWith(color: esquema.primary)),
                TextSpan(
                  text: '  $cantidad',
                  style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant, fontFeatures: cifras),
                ),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (orden != null)
            MenuAnchor(
              menuChildren: [
                for (final o in OrdenExplorar.values)
                  MenuItemButton(
                    leadingIcon: Icon(o.icono, size: 20),
                    trailingIcon: o == orden ? const Icon(Icons.check, size: 18) : null,
                    onPressed: () => onOrden(o),
                    child: Text(o.etiqueta),
                  ),
              ],
              builder: (context, menu, _) => TextButton.icon(
                onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.expand_more, size: 18),
                label: Text(orden!.etiqueta),
              ),
            ),
        ],
      ),
    );
  }
}

/// Quién la hizo: "Cuchara" para las oficiales, "por Ana" para las de la gente.
String _autor(Receta r) => r.esDeComunidad ? 'por ${r.autorNombre ?? 'alguien'.tr}'.tr : 'Cuchara';

/// Una fila de la lista: nombre, autor y contexto, estrellas, kcal a la derecha.
class _FilaExplorar extends StatelessWidget {
  const _FilaExplorar({
    required this.receta,
    required this.puntaje,
    required this.onTap,
    required this.conAutor,
    this.favorita = false,
    this.aviso,
  });

  final Receta receta;
  final Puntaje? puntaje;
  final VoidCallback onTap;
  final bool conAutor;
  final bool favorita;
  final String? aviso;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant);
    final contexto = [
      if (conAutor) _autor(receta),
      receta.tipoComida.etiqueta,
      if (receta.tiempoMinutos != null) '${receta.tiempoMinutos} min',
    ].join(' · ');
    final hayEstrellas = (puntaje?.cantidad ?? 0) > 0;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: receta.titulo),
                      if (favorita) ...[
                        const TextSpan(text: '  '),
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Icon(Icons.favorite, size: 16, color: esquema.primary, semanticLabel: 'Favorita'.tr),
                        ),
                      ],
                    ]),
                    style: tema.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  if (aviso != null)
                    Text(aviso!, style: secundario?.copyWith(color: esquema.primary))
                  else
                    Text.rich(
                      TextSpan(children: [
                        if (hayEstrellas) ...[
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: EstrellasCompactas(puntaje, estilo: secundario),
                          ),
                          const TextSpan(text: '  '),
                        ],
                        TextSpan(text: contexto),
                      ]),
                      style: secundario,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            KcalYPrecio(kcal: receta.kcal, costo: receta.costo),
          ],
        ),
      ),
    );
  }
}

/// Las tres mejores, con el puesto grande al costado.
class _FilaDestacada extends StatelessWidget {
  const _FilaDestacada({required this.puesto, required this.receta, required this.puntaje, required this.onTap});

  final int puesto;
  final Receta receta;
  final Puntaje? puntaje;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final p = puntaje ?? Puntaje.nada;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
        child: Row(
          children: [
            SizedBox(
              width: 48,
              child: Align(
                alignment: Alignment.centerLeft,
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: puesto == 1 ? esquema.secondaryContainer : esquema.surfaceContainerHighest,
                  child: Text(
                    '$puesto',
                    style: tema.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: puesto == 1 ? esquema.onSecondaryContainer : esquema.onSurfaceVariant,
                      fontFeatures: cifras,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(receta.titulo, style: tema.textTheme.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      FilaEstrellas(p.promedio, tamano: 16),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${promedioLegible(p.promedio)} · ${_autor(receta)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            KcalYPrecio(kcal: receta.kcal, costo: receta.costo),
          ],
        ),
      ),
    );
  }
}
