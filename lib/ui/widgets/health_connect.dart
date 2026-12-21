import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/health_connect.dart';
import '../../logic/entrenamientos.dart';
import '../../models/diario.dart';
import '../../state/entrenamientos.dart';
import '../../state/peso.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import '../../l10n/traducir.dart';

/// Sumar a la meta lo que se entrena, leído de Health Connect (Hevy,
/// Samsung Health…). No aparece si el teléfono no tiene Health Connect.
///
/// [compacto] (en el perfil) deja solo el interruptor y lo que pide una
/// acción; los entrenamientos del día, instalar y la ayuda van en Ajustes.
class SeccionHealthConnect extends ConsumerWidget {
  const SeccionHealthConnect({super.key, this.compacto = false});

  final bool compacto;

  Future<void> _activar(BuildContext context, WidgetRef ref, bool activar) async {
    final notifier = ref.read(healthConnectActivoProvider.notifier);
    if (!activar) {
      await notifier.poner(false);
      return;
    }
    final fuente = ref.read(fuenteEntrenamientosProvider);
    final estado = await fuente.estado();
    var ok = estado == EstadoHealthConnect.conPermiso;
    if (!ok && estado == EstadoHealthConnect.sinPermiso) ok = await fuente.pedirPermiso();
    if (ok) {
      await notifier.poner(true);
      refrescarEntrenamientos(ref);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Sin permiso no podemos ver tus entrenamientos. '
            'Podés darlo cuando quieras desde acá o desde Health Connect.'.tr),
      ));
      refrescarEntrenamientos(ref);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final estado = ref.watch(estadoHealthConnectProvider).value;
    final activo = ref.watch(healthConnectActivoProvider).value ?? false;
    if (estado == null || estado == EstadoHealthConnect.noDisponible) return const SizedBox.shrink();
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant);

    if (compacto && estado == EstadoHealthConnect.hayQueInstalar) return const SizedBox.shrink();
    final List<Widget> detalle;
    if (compacto && !(activo && estado == EstadoHealthConnect.sinPermiso)) {
      detalle = const [];
    } else if (estado == EstadoHealthConnect.hayQueInstalar) {
      detalle = [
        Text('Para leer tus entrenamientos hace falta la app Health Connect de Google.'.tr, style: secundario),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: () async {
            await ref.read(fuenteEntrenamientosProvider).instalar();
            refrescarEntrenamientos(ref);
          },
          icon: const Icon(Icons.download_outlined),
          label: Text('Instalar Health Connect'.tr),
        ),
      ];
    } else if (activo && estado == EstadoHealthConnect.sinPermiso) {
      detalle = [
        Text('Health Connect ya no nos deja ver tus entrenamientos, así que usamos tu gasto extra.'.tr,
            style: secundario),
        const SizedBox(height: 8),
        FilledButton.tonal(
          onPressed: () => _activar(context, ref, true),
          child: Text('Dar permiso de nuevo'.tr),
        ),
      ];
    } else if (activo) {
      detalle = [const _EntrenamientosDeHoy()];
    } else {
      detalle = [
        Text(
          'Si entrenás con Hevy, Samsung Health u otra app que comparta con Health Connect, '
          'sumamos a tu meta las calorías de cada entrenamiento, el mismo día. '
          'Solo leemos, no escribimos nada.'.tr,
          style: secundario,
        ),
      ];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: Icon(Icons.favorite_outline, color: esquema.primary),
          title: Text('Sumar mis entrenamientos'.tr),
          subtitle: Text(compacto ? 'Desde Health Connect (Hevy, Samsung Health…)'.tr : 'Desde Health Connect'.tr),
          value: activo && estado == EstadoHealthConnect.conPermiso,
          onChanged: estado == EstadoHealthConnect.hayQueInstalar ? null : (v) => _activar(context, ref, v),
        ),
        ...detalle,
      ],
    );
  }
}

