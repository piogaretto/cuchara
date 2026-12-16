import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../tema/tema.dart';

bool sinAnimaciones(BuildContext context) => MediaQuery.disableAnimationsOf(context);

Duration duracion(BuildContext context, int ms) =>
    sinAnimaciones(context) ? Duration.zero : Duration(milliseconds: ms);

/// Aparece subiendo un poco y ganando opacidad. Con [orden] las filas de una
/// lista entran escalonadas, una detrás de otra.
class Entrada extends StatefulWidget {
  const Entrada({super.key, required this.child, this.orden = 0});

  final Widget child;
  final int orden;

  @override
  State<Entrada> createState() => _EntradaState();
}

class _EntradaState extends State<Entrada> with SingleTickerProviderStateMixin {
  // La demora va dentro de la misma animación (un Interval), sin timers.
  late final int _demora = 50 * min(widget.orden, 8);
  late final _c = AnimationController(vsync: this, duration: Duration(milliseconds: 420 + _demora));
  late final _curva = CurvedAnimation(
    parent: _c,
    curve: Interval(_demora / (420 + _demora), 1, curve: Curves.easeOutCubic),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.isAnimating || _c.isCompleted) return;
    if (sinAnimaciones(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _curva,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.08), end: Offset.zero).animate(_curva),
          child: widget.child,
        ),
      );
}

/// Un número entero que cuenta hasta su valor nuevo cuando cambia.
class NumeroAnimado extends StatelessWidget {
  const NumeroAnimado(this.valor, {super.key, this.style, this.sufijo = ''});

  final int valor;
  final TextStyle? style;
  final String sufijo;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: valor.toDouble()),
        duration: duracion(context, 700),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Text(
          '${v.round()}$sufijo',
          style: (style ?? const TextStyle()).copyWith(fontFeatures: cifras),
        ),
      );
}

/// Un anillo de progreso que se llena con suavidad.
class AnilloProgreso extends StatelessWidget {
  const AnilloProgreso({
    super.key,
    required this.valor,
    required this.child,
    this.tamano = 88,
    this.grosor = 9,
    this.color,
  });

  final double valor;
  final Widget child;
  final double tamano;
  final double grosor;

  /// Por defecto, el cobalto del tema.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: tamano,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: valor.clamp(0.0, 1.0)),
        duration: duracion(context, 900),
        curve: Curves.easeOutBack,
        builder: (context, v, hijo) => CustomPaint(
          painter: _Anillo(
            v.clamp(0.0, 1.0),
            fondo: esquema.surfaceContainerHighest,
            color: color ?? esquema.primary,
            punta: color == null ? esquema.secondaryContainer : esquema.surface,
            grosor: grosor,
          ),
          child: hijo,
        ),
        child: Center(child: child),
      ),
    );
  }
}

class _Anillo extends CustomPainter {
  _Anillo(this.v, {required this.fondo, required this.color, required this.punta, required this.grosor});

  final double v;
  final Color fondo;
  final Color color;
  final Color punta;
  final double grosor;

  @override
  void paint(Canvas canvas, Size size) {
    final r = (size.shortestSide - grosor) / 2;
    final c = size.center(Offset.zero);
    final pincel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, pincel..color = fondo);
    if (v <= 0) return;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(rect, -pi / 2, 2 * pi * v, false, pincel..color = color);
    // La yema en la punta del recorrido.
    final a = -pi / 2 + 2 * pi * v;
    canvas.drawCircle(c + Offset(cos(a), sin(a)) * r, grosor * 0.32, Paint()..color = punta);
  }

  @override
  bool shouldRepaint(_Anillo old) => old.v != v || old.color != color || old.fondo != fondo;
}

/// Agranda y vuelve con un rebote cada vez que cambia [clave].
class Rebote extends StatelessWidget {
  const Rebote({super.key, required this.clave, required this.child});

