import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/analisis_dia.dart';
import '../../logic/calculo_calorico.dart';
import '../../logic/frecuentes.dart';
import '../../logic/logros.dart';
import '../../logic/plan.dart';
import '../../models/dia.dart';
import '../../models/diario.dart';
import '../../models/receta.dart';
import '../../state/comunidad.dart';
import '../../state/entrenamientos.dart';
import '../../state/juego.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import '../widgets/hoja.dart';
import '../widgets/no_va.dart';
import '../widgets/porciones.dart';
import 'lista_compras_page.dart';
import 'mi_dia_page.dart';

/// Cuántos días se planifican, con el de hoy.
const diasDelPlan = 7;

void abrirPlan(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlanPage()));

double _kcal(Iterable<List<Consumo>> consumos) =>
    consumos.expand((c) => c).fold(0, (s, c) => s + c.alimento.kcalPor100 * c.cantidad / 100);

/// Qué se va a comer cada día de la semana. Lo de hoy son las guardadas de
/// Mi día; lo de los días que vienen pasa ahí solo cuando llega el día.
class PlanPage extends ConsumerWidget {
  const PlanPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final hoy = ref.watch(hoyProvider);
    final claveHoy = claveFecha(hoy);
    final plan = ref.watch(planProvider).value ?? const {};
    final guardadas = ref.watch(diaProvider).value ?? const <EntradaDia>[];
    final comido = ref.watch(diarioProvider).value?[claveHoy] ?? const <EntradaDia>[];
    final consumosPlan = ref.watch(consumosDelPlanProvider).value;
    final consumosGuardadas = ref.watch(consumosGuardadasProvider).value;
    final consumosComidos = ref.watch(consumosDelDiarioProvider(claveHoy)).value;
    final perfil = ref.watch(perfilProvider).value;
    final perfilHoy = ref.watch(perfilHoyProvider).value ?? perfil;
    final opciones = ref.watch(recetasParaPlanificarProvider).value;
    final dias = diasDesde(hoy, diasDelPlan);
    final claves = [for (final d in dias) claveFecha(d)];
    final futuros = {for (final k in claves.skip(1)) k: plan[k] ?? const <EntradaDia>[]};
    final hayAlgo = guardadas.isNotEmpty || futuros.values.any((e) => e.isNotEmpty);

    void avisar(String texto, Future<void> Function() deshacer) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(texto),
        action: SnackBarAction(label: 'Deshacer'.tr, onPressed: deshacer),
        persist: false,
      ));

    Future<void> completar() async {
      final tipos = await ref.read(tiposDeRecetaProvider.future);
      // De hoy, solo las comidas que faltan y todavía no pasaron.
      final ahora = comidasPrincipales.indexOf(comidaDeLaHora(ref.read(relojProvider)()));
      final hechas = {for (final t in comidasAnotadas(comido, tipos)) lugarDe(t)};
      final nuevo = completarSemana(
        {claveHoy: guardadas, ...futuros},
        porComida: opciones ?? const {},
        tipos: tipos,
        yaHechas: {
          claveHoy: {...hechas, ...comidasPrincipales.take(ahora)},
        },
      );
      final deHoy = nuevo.remove(claveHoy)!.skip(guardadas.length).toList();
      final sumadas = deHoy.length +
          nuevo.entries.fold<int>(0, (s, e) => s + e.value.length - futuros[e.key]!.length);
      if (sumadas == 0) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('Tu semana ya está completa.'.tr)));
        return;
      }
      final dia = ref.read(diaProvider.notifier);
      final n = ref.read(planProvider.notifier);
      for (final e in deHoy) {
        await dia.agregar(e);
      }
      await n.ponerDias(nuevo);
      if (!context.mounted) return;
      avisar(sumadas == 1 ? 'Sumamos 1 receta a tu semana.'.tr : 'Sumamos $sumadas recetas a tu semana.'.tr, () async {
        for (final e in deHoy) {
          await dia.quitarEntrada(e);
        }
        await n.ponerDias(futuros);
      });
    }

    Future<void> vaciar() async {
      final n = ref.read(planProvider.notifier);
      await n.ponerDias({for (final k in futuros.keys) k: const []});
      if (context.mounted) avisar('Vaciaste los próximos días.'.tr, () => n.ponerDias(futuros));
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: Text('Tu semana'.tr),
            actions: [
              if (futuros.values.any((e) => e.isNotEmpty))
                TextButton(onPressed: vaciar, child: Text('Vaciar'.tr)),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Elegí qué comer cada día. Cuando llega el día, aparece en Mi día para marcarlo.'.tr,
                    style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      if (perfil != null)
                        FilledButton.tonalIcon(
                          onPressed: opciones == null ? null : completar,
                          icon: const Icon(Icons.auto_awesome_outlined),
                          label: Text('Completar por mí'.tr),
                        ),
                      if (hayAlgo)
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const ListaComprasPage(dias: diasDelPlan)),
                          ),
                          icon: const Icon(Icons.shopping_cart_outlined),
                          label: Text('Lista de compras'.tr),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SliverList.list(
            children: [
              for (final (i, d) in dias.indexed)
                if (i == 0)
                  _Dia(
                    fecha: d,
                    hoy: hoy,
                    entradas: guardadas,
                    consumos: consumosGuardadas,
                    kcalComidas: _kcal(consumosComidos ?? const []),
                    meta: perfilHoy == null ? null : metaDiaria(perfilHoy),
                    editor: EditorGuardadas(ref.read(diaProvider.notifier)),
                  )
                else
                  _Dia(
                    fecha: d,
                    hoy: hoy,
                    entradas: futuros[claves[i]]!,
                    consumos: consumosPlan?[claves[i]],
                    meta: perfil == null ? null : metaDiaria(perfil),
                    editor: EditorPlan(ref.read(planProvider.notifier), claves[i]),
                  ),
            ],
          ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
          const FinSeguro(),
        ],
      ),
    );
  }
}

