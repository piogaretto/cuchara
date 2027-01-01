import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/archivos.dart';
import '../../data/respaldo.dart';
import '../../l10n/traducir.dart';
import '../../models/diario.dart';
import '../../state/providers.dart';
import '../../state/recordatorios.dart';
import '../../state/respaldo.dart';
import '../raiz.dart';
import 'comunes.dart';

/// En Ajustes: guardar todo en un archivo y recuperarlo.
class BloqueTusDatos extends ConsumerWidget {
  const BloqueTusDatos({super.key});

  /// Desde cuándo se sugiere hacer otra copia.
  static const _vieja = Duration(days: 30);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final estado = ref.watch(estadoRespaldoProvider).value;
    final ahora = ref.watch(relojProvider)();
    final ultima = estado?.ultima;
    final vieja = ultima != null && ahora.difference(ultima) > _vieja;

    return Bloque(
      titulo: 'Tus datos'.tr,
      icono: Icons.save_outlined,
      bajada: 'Guardá en un archivo tu perfil, tu diario, tu peso y lo demás, para no perderlos si cambiás de '
              'teléfono. Tiene datos de tu salud: no lo compartas.'
          .tr,
      children: [
        if (estado != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                if (vieja) ...[
                  Icon(Icons.info_outline, size: 18, color: esquema.primary),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    ultima == null
                        ? 'Todavía no guardaste ninguna copia.'.tr
                        : vieja
                            ? 'Tu última copia es del ${_fecha(ultima)}. Conviene guardar una nueva.'.tr
                            : 'Última copia: ${_fecha(ultima)}'.tr,
                    style: tema.textTheme.bodyMedium?.copyWith(color: vieja ? esquema.primary : null),
                  ),
                ),
              ],
            ),
          ),
        FilledButton.tonal(onPressed: () => _guardar(context, ref), child: Text('Guardar una copia'.tr)),
        const SizedBox(height: 4),
        TextButton(onPressed: () => recuperarCopia(context, ref), child: Text('Recuperar una copia'.tr)),
        if (estado?.deshacer case final cuando?)
          TextButton(
            onPressed: () => _deshacer(context, ref),
            child: Text('Deshacer la recuperación del ${_fecha(cuando)}'.tr),
          ),
      ],
    );
  }

  Future<void> _guardar(BuildContext context, WidgetRef ref) async {
    final ahora = ref.read(relojProvider)();
    final repo = ref.read(repositorioRespaldoProvider);
    try {
      final copia = await repo.armar(ahora);
      if (!await ref.read(archivosProvider).guardar('cuchara-${claveFecha(ahora)}.json', copia.escribir())) return;
      await repo.anotarCopia(ahora);
      if (!context.mounted) return;
      ref.invalidate(estadoRespaldoProvider);
      _avisar(context, 'Copia guardada'.tr);
    } catch (_) {
      if (context.mounted) _avisar(context, 'No pudimos guardar la copia. Probá en otra carpeta.'.tr);
    }
  }

  Future<void> _deshacer(BuildContext context, WidgetRef ref) async {
    final ok = await _confirmar(
      context,
      titulo: '¿Volver a lo que tenías antes?'.tr,
      texto: 'Se pierde lo que anotaste después de recuperar la copia.'.tr,
      boton: 'Deshacer'.tr,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(repositorioRespaldoProvider).deshacer();
      if (context.mounted) Raiz.reiniciar(context, aviso: 'Listo, volvió lo que tenías antes'.tr);
    } catch (_) {
      if (context.mounted) _avisar(context, 'Algo salió mal. Probá de nuevo.'.tr);
    }
  }
}

/// Elige un archivo, muestra qué trae y, si la persona confirma, reemplaza
/// con eso lo que hay en el teléfono.
Future<void> recuperarCopia(BuildContext context, WidgetRef ref) async {
  final String? texto;
  try {
    texto = await ref.read(archivosProvider).abrir();
  } catch (_) {
    if (context.mounted) _avisar(context, 'No pudimos abrir ese archivo.'.tr);
    return;
  }
  if (texto == null || !context.mounted) return;
  try {
    final copia = Respaldo.leer(texto);
    final dias = copia.diasDeDiario;
    final ok = await _confirmar(
      context,
      titulo: '¿Recuperar esta copia?'.tr,
      texto: '${'Es del ${_fecha(copia.fecha)} y trae ${dias == 1 ? '1 día'.tr : '$dias días'.tr} de diario.'.tr}\n\n'
          '${'Reemplaza lo que hay ahora en este teléfono. Lo podés deshacer desde Ajustes durante 7 días.'.tr}',
      boton: 'Recuperar'.tr,
    );
    if (!ok || !context.mounted) return;
    // La app se arma de nuevo: lo que se usa después se toma antes.
    final notificador = ref.read(notificadorProvider);
    final perfil = ref.read(repositorioPerfilProvider);
    await ref.read(repositorioRespaldoProvider).recuperar(copia, ref.read(relojProvider)());
    if (context.mounted) Raiz.reiniciar(context, aviso: 'Listo, recuperamos tus datos'.tr);
    // En un teléfono nuevo Android todavía no dio permiso para avisar.
    if (notificador.disponible && (await perfil.cargarRecordatorios()).activos) await notificador.pedirPermiso();
  } on ErrorRespaldo catch (e) {
    if (context.mounted) _avisar(context, e.mensaje);
  }
}

/// "17/12/2026": con el año, que una copia puede ser vieja.
String _fecha(DateTime d) => '${d.day}/${d.month}/${d.year}';

void _avisar(BuildContext context, String texto) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(texto)));

Future<bool> _confirmar(BuildContext context,
        {required String titulo, required String texto, required String boton}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text('Cancelar'.tr)),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: Text(boton)),
        ],
      ),
    ) ??
    false;
