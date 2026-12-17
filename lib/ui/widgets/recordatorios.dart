import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/recordatorios.dart';
import '../../state/recordatorios.dart';
import '../../l10n/traducir.dart';

/// Mantiene programadas las notificaciones de recordatorio: las vuelve a
/// armar cuando cambia lo anotado, el perfil, lo entrenado o los ajustes, y
/// al volver a la app. Al tocar una, llama a [alTocar] (abre Para vos).
class ProgramarRecordatorios extends ConsumerStatefulWidget {
  const ProgramarRecordatorios({super.key, required this.alTocar, required this.child});

  final VoidCallback alTocar;
  final Widget child;

  @override
  ConsumerState<ProgramarRecordatorios> createState() => _ProgramarRecordatoriosState();
}

class _ProgramarRecordatoriosState extends ConsumerState<ProgramarRecordatorios> with WidgetsBindingObserver {
  Timer? _espera;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final notificador = ref.read(notificadorProvider);
    if (notificador.disponible) {
      notificador.iniciar(() => widget.alTocar()).then((abiertaConUna) {
        if (abiertaConUna && mounted) widget.alTocar();
      });
      _programar();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _espera?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed || state == AppLifecycleState.paused) _programar();
  }

  /// Junta varios cambios seguidos en una sola programación.
  void _programar() {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 600), () async {
      final notificador = ref.read(notificadorProvider);
      if (!notificador.disponible || !mounted) return;
      final ajustes = ref.read(recordatoriosProvider).value;
      if (ajustes == null) return;
      final hoy = ajustes.activos ? await ref.read(estadoDeHoyProvider.future) : null;
      await notificador.programar(planificarAvisos(ajustes, hoy, DateTime.now()));
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(recordatoriosProvider, (_, _) => _programar());
    ref.listen(estadoDeHoyProvider, (_, s) {
      if (s.hasValue) _programar();
    });
    return widget.child;
  }
}

/// En Ajustes: prender los recordatorios y elegir a qué hora llega cada uno.
class AjustesDeRecordatorios extends ConsumerWidget {
  const AjustesDeRecordatorios({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificador = ref.watch(notificadorProvider);
    final ajustes = ref.watch(recordatoriosProvider).value;
    if (!notificador.disponible || ajustes == null) return const SizedBox.shrink();
    final esquema = Theme.of(context).colorScheme;
    final notifier = ref.read(recordatoriosProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          key: const ValueKey('recordatorios-activos'),
          contentPadding: EdgeInsets.zero,
          secondary: Icon(Icons.notifications_outlined, color: esquema.primary),
          title: Text('Avisarme'.tr),
          subtitle: Text('Llegan como notificación, aunque la app esté cerrada.'.tr),
          value: ajustes.activos,
          onChanged: (v) => activarRecordatorios(context, ref, v),
        ),
        if (ajustes.activos) ...[
          for (final m in MomentoAviso.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const SizedBox(width: 24),
              title: Text(m.comida.etiqueta),
              subtitle: Text(horaLegible(ajustes.minutos(m))),
              onTap: () async {
                final min = ajustes.minutos(m);
                final elegida = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(hour: min ~/ 60, minute: min % 60),
                  helpText: 'Aviso de ${m.comida.etiqueta.toLowerCase()}'.tr,
                );
                if (elegida == null) return;
                await notifier.guardar(
                  ajustes.conMomento(m, minutos: elegida.hour * 60 + elegida.minute, activo: true),
                );
              },
              trailing: Switch(
                value: ajustes.activo(m),
                onChanged: (v) => notifier.guardar(ajustes.conMomento(m, activo: v)),
              ),
            ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _probar(ref),
              icon: const Icon(Icons.send_outlined),
              label: Text('Mandar uno de prueba'.tr),
            ),
          ),
        ],
      ],
    );
  }

  /// Muestra ya el próximo aviso que toca (o uno de ejemplo).
  Future<void> _probar(WidgetRef ref) async {
    final ajustes = ref.read(recordatoriosProvider).value ?? const AjustesRecordatorios();
    final hoy = await ref.read(estadoDeHoyProvider.future);
    final avisos = planificarAvisos(ajustes.copiar(activos: true), hoy, DateTime.now());
    final a = avisos.firstOrNull;
    await ref
        .read(notificadorProvider)
        .mostrarAhora(
          a?.titulo ?? MomentoAviso.almuerzo.pregunta,
          a?.cuerpo ?? 'Tus recetas ya vienen ajustadas a tu objetivo.'.tr,
        );
  }
}

/// Prende o apaga los recordatorios; si Android no da el permiso, lo dice.
Future<void> activarRecordatorios(BuildContext context, WidgetRef ref, bool activos) async {
  final messenger = ScaffoldMessenger.of(context);
  final ok = await ref.read(recordatoriosProvider.notifier).activar(activos);
  if (!ok) {
    messenger.showSnackBar(
      SnackBar(content: Text('Para recibirlos, permití las notificaciones de Cuchara en los ajustes del teléfono.'.tr)),
    );
  } else if (activos) {
    messenger.showSnackBar(
      SnackBar(content: Text('Listo. Los horarios se cambian en Ajustes, con el engranaje de Perfil.'.tr)),
    );
  }
}

/// Una vez, en Para vos: ofrecer los recordatorios.
class OfrecerRecordatorios extends ConsumerWidget {
  const OfrecerRecordatorios({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ajustes = ref.watch(recordatoriosProvider).value;
    if (!ref.watch(notificadorProvider).disponible || ajustes == null || ajustes.ofrecidos || ajustes.activos) {
      return const SizedBox.shrink();
    }
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Material(
        color: esquema.secondaryContainer,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(Icons.notifications_outlined, color: esquema.onSecondaryContainer),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '¿Te avisamos? Al mediodía y a la noche te contamos cuánta proteína te falta y qué podés comer.'
                          .tr,
                      style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSecondaryContainer),
                    ),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 4,
                  children: [
                    TextButton(
                      onPressed: () => ref.read(recordatoriosProvider.notifier).noOfrecerMas(),
                      child: Text('Ahora no'.tr),
                    ),
                    FilledButton.tonal(
                      onPressed: () => activarRecordatorios(context, ref, true),
                      child: Text('Avisarme'.tr),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