  final Object clave;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        key: ValueKey(clave),
        tween: Tween(begin: sinAnimaciones(context) ? 1 : 0.6, end: 1),
        duration: duracion(context, 520),
        curve: Curves.elasticOut,
        builder: (context, s, hijo) => Transform.scale(scale: s, child: hijo),
        child: child,
      );
}

/// Papelitos azul cobalto y yema que caen desde arriba de la pantalla.
void lanzarConfeti(BuildContext context) {
  if (sinAnimaciones(context)) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final esquema = Theme.of(context).colorScheme;
  late final OverlayEntry entrada;
  entrada = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: _Confeti(
        colores: [esquema.primary, esquema.secondaryContainer, esquema.tertiary, esquema.primaryContainer],
        alTerminar: () => entrada.remove(),
      ),
    ),
  );
  overlay.insert(entrada);
}

class _Confeti extends StatefulWidget {
  const _Confeti({required this.colores, required this.alTerminar});

  final List<Color> colores;
  final VoidCallback alTerminar;

  @override
  State<_Confeti> createState() => _ConfetiState();
}

class _ConfetiState extends State<_Confeti> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.alTerminar();
    })
    ..forward();
  final _azar = Random();
  late final _papeles = [
    for (var i = 0; i < 70; i++)
      _Papel(
        x: _azar.nextDouble(),
        vx: (_azar.nextDouble() - 0.5) * 0.5,
        vy: 0.6 + _azar.nextDouble() * 0.7,
        giro: (_azar.nextDouble() - 0.5) * 14,
        demora: _azar.nextDouble() * 0.25,
        ancho: 6 + _azar.nextDouble() * 6,
        color: widget.colores[i % widget.colores.length],
      ),
  ];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(size: Size.infinite, painter: _PintaConfeti(_papeles, _c.value)),
      );
}

class _Papel {
  _Papel({
    required this.x,
    required this.vx,
    required this.vy,
    required this.giro,
    required this.demora,
    required this.ancho,
    required this.color,
  });

  final double x, vx, vy, giro, demora, ancho;
  final Color color;
}

class _PintaConfeti extends CustomPainter {
  _PintaConfeti(this.papeles, this.t);

  final List<_Papel> papeles;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in papeles) {
      final tt = ((t - p.demora) / (1 - p.demora)).clamp(0.0, 1.0);
      if (tt <= 0) continue;
      final x = (p.x + p.vx * tt) * size.width;
      // Cae acelerando, como algo liviano.
      final y = -20 + (p.vy * tt + 0.5 * tt * tt) * size.height * 0.8;
      final opacidad = tt > 0.8 ? (1 - tt) / 0.2 : 1.0;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.giro * tt);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: p.ancho, height: p.ancho * 0.5), const Radius.circular(1.5)),
        Paint()..color = p.color.withValues(alpha: opacidad),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PintaConfeti old) => old.t != t;
}

/// "+10" que sube y se desvanece sobre [context] (un botón, una fila).
void mostrarPuntos(BuildContext context, int puntos) {
  if (sinAnimaciones(context)) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  final caja = context.findRenderObject() as RenderBox?;
  if (overlay == null || caja == null || !caja.hasSize) return;
  final centro = caja.localToGlobal(caja.size.center(Offset.zero));
  final tema = Theme.of(context);
  late final OverlayEntry entrada;
  entrada = OverlayEntry(
    builder: (_) => Positioned(
      left: centro.dx - 40,
      top: centro.dy - 24,
      width: 80,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          onEnd: () => entrada.remove(),
          builder: (context, t, _) => Transform.translate(
            offset: Offset(0, -48 * t),
            child: Opacity(
              opacity: t < 0.6 ? 1 : (1 - t) / 0.4,
              child: Text(
                '+$puntos',
                textAlign: TextAlign.center,
                style: tema.textTheme.titleLarge?.copyWith(
                  color: tema.colorScheme.primary,
                  fontWeight: FontWeight.w800,
                  fontFeatures: cifras,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entrada);
}
