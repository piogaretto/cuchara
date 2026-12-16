import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../state/comunidad.dart';
import 'cuenta_page.dart';
import 'lista_recetas_page.dart';
import '../../../l10n/traducir.dart';

/// Al pie del perfil: entrar, o mis recetas, guardadas, moderación y salir.
/// No se muestra si la app no tiene comunidad.
class SeccionCuenta extends ConsumerWidget {
  const SeccionCuenta({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(comunidadDisponibleProvider)) return const SizedBox.shrink();
    final tema = Theme.of(context);
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    final cuenta = ref.watch(cuentaProvider).value;
    final pendientes = ref.watch(pendientesProvider).value?.length ?? 0;

    void abrir(ListaComunidad l) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => ListaRecetasPage(lista: l)));

    final hijos = <Widget>[
      const SizedBox(height: 48),
      Text('Comunidad'.tr, style: tema.textTheme.titleLarge),
      const SizedBox(height: 4),
    ];

    if (cuenta == null) {
      hijos.addAll([
        Text('Entrá para subir tus recetas, guardar las de otros y calificarlas.'.tr, style: secundario),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => asegurarCuenta(context, ref),
          child: Text('Entrar o crear cuenta'.tr),
        ),
      ]);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos);
    }

    hijos.addAll([
      Text('${cuenta.nombre}${cuenta.email == null ? '' : ' · ${cuenta.email}'}', style: secundario),
      const SizedBox(height: 8),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.menu_book_outlined),
        title: Text('Mis recetas'.tr),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => abrir(ListaComunidad.mias),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.bookmark_border),
        title: Text('Guardadas'.tr),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => abrir(ListaComunidad.guardadas),
      ),
      if (cuenta.esModerador)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.fact_check_outlined),
          title: Text('Para revisar'.tr),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (pendientes > 0) Badge.count(count: pendientes),
            const Icon(Icons.chevron_right),
          ]),
          onTap: () => abrir(ListaComunidad.moderacion),
        ),
      const SizedBox(height: 8),
      Row(
        children: [
          TextButton(
            onPressed: () => ref.read(repositorioComunidadProvider).salir(),
            child: Text('Cerrar sesión'.tr),
          ),
          const Spacer(),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: tema.colorScheme.error),
            onPressed: () => _borrarCuenta(context, ref),
            child: Text('Borrar cuenta'.tr),
          ),
        ],
      ),
    ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos);
  }

  Future<void> _borrarCuenta(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('¿Borrar tu cuenta?'.tr),
        content: Text(
          'Se borran tu cuenta y todas las recetas que subiste. '
          'Tu perfil y tus alimentos quedan en este teléfono.'.tr,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text('Cancelar'.tr)),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: Text('Borrar'.tr)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(repositorioComunidadProvider).borrarCuenta();
      refrescarComunidad(ref);
    } catch (e) {
      if (context.mounted) avisar(context, e);
    }
  }
}
