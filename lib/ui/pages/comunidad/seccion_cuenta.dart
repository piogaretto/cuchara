import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../state/comunidad.dart';
import '../../widgets/comunes.dart';
import 'cuenta_page.dart';
import 'lista_recetas_page.dart';
import '../../../l10n/traducir.dart';

/// Arriba de todo en el perfil: quién sos en la comunidad y tus listas, o
/// cómo entrar. Cerrar sesión y borrar la cuenta están en Ajustes.
/// No se muestra si la app no tiene comunidad.
class TarjetaCuenta extends ConsumerWidget {
  const TarjetaCuenta({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(comunidadDisponibleProvider)) return const SizedBox.shrink();
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant);
    final cuenta = ref.watch(cuentaProvider).value;
    final pendientes = ref.watch(pendientesProvider).value?.length ?? 0;

    void abrir(ListaComunidad l) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => ListaRecetasPage(lista: l)));

    if (cuenta == null) {
      return Bloque(
        titulo: 'Tu cuenta'.tr,
        icono: Icons.person_outline,
        bajada: 'Entrá para subir tus recetas, guardar las de otros y calificarlas.'.tr,
        children: [
          FilledButton.tonal(onPressed: () => asegurarCuenta(context, ref), child: Text('Entrar o crear cuenta'.tr)),
        ],
      );
    }

    Widget fila(IconData icono, String titulo, VoidCallback onTap, [Widget? extra]) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icono),
      title: Text(titulo),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [?extra, const Icon(Icons.chevron_right)]),
      onTap: onTap,
    );

    final inicial = cuenta.nombre.trim().isEmpty ? '?' : cuenta.nombre.trim()[0].toUpperCase();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: esquema.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: esquema.secondaryContainer,
                    foregroundColor: esquema.onSecondaryContainer,
                    child: Text(
                      inicial,
                      style: tema.textTheme.titleLarge?.copyWith(color: esquema.onSecondaryContainer),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(cuenta.nombre, style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                        if (cuenta.email != null)
                          Text(cuenta.email!, style: secundario, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              fila(Icons.menu_book_outlined, 'Mis recetas'.tr, () => abrir(ListaComunidad.mias)),
              fila(Icons.bookmark_border, 'Guardadas'.tr, () => abrir(ListaComunidad.guardadas)),
              if (cuenta.esModerador)
                fila(
                  Icons.fact_check_outlined,
                  'Para revisar'.tr,
                  () => abrir(ListaComunidad.moderacion),
                  pendientes > 0 ? Badge.count(count: pendientes) : null,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// En Ajustes: cerrar sesión y borrar la cuenta. Solo con una sesión abierta.
class AjustesCuenta extends ConsumerWidget {
  const AjustesCuenta({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(comunidadDisponibleProvider)) return const SizedBox.shrink();
    final cuenta = ref.watch(cuentaProvider).value;
    if (cuenta == null) return const SizedBox.shrink();
    final esquema = Theme.of(context).colorScheme;
    return Bloque(
      titulo: 'Tu cuenta'.tr,
      icono: Icons.person_outline,
      bajada: '${cuenta.nombre}${cuenta.email == null ? '' : ' · ${cuenta.email}'}',
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.logout),
          title: Text('Cerrar sesión'.tr),
          onTap: () async {
            // Las copias primero: al salir se vuelven a leer.
            await borrarCopias(ref);
            await ref.read(repositorioComunidadProvider).salir();
          },
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.delete_outline, color: esquema.error),
          title: Text('Borrar cuenta'.tr, style: TextStyle(color: esquema.error)),
          subtitle: Text('Se borran tu cuenta y las recetas que subiste.'.tr),
          onTap: () => _borrarCuenta(context, ref),
        ),
      ],
    );
  }

  Future<void> _borrarCuenta(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('¿Borrar tu cuenta?'.tr),
        content: Text(
          'Se borran tu cuenta y todas las recetas que subiste. '
                  'Tu perfil y tus alimentos quedan en este teléfono.'
              .tr,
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
      await borrarCopias(ref);
      refrescarComunidad(ref);
    } catch (e) {
      if (context.mounted) avisar(context, e);
    }
  }
}
