import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/buscar_alimentos.dart';
import '../../logic/con_lo_que_tengo.dart';
import '../../logic/texto.dart';
import '../../models/alimento.dart';
import '../../models/receta.dart';
import '../../state/providers.dart';
import '../widgets/campo_busqueda.dart';
import '../widgets/comunes.dart';
import '../widgets/hoja.dart';
import 'detalle_receta_page.dart';

/// Se marca lo que hay en casa y aparecen las recetas que se pueden hacer ya
/// y las que están cerca, con lo que les falta.
class ConLoQueTengoPage extends ConsumerStatefulWidget {
  const ConLoQueTengoPage({super.key});

  @override
  ConsumerState<ConLoQueTengoPage> createState() => _ConLoQueTengoPageState();
}

class _ConLoQueTengoPageState extends ConsumerState<ConLoQueTengoPage> {
  static const _sugeridos = 16;
  static const _hallados = 6;

  /// Cuántos de los marcados se ven sin desplegar, para no tapar las recetas.
  static const _aLaVista = 9;
  bool _verTodos = false;

  /// La primera vez, las sugerencias van todas a la vista y no se mueven
  /// mientras se marca. Si al entrar ya había algo, en una sola fila.
  bool? _primeraVez;

  String _q = '';
  TipoComida? _tipo;

  /// Cambia al marcar algo buscado: el buscador arranca vacío para el que sigue.
  int _busquedas = 0;

