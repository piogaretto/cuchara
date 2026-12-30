import 'package:material_ui/material_ui.dart';

import '../../logic/presupuesto.dart';
import '../tema/tema.dart';
import '../../l10n/traducir.dart';

/// Una receta en una lista: nombre, una línea de contexto y las kcal
/// alineadas a la derecha en columna.
class FilaReceta extends StatelessWidget {
  const FilaReceta({
    super.key,
    required this.titulo,
    required this.detalle,
    required this.kcal,
    required this.onTap,
    this.detalleDestacado = false,
    this.accion,
    this.pie,
  });

  final String titulo;
  final String detalle;
  final double kcal;
  final VoidCallback onTap;

  /// Pinta el detalle con el color de acento (p. ej. cuando la receta cambió).
  final bool detalleDestacado;

  /// Un botón al final de la fila, aparte de tocarla.
  final Widget? accion;

  /// Debajo del detalle.
  final Widget? pie;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, accion == null ? 20 : 8, 14),
        child: Row(
          crossAxisAlignment: accion == null ? CrossAxisAlignment.start : CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo, style: tema.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    detalle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.bodyMedium?.copyWith(
                      color: detalleDestacado ? esquema.primary : esquema.onSurfaceVariant,
                    ),
                  ),
                  ?pie,
                ],
              ),
            ),
            const SizedBox(width: 16),
            Kcal(kcal),
            ?accion,
          ],
        ),
      ),
    );
  }
}

/// "485 kcal" con cifras tabulares, el número con más peso que la unidad.
class Kcal extends StatelessWidget {
  const Kcal(this.valor, {super.key});

  final double valor;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Text.rich(
      TextSpan(children: [
        TextSpan(
          text: '${valor.round()}',
          style: tema.textTheme.titleMedium?.copyWith(fontFeatures: cifras),
        ),
        TextSpan(
          text: ' kcal',
          style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ]),
    );
  }
}

/// Las kcal y, abajo y más chico, lo que sale en el súper.
class KcalYPrecio extends StatelessWidget {
  const KcalYPrecio({super.key, required this.kcal, required this.costo});

  final double kcal;
  final double costo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Kcal(kcal),
        Text(
          pesos(costo),
          style: tema.textTheme.bodySmall?.copyWith(
            color: tema.colorScheme.onSurfaceVariant,
            fontFeatures: cifras,
          ),
        ),
      ],
    );
  }
}

/// Encabezado de un grupo dentro de una lista.
class EncabezadoSeccion extends StatelessWidget {
  const EncabezadoSeccion(this.titulo, {super.key, this.extra, this.color});

  final String titulo;
  final String? extra;

  /// Si está, un punto de ese color antes del título.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 4),
      child: Row(
        children: [
          if (color != null) ...[
            DecoratedBox(
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: const SizedBox.square(dimension: 10),
            ),
            const SizedBox(width: 8),
          ],
          Text(titulo, style: tema.textTheme.titleSmall?.copyWith(color: tema.colorScheme.primary)),
          const Spacer(),
          if (extra != null)
            Text(
              extra!,
              style: tema.textTheme.bodySmall?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
                fontFeatures: cifras,
              ),
            ),
        ],
      ),
    );
  }
}

/// Estado de error con una forma de reintentar.
class ErrorConReintento extends StatelessWidget {
  const ErrorConReintento({super.key, required this.mensaje, required this.onReintentar});

  final String mensaje;
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(mensaje, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onReintentar, child: Text('Reintentar'.tr)),
          ],
        ),
      ),
    );
  }
}

/// Un área de una pantalla larga, con fondo propio para que se lea separada
/// de las demás: título con ícono, una bajada opcional y su contenido.
class Bloque extends StatelessWidget {
  const Bloque({
    super.key,
    required this.titulo,
    required this.icono,
    required this.children,
    this.bajada,
    this.destacado = false,
    this.insignia,
  });

  final String titulo;
  final IconData icono;

  /// Va en lugar de [icono]: por ejemplo, el icono de otra app.
  final Widget? insignia;
  final String? bajada;
  final List<Widget> children;

  /// Con borde de acento: para el resultado de lo que se cargó arriba.
  final bool destacado;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: destacado ? esquema.surface : esquema.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: destacado ? BorderSide(color: esquema.primary, width: 1.5) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  insignia ?? Icon(icono, size: 20, color: esquema.primary),
                  SizedBox(width: insignia == null ? 10 : 12),
                  Expanded(
                    child: Text(titulo, style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
              if (bajada != null) ...[
                const SizedBox(height: 6),
                Text(bajada!, style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant)),
              ],
              const SizedBox(height: 16),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}
