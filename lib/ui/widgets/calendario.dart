import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../models/diario.dart';
import '../tema/tema.dart';
import 'hoja.dart';

/// Elegir un día en un calendario del mes. Los [marcados] (con algo anotado)
/// llevan un punto. Devuelve el día elegido, o null si se cerró sin elegir.
///
/// Es propio y no el de Material porque la app no carga las traducciones de
/// Flutter: ese saldría en inglés.
Future<DateTime?> elegirDia(
  BuildContext context, {
  required DateTime elegido,
  required DateTime hoy,
  Set<String> marcados = const {},
}) =>
    mostrarHoja<DateTime>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => SingleChildScrollView(child: _Calendario(elegido: elegido, hoy: hoy, marcados: marcados)),
    );

class _Calendario extends StatefulWidget {
  const _Calendario({required this.elegido, required this.hoy, required this.marcados});

  final DateTime elegido;

  /// El último día que se puede elegir.
  final DateTime hoy;
  final Set<String> marcados;

  @override
  State<_Calendario> createState() => _CalendarioState();
}

class _CalendarioState extends State<_Calendario> {
  late DateTime _mes = DateTime(widget.elegido.year, widget.elegido.month);

  void _mover(int meses) => setState(() => _mes = DateTime(_mes.year, _mes.month + meses));

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final hoy = soloFecha(widget.hoy);
    final dias = DateTime(_mes.year, _mes.month + 1, 0).day;
    final huecos = _mes.weekday - DateTime.monday;
    final hayMas = _mes.isBefore(DateTime(hoy.year, hoy.month));

    Widget dia(int n) {
      final fecha = DateTime(_mes.year, _mes.month, n);
      final elegido = fecha == soloFecha(widget.elegido);
      final esHoy = fecha == hoy;
      final futuro = fecha.isAfter(hoy);
      final marcado = widget.marcados.contains(claveFecha(fecha));
      final color = futuro
          ? esquema.onSurface.withValues(alpha: 0.38)
          : elegido
              ? esquema.onPrimary
              : esHoy
                  ? esquema.primary
                  : esquema.onSurface;
      return Semantics(
        button: !futuro,
        selected: elegido,
        label: '$n ${mesLegible(_mes)}${marcado ? ', con algo anotado'.tr : ''}',
        excludeSemantics: true,
        onTap: futuro ? null : () => Navigator.of(context).pop(fecha),
        child: InkResponse(
          key: Key('dia-${claveFecha(fecha)}'),
          onTap: futuro ? null : () => Navigator.of(context).pop(fecha),
          radius: 24,
          child: Center(
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: elegido ? esquema.primary : null,
                border: esHoy && !elegido ? Border.all(color: esquema.primary) : null,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    '$n',
                    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
                    style: tema.textTheme.bodyMedium?.copyWith(color: color, fontFeatures: cifras),
                  ),
                  if (marcado)
                    Positioned(
                      bottom: 4,
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: elegido ? esquema.onPrimary : esquema.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Mes anterior'.tr,
                onPressed: () => _mover(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  mesLegible(_mes, conAnio: true),
                  textAlign: TextAlign.center,
                  style: tema.textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Mes siguiente'.tr,
                onPressed: hayMas ? () => _mover(1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final d in diasDeSemana(inicioDeSemana(hoy)))
                Expanded(
                  child: Text(
                    diaCorto(d),
                    textAlign: TextAlign.center,
                    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                    style: tema.textTheme.labelMedium?.copyWith(color: esquema.onSurfaceVariant),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (var fila = 0; fila * 7 < huecos + dias; fila++)
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  for (var c = 0; c < 7; c++)
                    Expanded(
                      child: switch (fila * 7 + c - huecos + 1) {
                        final n when n >= 1 && n <= dias => dia(n),
                        _ => const SizedBox.shrink(),
                      },
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