  void _alternar(Alimento a) {
    HapticFeedback.selectionClick();
    ref.read(enCasaProvider.notifier).alternar(a.id);
    if (_q.isEmpty) return;
    setState(() {
      _q = '';
      _busquedas++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    final catalogo = ref.watch(catalogoProvider).value;
    final tengo = ref.watch(enCasaProvider).value ?? const <String>{};
    final paraMarcar = ref.watch(alimentosParaMarcarProvider).value;
    final recetas = ref.watch(recetasConLoQueTengoProvider);

    // Lo último que se marcó, primero: se ve que entró.
    final marcados = [for (final id in tengo) ?catalogo?.buscar(id)].reversed.toList();
    final plegados = !_verTodos && marcados.length > _aLaVista + 1;
    final sugeridos =
        (paraMarcar?.usados ?? const <Alimento>[]).where((a) => !tengo.contains(a.id)).take(_sugeridos).toList();
    final hallados = _q.isEmpty || paraMarcar == null
        ? const <Alimento>[]
        : buscarAlimentos(paraMarcar.todos, _q).take(_hallados).toList();
    final lista = [
      for (final r in recetas.value ?? const <RecetaConLoQueTengo>[])
        if (_tipo == null || r.receta.tipoComida == _tipo) r,
    ];
    final ya = [for (final r in lista) if (r.sePuedeYa) r];
    final casi = [for (final r in lista) if (!r.sePuedeYa) r];
    // Con el aceite solo todavía no se marcó nada.
    final sinMarcar = tengo.every(enCasaDeEntrada.contains);
    if (ref.watch(enCasaProvider).hasValue) _primeraVez ??= sinMarcar;

    Widget chip(Alimento a) => FilterChip(
          key: Key('en-casa-${a.id}'),
          label: Text(_corto(a)),
          selected: tengo.contains(a.id),
          onSelected: (_) => _alternar(a),
        );
    Widget varios(List<Widget> chips) =>
        Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Wrap(spacing: 8, children: chips));

    List<Widget> seccion(String titulo, List<RecetaConLoQueTengo> recetas) => [
          if (recetas.isNotEmpty) ...[
            SliverToBoxAdapter(child: EncabezadoSeccion('$titulo (${recetas.length})')),
            SliverList.builder(itemCount: recetas.length, itemBuilder: (_, i) => _Fila(recetas[i])),
          ],
        ];

    return Scaffold(
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverAppBar.large(
            title: Text('Con lo que tengo'.tr),
            actions: [
              if (tengo.isNotEmpty)
                TextButton(
                  onPressed: ref.read(enCasaProvider.notifier).vaciar,
                  child: Text('Desmarcar todo'.tr),
                ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                'Marcá lo que hay en casa. Queda guardado para la próxima. La sal y las especias no hace falta marcarlas.'.tr,
                style: secundario,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: CampoBusqueda(
                key: ValueKey(_busquedas),
                autofoco: _busquedas > 0,
                pregunta: 'Buscar un ingrediente'.tr,
                alCambiar: (v) => setState(() => _q = v),
              ),
            ),
          ),
          if (_q.isNotEmpty) ...[
            if (hallados.isEmpty && paraMarcar != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: Text('Ninguna receta usa eso. Probá con otro nombre.'.tr, style: secundario),
                ),
              ),
            SliverList.list(
              children: [
                for (final a in hallados)
                  ListTile(
                    title: Text(a.nombre),
                    trailing: Icon(
                      tengo.contains(a.id) ? Icons.check_circle : Icons.add_circle_outline,
                      color: tengo.contains(a.id) ? tema.colorScheme.primary : null,
                      semanticLabel: tengo.contains(a.id) ? 'Lo tengo'.tr : 'Marcar'.tr,
                    ),
                    onTap: () => _alternar(a),
                  ),
              ],
            ),
          ],
          if (marcados.isNotEmpty) ...[
            SliverToBoxAdapter(child: EncabezadoSeccion('Lo que tenés (${marcados.length})'.tr)),
            SliverToBoxAdapter(
              child: varios([
                for (final a in plegados ? marcados.take(_aLaVista) : marcados) chip(a),
                if (plegados)
                  ActionChip(
                    label: Text('Ver ${marcados.length - _aLaVista} más'.tr),
                    onPressed: () => setState(() => _verTodos = true),
                  ),
              ]),
            ),
          ],
          if (sugeridos.isNotEmpty) ...[
            SliverToBoxAdapter(child: EncabezadoSeccion('Lo que más usan las recetas'.tr)),
            SliverToBoxAdapter(
              child: _primeraVez ?? true
                  ? varios([for (final a in sugeridos) chip(a)])
                  : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        spacing: 8,
                        children: [for (final a in sugeridos) chip(a)],
                      ),
                    ),
            ),
          ],
          if (!sinMarcar)
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Row(
                  children: [
                    for (final t in TipoComida.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(t.etiqueta),
                          selected: _tipo == t,
                          onSelected: (si) => setState(() => _tipo = si ? t : null),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ...seccion('Podés hacerla ya'.tr, ya),
          ...seccion('Te falta poco'.tr, casi),
          if (recetas is AsyncError)
            SliverToBoxAdapter(
              child: ErrorConReintento(
                mensaje: 'No pudimos cargar las recetas.'.tr,
                onReintentar: () => ref.invalidate(recetasProvider),
              ),
            )
          else if (lista.isEmpty && recetas.hasValue && !sinMarcar)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: Text(
                  _tipo == null
                      ? 'Todavía no alcanza para ninguna receta. Marcá alguna cosa más.'.tr
                      : 'Nada para esa comida. Probá con otra o marcá algo más.'.tr,
                  style: secundario,
                ),
              ),
            ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
          const FinSeguro(),
        ],
      ),
    );
  }
}

/// "Porotos negros (secos)" conserva el paréntesis: en lata son otros.
String _corto(Alimento a) => a.nombre.replaceAll(RegExp(r'\s*\((crud[oa]s?|crua?s?)\)'), '');

class _Fila extends StatelessWidget {
  const _Fila(this.r);

  final RecetaConLoQueTengo r;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant);
    final receta = r.receta;
    return InkWell(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => DetalleRecetaPage(receta: receta, desdeParaVos: true, enCasa: r.enCasa),
      )),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(receta.titulo, style: tema.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  if (r.faltan.isNotEmpty)
                    Text(
                      'Te falta: ${enumerar([for (final a in r.faltan) minuscula(a.nombre)])}'.tr,
                      style: tema.textTheme.bodyMedium?.copyWith(color: esquema.primary),
                    ),
                  for (final (de, a) in r.cambios)
                    Text('Con ${minuscula(a.nombre)} en vez de ${minuscula(de.nombre)}'.tr, style: secundario),
                  Text(
                    [
                      receta.tipoComida.etiqueta,
                      if (receta.tiempoMinutos != null) '${receta.tiempoMinutos} min',
                    ].join(' · '),
                    style: secundario,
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