/// Un día: sus recetas por comida y cuánto suman contra la meta.
class _Dia extends ConsumerWidget {
  const _Dia({
    required this.fecha,
    required this.hoy,
    required this.entradas,
    required this.consumos,
    required this.meta,
    required this.editor,
    this.kcalComidas = 0,
  });

  final DateTime fecha;
  final DateTime hoy;
  final List<EntradaDia> entradas;
  final List<List<Consumo>>? consumos;
  final double? meta;
  final EditorDia editor;

  /// Lo que ya se comió ese día.
  final double kcalComidas;

  String get _nombre {
    if (fecha == DateTime(hoy.year, hoy.month, hoy.day + 1)) return 'Mañana'.tr;
    final f = fechaLegible(fecha, hoy);
    return '${f[0].toUpperCase()}${f.substring(1)}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final catalogo = ref.watch(catalogoProvider).value;
    final recetas = {for (final r in ref.watch(recetasDisponiblesProvider).value ?? const <Receta>[]) r.id: r};
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant, fontFeatures: cifras);
    // De una olla se come una porción por día: el resto queda guardado.
    double parte(int i) => switch (entradas[i]) {
          EntradaReceta(:final porciones) when porciones > 1 => 1 / porciones,
          _ => 1,
        };
    double kcalDe(int i) =>
        consumos == null || i >= consumos!.length ? 0 : _kcal([consumos![i]]) * parte(i);
    final total = [for (var i = 0; i < entradas.length; i++) kcalDe(i)].fold(kcalComidas, (s, k) => s + k);

    TipoComida? comida(EntradaDia e) => switch (e) {
          EntradaReceta(:final recetaId) => recetas[recetaId]?.tipoComida,
          EntradaAlimento(:final comida) => comida,
        };
    int orden(EntradaDia e) => switch (comida(e)) {
          null => comidasPrincipales.length,
          final t => comidasPrincipales.indexOf(lugarDe(t)),
        };
    // Por comida, y en cada una como se fueron eligiendo.
    final filas = [for (var i = 0; i < entradas.length; i++) i]
      ..sort((a, b) => orden(entradas[a]) != orden(entradas[b]) ? orden(entradas[a]) - orden(entradas[b]) : a - b);

    return Padding(
      key: Key('plan-${claveFecha(fecha)}'),
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_nombre, style: tema.textTheme.titleLarge),
                      Text(
                        total < 1
                            ? 'Nada elegido todavía'.tr
                            : meta == null
                                ? '${total.round()} kcal'
                                : '${total.round()} de ${meta!.round()} kcal'.tr,
                        style: secundario,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: Key('agregar-${claveFecha(fecha)}'),
                  tooltip: 'Agregar receta'.tr,
                  onPressed: () => agregarRecetaAlDia(context, editor),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
          ),
          for (final i in filas)
            ListTile(
              contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
              title: Text(nombreDeEntrada(entradas[i], recetas, catalogo)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text([
                    ?comida(entradas[i])?.etiqueta,
                    if (entradas[i] case EntradaReceta(:final porciones) when porciones != 1) porcionesLegibles(porciones),
                  ].join(' · ')),
                  if (entradas[i] case EntradaReceta(:final recetaId)) AvisoNoVa(recetas[recetaId]),
                ],
              ),
              trailing: consumos == null || i >= consumos!.length
                  ? null
                  : Text('${kcalDe(i).round()} kcal', style: secundario),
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
        ],
      ),
    );
  }
}
