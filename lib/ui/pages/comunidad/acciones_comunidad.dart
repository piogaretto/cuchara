import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/comunidad.dart';
import '../../../models/receta.dart';
import '../../../state/comunidad.dart';
import 'cuenta_page.dart';
import 'editor_receta_page.dart';
import '../../widgets/hoja.dart';

/// "por Ana · Almuerzo" (o "En revisión") para las listas.
String detalleComunidad(Receta r) => [
      if (r.autorNombre != null) 'por ${r.autorNombre}',
      if (r.estado != EstadoReceta.publicada) r.estado.etiqueta,
      r.tipoComida.etiqueta,
    ].join(' · ');

/// Autor, guardar, reportar y, según quién mire, editar o moderar.
/// Va en el detalle de una receta de la comunidad.
class AccionesComunidad extends ConsumerWidget {
  const AccionesComunidad({super.key, required this.receta});

  final Receta receta;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final cuenta = ref.watch(cuentaProvider).value;
    final inter = ref.watch(interaccionesProvider).value ?? const Interacciones();
    final mia = cuenta?.id == receta.autorId;
    final publicada = receta.estado == EstadoReceta.publicada;
    final guardada = inter.guardadas.contains(receta.id);

    Future<void> conCuenta(String motivo, Future<void> Function() accion) async {
      if (!await asegurarCuenta(context, ref, motivo: motivo)) return;
      try {
        await accion();
      } catch (e) {
        if (context.mounted) avisar(context, e);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(
          'Receta de ${mia ? 'vos' : receta.autorNombre ?? 'la comunidad'}',
          style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
        ),
        if (!publicada) ...[
          const SizedBox(height: 8),
          Text(
            switch (receta.estado) {
              EstadoReceta.borrador => 'Privada: solo la ves vos.',
              EstadoReceta.pendiente => 'En revisión: cuando se apruebe aparece en Explorar.',
              EstadoReceta.rechazada =>
                'No se aprobó${receta.motivoRechazo == null ? '' : ': ${receta.motivoRechazo}'}. Podés editarla y volver a enviarla.',
              EstadoReceta.publicada => '',
            },
            style: tema.textTheme.bodyMedium?.copyWith(color: esquema.primary),
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (publicada) ...[
              FilterChip(
                avatar: Icon(guardada ? Icons.bookmark : Icons.bookmark_border, size: 18),
                showCheckmark: false,
                label: Text(guardada ? 'En Para vos' : 'Guardar'),
                tooltip: 'Las guardadas aparecen en Para vos, adaptadas a vos',
                selected: guardada,
                onSelected: (_) => conCuenta(
                  'Entrá para guardar recetas y verlas adaptadas en Para vos.',
                  () => ref.read(interaccionesProvider.notifier).alternarGuardada(receta.id),
                ),
              ),
            ],
            if (mia)
              ActionChip(
                avatar: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Editar'),
                onPressed: () async {
                  final ok = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(builder: (_) => EditorRecetaPage(receta: receta)),
                  );
                  if (ok == true && context.mounted) Navigator.of(context).pop();
                },
              ),
            if (mia && receta.estado == EstadoReceta.borrador)
              ActionChip(
                avatar: const Icon(Icons.public, size: 18),
                label: const Text('Compartir'),
                tooltip: 'La revisamos y aparece en Explorar',
                onPressed: () => _visibilidad(context, ref, compartir: true),
              ),
            if (mia && (receta.estado == EstadoReceta.pendiente || publicada))
              ActionChip(
                avatar: const Icon(Icons.lock_outline, size: 18),
                label: const Text('Hacer privada'),
                tooltip: 'Sale de Explorar y queda solo para vos',
                onPressed: () => _visibilidad(context, ref, compartir: false),
              ),
            if (mia || (cuenta?.esModerador ?? false))
              ActionChip(
                avatar: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Borrar'),
                onPressed: () => _borrar(context, ref),
              ),
            if (publicada && !mia)
              ActionChip(
                avatar: const Icon(Icons.flag_outlined, size: 18),
                label: const Text('Reportar'),
                onPressed: () => conCuenta('Entrá para reportar una receta.', () => _reportar(context, ref)),
              ),
          ],
        ),
        if ((cuenta?.esModerador ?? false) && receta.estado == EstadoReceta.pendiente) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => _moderar(context, ref, publicar: true),
                  child: const Text('Publicar'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _moderar(context, ref, publicar: false),
                  child: const Text('Rechazar'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _visibilidad(BuildContext context, WidgetRef ref, {required bool compartir}) async {
    final mensajero = ScaffoldMessenger.of(context);
    try {
      await ref.read(repositorioComunidadProvider).cambiarVisibilidad(receta.id, compartir: compartir);
      refrescarComunidad(ref);
      mensajero.showSnackBar(SnackBar(
        content: Text(compartir
            ? 'Enviada. Cuando esté aprobada aparece en Explorar.'
            : 'Ahora es privada. Si la volvés a compartir, la revisamos de nuevo.'),
      ));
      if (context.mounted) Navigator.of(context).pop();
    } catch (e) {
      if (context.mounted) avisar(context, e);
    }
  }

  Future<void> _borrar(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Borrar la receta?'),
        content: const Text('Se borra para todos y no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(repositorioComunidadProvider).borrarReceta(receta.id);
      refrescarComunidad(ref);
      if (context.mounted) Navigator.of(context).pop();
    } catch (e) {
      if (context.mounted) avisar(context, e);
    }
  }

  Future<void> _reportar(BuildContext context, WidgetRef ref) async {
    final elegido = await mostrarHoja<MotivoReporte>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('¿Qué pasa con esta receta?', style: Theme.of(c).textTheme.titleLarge),
            ),
            for (final m in MotivoReporte.values)
              ListTile(title: Text(m.etiqueta), onTap: () => Navigator.of(c).pop(m)),
          ],
        )),
      ),
    );
    if (elegido == null) return;
    await ref.read(repositorioComunidadProvider).reportar(receta.id, elegido, null);
    if (context.mounted) {
      avisar(context, const ErrorComunidad('Gracias. La vamos a revisar.'));
    }
  }

  Future<void> _moderar(BuildContext context, WidgetRef ref, {required bool publicar}) async {
    String? motivo;
    if (!publicar) {
      final control = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Rechazar receta'),
          content: TextField(
            controller: control,
            autofocus: true,
            maxLength: 300,
            decoration: const InputDecoration(labelText: 'Motivo (lo ve el autor)'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Rechazar')),
          ],
        ),
      );
      motivo = control.text;
      control.dispose();
      if (ok != true) return;
    }
    try {
      await ref.read(repositorioComunidadProvider).moderar(receta.id, publicar: publicar, motivo: motivo);
      refrescarComunidad(ref);
      if (context.mounted) Navigator.of(context).pop();
    } catch (e) {
      if (context.mounted) avisar(context, e);
    }
  }
}