/// Lo que se entrenó hoy y cuánto suma.
class _EntrenamientosDeHoy extends ConsumerWidget {
  const _EntrenamientosDeHoy();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant);
    final hoy = claveFecha(ref.watch(hoyProvider));
    final resumen = ref.watch(entrenamientosProvider(hoy));
    final r = resumen.value;

    String hora(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

    Widget fila(Entrenamiento e) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.sesion.nombre, style: tema.textTheme.bodyLarge),
                    Text(
                      '${nombreApp(e.sesion.origen)} · ${hora(e.sesion.inicio)} a ${hora(e.sesion.fin)}',
                      style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant, fontFeatures: cifras),
                    ),
                  ],
                ),
              ),
              Text(
                e.kcal < 1 && !e.estimado ? 'sin calorías'.tr : '${e.estimado ? '~' : '+'}${e.kcal.round()} kcal',
                style: tema.textTheme.bodyLarge?.copyWith(fontFeatures: cifras),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (resumen.isLoading && r == null)
          const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator())
        else if (r == null || r.entrenamientos.isEmpty)
          Text(
            'Hoy todavía no hay entrenamientos. Cuando entrenes, aparecen acá y la meta sube sola.'.tr,
            style: secundario,
          )
        else ...[
          for (final e in r.entrenamientos) fila(e),
          const Divider(height: 16),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: 'Hoy suman '.tr),
              TextSpan(
                text: '${r.kcal.round()} kcal',
                style: TextStyle(color: esquema.primary, fontWeight: FontWeight.w600),
              ),
              TextSpan(text: ' a tu gasto diario.'.tr),
            ]),
            style: tema.textTheme.bodyLarge?.copyWith(fontFeatures: cifras),
          ),
          if (r.entrenamientos.any((e) => e.estimado))
            Text(
              '~: aproximado. La app anotó calorías totales y les restamos lo que gastás igual en reposo.'.tr,
              style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
            ),
        ],
        const SizedBox(height: 4),
        Text(
          'Caminar y moverte en el día ya está en tu gasto diario: solo sumamos entrenamientos. '
          'Si dos apps anotan el mismo, cuenta una vez.'.tr,
          style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
        ),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: () => refrescarEntrenamientos(ref),
              icon: const Icon(Icons.refresh, size: 18),
              label: Text('Actualizar'.tr),
            ),
            TextButton(
              onPressed: () => _ayuda(context),
              child: Text('¿No aparece un entrenamiento?'.tr),
            ),
          ],
        ),
      ],
    );
  }

  void _ayuda(BuildContext context) {
    final tema = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Que tus apps compartan con Health Connect'.tr, style: tema.textTheme.titleLarge),
              const SizedBox(height: 16),
              Text('Hevy', style: tema.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text('Perfil → engranaje → Integraciones → Health Connect. Dale permiso para escribir '
                  'entrenamientos y "Calorías totales quemadas".'.tr),
              const SizedBox(height: 16),
              Text('Samsung Health', style: tema.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text('Ajustes → Health Connect → Permisos de apps → Samsung Health: activá ejercicio y '
                  'calorías. Después abrí Samsung Health una vez para que sincronice.'.tr),
              const SizedBox(height: 16),
              Text('Otras apps'.tr, style: tema.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text('En Ajustes del teléfono → Health Connect → Permisos de apps, cada app tiene que '
                  'poder escribir "Ejercicio" y calorías. Cuchara solo necesita leerlos.'.tr),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vuelve a leer los entrenamientos cada vez que la persona vuelve a la app
/// (puede haber entrenado con Hevy o Samsung Health mientras tanto) y, con
/// la app abierta, cada pocos minutos: los relojes y Hevy a veces mandan el
/// entrenamiento a Health Connect un rato después. Mi día y Para vos se
/// actualizan solos con la meta nueva.
class RefrescarAlVolver extends ConsumerStatefulWidget {
  const RefrescarAlVolver({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<RefrescarAlVolver> createState() => _RefrescarAlVolverState();
}

class _RefrescarAlVolverState extends ConsumerState<RefrescarAlVolver> with WidgetsBindingObserver {
  static const cadaCuanto = Duration(minutes: 3);
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _arrancar();
    // La meta se corrige por el peso una vez por semana: se mira al abrir.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) revisarPeso(ref);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reloj?.cancel();
    super.dispose();
  }

  /// Solo con Health Connect activado: sin él no hay nada que releer.
  void _arrancar() {
    _reloj?.cancel();
    _reloj = Timer.periodic(cadaCuanto, (_) {
      if (ref.read(healthConnectActivoProvider).value == true) refrescarEntrenamientos(ref);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refrescarEntrenamientos(ref);
      _arrancar();
      revisarPeso(ref);
    } else if (state == AppLifecycleState.paused) {
      _reloj?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
