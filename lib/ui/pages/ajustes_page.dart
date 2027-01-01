import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../logic/presupuesto.dart';
import '../../data/health_connect.dart';
import '../../models/pais.dart';
import '../../state/entrenamientos.dart';
import '../../state/providers.dart';
import '../../state/recordatorios.dart';
import '../tema/tema.dart';
import '../widgets/compartir_salud.dart';
import '../widgets/comunes.dart';
import '../widgets/health_connect.dart';
import '../widgets/hoja.dart';
import '../widgets/hoja_alimento.dart';
import '../widgets/mi_precio.dart';
import '../widgets/pasos_hoy.dart';
import '../widgets/recordatorios.dart';
import '../widgets/respaldo.dart';
import 'comunidad/seccion_cuenta.dart';
import '../../l10n/traducir.dart';

/// Lo que se toca poco y no cambia la meta: país, precios propios, el
/// detalle de Health Connect, la cuenta y la versión. Se abre con el
/// engranaje del perfil.
class AjustesPage extends StatelessWidget {
  const AjustesPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverAppBar.large(title: Text('Ajustes'.tr)),
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 32),
              sliver: SliverList(
                delegate: SliverChildListDelegate.fixed([
                  _Recordatorios(),
                  _Pais(),
                  _MisPrecios(),
                  _Entrenamientos(),
                  BloquePasos(),
                  BloqueTusApps(),
                  BloqueTusDatos(),
                  AjustesCuenta(),
                  _Version(),
                ]),
              ),
            ),
            const FinSeguro(),
          ],
        ),
      );
}

/// Notificaciones con lo que falta de proteína y qué comer.
class _Recordatorios extends ConsumerWidget {
  const _Recordatorios();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(notificadorProvider).disponible) return const SizedBox.shrink();
    return Bloque(
      titulo: 'Recordatorios'.tr,
      icono: Icons.notifications_outlined,
      bajada: 'Te avisamos cuánta proteína te falta y qué podés comer. Si ya anotaste esa comida, no te avisamos.'.tr,
      children: const [AjustesDeRecordatorios()],
    );
  }
}

class _Pais extends StatelessWidget {
  const _Pais();

  @override
  Widget build(BuildContext context) => Bloque(
        titulo: 'Tu país'.tr,
        icono: Icons.public,
        bajada: 'Cambia la moneda, los precios de referencia y el idioma de la app.'.tr,
        children: const [_ElegirPais()],
      );
}

/// Health Connect completo: los entrenamientos de hoy, instalarlo y la ayuda.
class _Entrenamientos extends ConsumerWidget {
  const _Entrenamientos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(estadoHealthConnectProvider).value;
    if (estado == null || estado == EstadoHealthConnect.noDisponible) return const SizedBox.shrink();
    return Bloque(
      titulo: 'Entrenamientos'.tr,
      icono: Icons.fitness_center,
      children: const [SeccionHealthConnect()],
    );
  }
}

/// Qué versión está instalada, para saber si llegó una actualización.
class _Version extends StatelessWidget {
  const _Version();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return FutureBuilder<PackageInfo?>(
      future: PackageInfo.fromPlatform().then<PackageInfo?>((i) => i, onError: (_) => null),
      builder: (context, info) {
        final v = info.data?.version;
        if (v == null || v.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            'Cuchara $v',
            textAlign: TextAlign.center,
            style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant, fontFeatures: cifras),
          ),
        );
      },
    );
  }
}

/// Los precios que la persona cambió porque donde compra son otros.
class _MisPrecios extends ConsumerWidget {
  const _MisPrecios();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogo = ref.watch(catalogoBaseProvider).value;
    final mios = ref.watch(misPreciosProvider).value ?? const {};
    if (catalogo == null) return const SizedBox.shrink();

    final entradas = mios.entries.where((e) => catalogo.buscar(e.key) != null).toList()
      ..sort((a, b) => catalogo.obtener(a.key).nombre.compareTo(catalogo.obtener(b.key).nombre));

    return Bloque(
      titulo: 'Tus precios'.tr,
      icono: Icons.sell_outlined,
      bajada: 'Usamos precios de ${paisActual.dondePrecios.tr}. Si donde comprás algo sale distinto, '
          'cargá lo que pagás y las cuentas se hacen con eso.'.tr,
      children: [
        for (final e in entradas)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(catalogo.obtener(e.key).nombre),
            subtitle: Text(
              '${pesos(e.value)} el ${porUnidad(catalogo.obtener(e.key))}'
              '${catalogo.obtener(e.key).precioPorKg == null ? '' : ' · referencia ${pesos(catalogo.obtener(e.key).precioPorKg!)}'.tr}'.tr,
              style: TextStyle(fontFeatures: cifras),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => editarMiPrecio(context, ref, catalogo.obtener(e.key), e.value),
          ),
        if (entradas.isNotEmpty) const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final elegido = await elegirAlimento(context);
            if (elegido != null && context.mounted) await editarMiPrecio(context, ref, elegido, mios[elegido.id]);
          },
          icon: const Icon(Icons.sell_outlined),
          label: Text('Cargar un precio'.tr),
        ),
      ],
    );
  }
}

/// País de la app: de él salen la moneda, los precios de referencia y el
/// idioma. Por defecto se toma del teléfono (idioma y región, sin pedir la
/// ubicación); acá se puede fijar otro.
class _ElegirPais extends ConsumerWidget {
  const _ElegirPais();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final elegido = ref.watch(paisElegidoProvider).value;
    final detectado = ref.watch(paisDetectadoProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownMenu<Pais?>(
          key: const ValueKey('elegir-pais'),
          expandedInsets: EdgeInsets.zero,
          initialSelection: elegido,
          leadingIcon: const Icon(Icons.public),
          dropdownMenuEntries: [
            DropdownMenuEntry(value: null, label: 'Automático (${detectado.nombre.tr})'.tr),
            for (final p in Pais.values) DropdownMenuEntry(value: p, label: p.nombre.tr),
          ],
          onSelected: (p) => _cambiar(ref, p),
        ),
      ],
    );
  }

  /// Guarda el país y pasa el presupuesto a la nueva moneda, para que no
  /// queden 6.000 pesos convertidos en 6.000 reales.
  Future<void> _cambiar(WidgetRef ref, Pais? elegido) async {
    final antes = paisActual;
    final Pais despues = elegido ?? ref.read<Pais>(paisDetectadoProvider);
    final perfil = ref.read(perfilProvider).value;
    final mensual = perfil?.presupuestoMensual;
    if (perfil != null && mensual != null && antes != despues) {
      await ref.read(perfilProvider.notifier).guardar(perfil.conPresupuesto(despues.convertir(mensual, antes)));
    }
    await ref.read(paisElegidoProvider.notifier).elegir(elegido);
  }
}

