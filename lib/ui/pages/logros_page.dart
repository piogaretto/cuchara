import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/logros.dart';
import '../../state/juego.dart';
import '../tema/tema.dart';
import '../widgets/animaciones.dart';
import '../widgets/insignia.dart';
import '../widgets/hoja.dart';
import '../../l10n/traducir.dart';

/// Nivel, racha y logros. Todo sale del diario: anotar lo que se come es
/// lo único que hace falta para avanzar.
class LogrosPage extends ConsumerWidget {
  const LogrosPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final juego = ref.watch(juegoProvider).value;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: Text('Logros'.tr)),
          if (juego == null)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
          else
            SliverList.list(children: [
              Entrada(child: _Nivel(juego)),
              Entrada(orden: 1, child: _Rachas(juego.estadisticas)),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 4),
                child: Text(
                  '${juego.logrados.length} de ${logros.length} logros'.tr,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary),
                ),
              ),
              for (final (i, l) in _ordenados(juego).indexed)
                Entrada(orden: i + 2, child: _FilaLogro(l, juego)),
              const SizedBox(height: 32),
            ]),
          const FinSeguro(),
        ],
      ),
    );
  }

  /// Primero los conseguidos, después los que están más cerca.
  List<Logro> _ordenados(Juego j) {
    final e = j.estadisticas;
    return [...logros]..sort((a, b) {
        final la = j.logrados.contains(a.id), lb = j.logrados.contains(b.id);
        if (la != lb) return la ? -1 : 1;
        return (b.progreso(e) / b.meta).compareTo(a.progreso(e) / a.meta);
      });
  }
}

class _Nivel extends StatelessWidget {
  const _Nivel(this.j);

  final Juego j;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final n = j.nivel;
    // Claro: yema sobre cobalto. Oscuro: el contenedor, para no encandilar.
    final oscuro = tema.brightness == Brightness.dark;
    final fondo = oscuro ? esquema.primaryContainer : esquema.primary;
    final texto = oscuro ? esquema.onPrimaryContainer : esquema.onPrimary;
    final barra = oscuro ? esquema.primary : esquema.secondaryContainer;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: Material(
        color: fondo,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Rebote(
                    clave: n.numero,
                    child: CircleAvatar(
                      radius: 26,
                      backgroundColor: esquema.secondaryContainer,
                      foregroundColor: esquema.onSecondaryContainer,
                      child: Text('${n.numero}', style: tema.textTheme.headlineSmall?.copyWith(color: esquema.onSecondaryContainer)),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Nivel ${n.numero}'.tr, style: tema.textTheme.labelLarge?.copyWith(color: texto.withValues(alpha: 0.8))),
                        Text(n.nombre, style: tema.textTheme.headlineSmall?.copyWith(color: texto)),
                      ],
                    ),
                  ),
                  NumeroAnimado(
                    j.puntos,
                    sufijo: ' pts'.tr,
                    style: tema.textTheme.titleMedium!.copyWith(color: texto),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: n.avance(j.puntos)),
                  duration: duracion(context, 900),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => LinearProgressIndicator(
                    value: v,
                    minHeight: 10,
                    color: barra,
                    backgroundColor: texto.withValues(alpha: 0.15),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                n.hasta == null
                    ? 'Llegaste al nivel más alto.'.tr
                    : 'Te faltan ${n.hasta! - j.puntos} puntos para el nivel ${n.numero + 1}.'.tr,
                style: tema.textTheme.bodyMedium?.copyWith(color: texto, fontFeatures: cifras),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Rachas extends StatelessWidget {
  const _Rachas(this.e);

  final Estadisticas e;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    Widget dato(IconData icono, int valor, String texto, {bool vivo = false}) => Expanded(
          child: Column(
            children: [
              Icon(icono, color: vivo ? esquema.primary : esquema.onSurfaceVariant),
              const SizedBox(height: 4),
              NumeroAnimado(valor, style: tema.textTheme.headlineSmall!),
              Text(texto, textAlign: TextAlign.center, style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant)),
            ],
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 20, 8, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          dato(Icons.local_fire_department, e.racha, 'días de racha'.tr, vivo: e.racha > 0),
          dato(Icons.emoji_events_outlined, e.mejorRacha, 'mejor racha'.tr),
          dato(Icons.brightness_7_outlined, e.diasRedondos, 'días redondos'.tr),
          dato(Icons.restaurant_outlined, e.comidas, 'comidas anotadas'.tr),
        ],
      ),
    );
  }
}

class _FilaLogro extends StatelessWidget {
  const _FilaLogro(this.l, this.j);

  final Logro l;
  final Juego j;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final lograda = j.logrados.contains(l.id);
    final p = l.progreso(j.estadisticas);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(
        children: [
          Insignia(logro: l, lograda: lograda),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.titulo, style: tema.textTheme.titleMedium?.copyWith(color: lograda ? null : esquema.onSurfaceVariant)),
                Text(l.descripcion, style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant)),
                if (!lograda && l.meta > 1) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: p / l.meta,
                            minHeight: 6,
                            backgroundColor: esquema.surfaceContainerHighest,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('$p/${l.meta}', style: tema.textTheme.bodySmall?.copyWith(fontFeatures: cifras)),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
