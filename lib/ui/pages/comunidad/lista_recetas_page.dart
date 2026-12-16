import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/receta.dart';
import '../../../state/comunidad.dart';
import '../../widgets/comunes.dart';
import '../detalle_receta_page.dart';
import 'acciones_comunidad.dart';
import 'editor_receta_page.dart';
import '../../widgets/hoja.dart';
import '../../../l10n/traducir.dart';

enum ListaComunidad {
  mias('Mis recetas', 'Todavía no subiste ninguna. Tocá "Nueva receta" para empezar.'),
  guardadas('Guardadas', 'Guardá recetas de la comunidad desde Explorar y aparecen acá y en Para vos.'),
  moderacion('Para revisar', 'No hay recetas esperando revisión.');

  const ListaComunidad(this._titulo, this._vacia);
  final String _titulo;
  String get titulo => _titulo.tr;
  final String _vacia;
  String get vacia => _vacia.tr;
}

/// Mis recetas, guardadas o la cola de moderación.
class ListaRecetasPage extends ConsumerWidget {
  const ListaRecetasPage({super.key, required this.lista});

  final ListaComunidad lista;

  FutureProvider<List<Receta>> get _provider => switch (lista) {
        ListaComunidad.mias => misRecetasProvider,
        ListaComunidad.guardadas => guardadasProvider,
        ListaComunidad.moderacion => pendientesProvider,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final recetas = ref.watch(_provider);

    final Widget cuerpo = switch (recetas) {
      AsyncData(value: final l) when l.isEmpty => SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Text(
              lista.vacia,
              style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
          ),
        ),
      AsyncData(value: final l) => SliverList.builder(
          itemCount: l.length,
          itemBuilder: (context, i) => FilaReceta(
            titulo: l[i].titulo,
            detalle: detalleComunidad(l[i]),
            detalleDestacado: l[i].estado == EstadoReceta.rechazada,
            kcal: l[i].kcal,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => DetalleRecetaPage(receta: l[i]),
            )),
          ),
        ),
      AsyncError() => SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorConReintento(
            mensaje: 'No pudimos cargar las recetas.'.tr,
            onReintentar: () => ref.invalidate(_provider),
          ),
        ),
      _ => const SliverFillRemaining(child: Center(child: CircularProgressIndicator())),
    };

    return Scaffold(
      floatingActionButton: lista == ListaComunidad.mias
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const EditorRecetaPage()),
              ),
              icon: const Icon(Icons.add),
              label: Text('Nueva receta'.tr),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(_provider.future),
        child: CustomScrollView(
          slivers: [
            SliverAppBar.large(title: Text(lista.titulo)),
            cuerpo,
            const SliverPadding(padding: EdgeInsets.only(bottom: 96)),
            const FinSeguro(),
          ],
        ),
      ),
    );
  }
}
