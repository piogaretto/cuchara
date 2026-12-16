import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/logros.dart';
import '../../state/juego.dart';
import 'animaciones.dart';
import 'insignia.dart';
import '../../l10n/traducir.dart';

/// Mira los logros y festeja los que aparecen por primera vez: confeti y
/// un aviso arriba con la medalla. La primera vez que corre (recién
/// instalada la versión con logros) solo los marca como vistos.
class FestejoLogros extends ConsumerWidget {
  const FestejoLogros({super.key, required this.child, required this.alVerLogros});

  final Widget child;
  final VoidCallback alVerLogros;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void revisar() {
      final juego = ref.read(juegoProvider).value;
      final vistos = ref.read(logrosVistosProvider);
      if (juego == null || !vistos.hasValue) return;
      final notifier = ref.read(logrosVistosProvider.notifier);
      if (vistos.value == null) {
        notifier.marcar(juego.logrados);
        return;
      }
      final nuevos = [for (final l in logros) if (juego.logrados.contains(l.id) && !vistos.value!.contains(l.id)) l];
      if (nuevos.isEmpty) return;
      notifier.marcar({for (final l in nuevos) l.id});
      _festejar(context, nuevos, alVerLogros);
    }

    ref.listen(juegoProvider, (_, _) => revisar());
    ref.listen(logrosVistosProvider, (_, _) => revisar());
    return child;
  }
}

void _festejar(BuildContext context, List<Logro> nuevos, VoidCallback alVerLogros) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  lanzarConfeti(context);
  late final OverlayEntry entrada;
  entrada = OverlayEntry(
    builder: (_) => _Aviso(
      nuevos: nuevos,
      alTocar: alVerLogros,
      alTerminar: () => entrada.remove(),
    ),
  );
  overlay.insert(entrada);
}

class _Aviso extends StatefulWidget {
  const _Aviso({required this.nuevos, required this.alTocar, required this.alTerminar});

  final List<Logro> nuevos;
  final VoidCallback alTocar;
  final VoidCallback alTerminar;

  @override
  State<_Aviso> createState() => _AvisoState();
}

class _AvisoState extends State<_Aviso> with SingleTickerProviderStateMixin {
  // Entra, queda a la vista y sale, todo en una sola animación (sin timers).
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.alTerminar();
    })
    ..forward();

  void _cerrar() {
    if (_c.value < 0.88) _c.value = 0.88;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final l = widget.nuevos.first;
    final mas = widget.nuevos.length - 1;
    final entra = CurvedAnimation(parent: _c, curve: const Interval(0, 0.13, curve: Curves.easeOutBack));
    final sale = CurvedAnimation(parent: _c, curve: const Interval(0.88, 1, curve: Curves.easeIn));
    return Positioned(
      left: 16,
      right: 16,
      top: MediaQuery.paddingOf(context).top + 12,
      child: SlideTransition(
        position: _Desliza(entra, sale),
        child: Material(
          elevation: 6,
          color: esquema.inverseSurface,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              _cerrar();
              widget.alTocar();
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
              child: Row(
                children: [
                  ScaleTransition(
                    scale: CurvedAnimation(parent: _c, curve: const Interval(0.05, 0.3, curve: Curves.elasticOut)),
                    child: Insignia(logro: l, lograda: true, tamano: 48),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          mas > 0 ? '¡${widget.nuevos.length} logros nuevos!'.tr : '¡Logro nuevo!'.tr,
                          style: tema.textTheme.labelLarge?.copyWith(color: esquema.inversePrimary),
                        ),
                        Text(
                          mas > 0 ? '${l.titulo} y $mas más'.tr : l.titulo,
                          style: tema.textTheme.titleMedium?.copyWith(color: esquema.onInverseSurface),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: esquema.onInverseSurface),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Baja desde arriba con [entra] y vuelve a subir con [sale].
class _Desliza extends Animation<Offset> with AnimationWithParentMixin<double> {
  _Desliza(this.entra, this.sale);

  final Animation<double> entra;
  final Animation<double> sale;

  @override
  Animation<double> get parent => entra;

  @override
  Offset get value => Offset(0, -1.4 * (1 - entra.value) - 1.4 * sale.value);
}
