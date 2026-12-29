import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/comunidad.dart';
import '../../models/pais.dart';
import '../../models/receta.dart';
import '../../state/comunidad.dart';
import '../pages/comunidad/cuenta_page.dart';
import '../tema/tema.dart';
import '../../l10n/traducir.dart';

/// El ámbar de las estrellas: una yema más tostada, que se lee sobre blanco.
Color colorEstrella(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? const Color(0xFFFFCF4D) : const Color(0xFFC98A00);

/// "4,6" con una coma, como se escribe acá.
String promedioLegible(double p) => p.toStringAsFixed(1).replaceAll('.', paisActual.decimal);

/// ★ 4,6 · 12 — para las filas de las listas. Sin calificaciones no muestra nada.
class EstrellasCompactas extends StatelessWidget {
  const EstrellasCompactas(this.puntaje, {super.key, this.estilo});

  final Puntaje? puntaje;
  final TextStyle? estilo;

  @override
  Widget build(BuildContext context) {
    final p = puntaje;
    if (p == null || p.cantidad == 0) return const SizedBox.shrink();
    final tema = Theme.of(context);
    final base = estilo ?? tema.textTheme.bodyMedium;
    return Text.rich(
      TextSpan(children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Icon(Icons.star_rounded, size: (base?.fontSize ?? 14) + 3, color: colorEstrella(context)),
        ),
        TextSpan(
          text: ' ${promedioLegible(p.promedio)}',
          style: base?.copyWith(fontWeight: FontWeight.w600, color: tema.colorScheme.onSurface, fontFeatures: cifras),
        ),
        TextSpan(
          text: ' (${p.cantidad})',
          style: base?.copyWith(color: tema.colorScheme.onSurfaceVariant, fontFeatures: cifras),
        ),
      ]),
    );
  }
}

/// Cinco estrellas de solo lectura, con medias.
class FilaEstrellas extends StatelessWidget {
  const FilaEstrellas(this.promedio, {super.key, this.tamano = 18});

  final double promedio;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final color = colorEstrella(context);
    final vacia = Theme.of(context).colorScheme.outlineVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            promedio >= i - 0.25
                ? Icons.star_rounded
                : promedio >= i - 0.75
                    ? Icons.star_half_rounded
                    : Icons.star_outline_rounded,
            size: tamano,
            color: promedio >= i - 0.75 ? color : vacia,
          ),
      ],
    );
  }
}

/// En el detalle: el promedio grande y cinco estrellas para calificar.
/// Las propias no se califican.
class CalificarReceta extends ConsumerWidget {
  const CalificarReceta({super.key, required this.receta});

  final Receta receta;

  static List<String> get _frases => ['', 'No me gustó'.tr, 'Meh'.tr, 'Está bien'.tr, 'Muy rica'.tr, '¡Un golazo!'.tr];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(comunidadDisponibleProvider)) return const SizedBox.shrink();
    if (receta.esDeComunidad && receta.estado != EstadoReceta.publicada) return const SizedBox.shrink();
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final puntaje = ref.watch(puntajesProvider)[receta.ref] ?? Puntaje.nada;
    final cuenta = ref.watch(cuentaProvider).value;
    final mia = cuenta != null && receta.esDeComunidad && cuenta.id == receta.autorId;
    final propia = ref.watch(interaccionesProvider).value?.estrellas[receta.ref];
    final color = colorEstrella(context);

    Future<void> calificar(int n) async {
      if (!await asegurarCuenta(context, ref, motivo: 'Entrá para calificar recetas.'.tr)) return;
      try {
        await ref.read(interaccionesProvider.notifier).calificar(receta.ref, n);
      } catch (e) {
        if (context.mounted) avisar(context, e);
      }
    }

    return Container(
      margin: const EdgeInsets.only(top: 20),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
      decoration: BoxDecoration(
        color: esquema.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          // Promedio grande, a la izquierda.
          SizedBox(
            width: 76,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  puntaje.cantidad == 0 ? '–' : promedioLegible(puntaje.promedio),
                  style: tema.textTheme.headlineMedium?.copyWith(fontFeatures: cifras, height: 1.1),
                ),
                Text(
                  switch (puntaje.cantidad) { 0 => 'sin votos'.tr, 1 => '1 voto'.tr, final n => '$n votos'.tr },
                  style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    mia
                        ? 'Así la calificaron'.tr
                        : propia == null
                            ? '¿Qué te pareció?'.tr
                            : 'Tu nota: ${_frases[propia]}'.tr,
                    style: tema.textTheme.labelLarge?.copyWith(color: esquema.onSurfaceVariant),
                  ),
                ),
                if (mia)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 0, 6),
                    child: FilaEstrellas(puntaje.promedio, tamano: 26),
                  )
                else
                  Row(
                    children: [
                      for (var i = 1; i <= 5; i++)
                        IconButton(
                          tooltip: '$i ${i == 1 ? 'estrella'.tr : 'estrellas'.tr}',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => calificar(i),
                          icon: Icon(
                            (propia ?? 0) >= i ? Icons.star_rounded : Icons.star_outline_rounded,
                            size: 30,
                            color: (propia ?? 0) >= i ? color : esquema.outline,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
