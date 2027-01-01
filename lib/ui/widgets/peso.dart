import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/health_connect.dart';
import '../../logic/calculo_calorico.dart';
import '../../models/diario.dart';
import '../../models/pais.dart';
import '../../models/perfil.dart';
import '../../models/peso.dart';
import '../../state/entrenamientos.dart';
import '../../state/peso.dart';
import '../../state/providers.dart';
import '../pages/peso_page.dart';
import '../tema/tema.dart';
import 'calendario.dart';
import 'comunes.dart';
import 'gasto_real.dart';
import 'hoja.dart';
import '../../l10n/traducir.dart';

/// "64,8 kg".
String kgLegible(double kg) => '${kg.toStringAsFixed(1).replaceAll('.', paisActual.decimal)} kg';

/// "−0,3 kg" o "+0,2 kg".
String cambioLegible(double kg) {
  final r = (kg * 10).round() / 10;
  if (r == 0) return '0 kg';
  return '${r < 0 ? '−' : '+'}${kgLegible(r.abs())}';
}

/// El bloque "Tu peso" del perfil: la tendencia, la gráfica del último mes
/// y cómo eso mueve la meta.
class BloquePeso extends ConsumerWidget {
  const BloquePeso({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final resumen = ref.watch(resumenPesoProvider).value;
    final hoy = ref.watch(hoyProvider);

    if (resumen == null) {
      return Bloque(
        titulo: 'Tu peso'.tr,
        icono: Icons.monitor_weight_outlined,
        bajada: 'Anotá tu peso cuando te pesés, mejor a la mañana. Con dos semanas de pesadas '
            'vemos a qué ritmo vas y ajustamos tu meta sola.'.tr,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => mostrarAnotarPeso(context, ref),
                icon: const Icon(Icons.add),
                label: Text('Anotar peso'.tr),
              ),
              const BotonPesoHealthConnect(),
            ],
          ),
        ],
      );
    }

    return Bloque(
      titulo: 'Tu peso'.tr,
      icono: Icons.monitor_weight_outlined,
      children: [
        _Cabecera(resumen: resumen),
        const SizedBox(height: 12),
        SizedBox(
          height: 140,
          child: GraficaPeso(resumen: resumen, desde: DateTime(hoy.year, hoy.month, hoy.day - 30), hasta: hoy),
        ),
        const SizedBox(height: 12),
        const EstadoGasto(),
        const SizedBox(height: 8),
        const EstadoAjuste(),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            FilledButton.tonalIcon(
              onPressed: () => mostrarAnotarPeso(context, ref),
              icon: const Icon(Icons.add),
              label: Text('Anotar peso'.tr),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PesoPage())),
              child: Text('Ver todo'.tr),
            ),
          ],
        ),
        Text(
          'Última pesada: ${kgLegible(resumen.ultima.kg)}, ${minusculaFecha(fechaLegible(resumen.ultima.fecha, hoy))}.'.tr,
          style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant, fontFeatures: cifras),
        ),
      ],
    );
  }
}

/// "Hoy" → "hoy", para el medio de una frase.
String minusculaFecha(String f) => f.isEmpty ? f : f[0].toLowerCase() + f.substring(1);

/// El peso de tendencia grande y el ritmo al costado.
class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.resumen});

  final ResumenPeso resumen;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final secundario = tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant, fontFeatures: cifras);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(kgLegible(resumen.actual),
                  style: tema.textTheme.headlineMedium?.copyWith(fontFeatures: cifras, color: esquema.primary)),
              Text('tendencia, sin el agua del día'.tr, style: secundario),
            ],
          ),
        ),
        if (resumen.ritmo case final r?)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(cambioLegible(r), style: tema.textTheme.titleMedium?.copyWith(fontFeatures: cifras)),
              Text('por semana'.tr, style: secundario),
            ],
          ),
      ],
    );
  }
}

/// Qué se busca para el objetivo y cuánto se corrigió la meta por eso.
class EstadoAjuste extends ConsumerWidget {
  const EstadoAjuste({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final resumen = ref.watch(resumenPesoProvider).value;
    final perfil = ref.watch(perfilProvider).value;
    final activo = ref.watch(ajustePesoProvider).value?.activo ?? true;
    if (resumen == null || perfil == null) return const SizedBox.shrink();

    final enElMinimo = perfil.objetivo == Objetivo.bajar && metaEnElMinimo(perfil);
    final buscado = switch (perfil.objetivo) {
      _ when perfil.gestante => 'Mientras tanto no ajustamos tu meta con la balanza.'.tr,
      _ when perfil.menor => 'Hasta los 18 no ajustamos tu meta con la balanza: todavía estás creciendo.'.tr,
      _ when enElMinimo => 'Tu meta ya está en el mínimo, ${metaMinima(perfil).round()} kcal: vas a bajar más despacio.'.tr,
      Objetivo.mantener => 'Para mantener, buscamos que se quede estable.'.tr,
      _ => 'Para tu objetivo buscamos ${cambioLegible(resumen.buscado ?? 0)} por semana.'.tr,
    };
    final String detalle;
    if (perfil.sinBalanza || (enElMinimo && activo)) {
      detalle = '';
    } else if (!activo) {
      detalle = 'Tu meta no se ajusta según el peso.'.tr;
    } else if (resumen.ritmo == null) {
      detalle = 'Con 6 pesadas en dos semanas empezamos a ajustar tu meta.'.tr;
    } else if (perfil.ajusteKcal != 0) {
      final n = perfil.ajusteKcal.round();
      detalle = 'Por cómo venís, tu meta tiene ${n > 0 ? '+' : '−'}${n.abs()} kcal por día. Se revisa cada semana.'.tr;
    } else {
      detalle = 'Vas bien: tu meta no necesita ajuste. Se revisa cada semana.'.tr;
    }
    return Text(
      '$buscado $detalle'.trim(),
      style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant, fontFeatures: cifras),
    );
  }
}

/// "Traer de Health Connect": pide el permiso del peso y lo activa. No
/// aparece si el teléfono no tiene Health Connect o ya está activado.
class BotonPesoHealthConnect extends ConsumerWidget {
  const BotonPesoHealthConnect({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(estadoHealthConnectProvider).value;
    final listo = ref.watch(pesoHealthConnectListoProvider).value ?? false;
    if (listo || estado == null || estado == EstadoHealthConnect.noDisponible || estado == EstadoHealthConnect.hayQueInstalar) {
      return const SizedBox.shrink();
    }
    return OutlinedButton.icon(
      onPressed: () => activarPesoHealthConnect(context, ref, true),
      icon: const Icon(Icons.favorite_outline),
      label: Text('Traer de Health Connect'.tr),
    );
  }
}

Future<void> activarPesoHealthConnect(BuildContext context, WidgetRef ref, bool activar) async {
  final notifier = ref.read(ajustePesoProvider.notifier);
  final ajuste = await ref.read(ajustePesoProvider.future);
  if (!activar) {
    await notifier.poner(ajuste.copiar(healthConnect: false));
    return;
  }
  final fuente = ref.read(fuenteEntrenamientosProvider);
  final ok = await fuente.permisoPeso() || await fuente.pedirPermisoPeso();
  await notifier.poner(ajuste.copiar(healthConnect: ok));
  ref.invalidate(pesoHealthConnectListoProvider);
  if (ok) {
    await revisarPeso(ref);
  } else if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Sin permiso no podemos ver tu peso. Podés darlo cuando quieras desde Health Connect.'.tr),
    ));
  }
}

/// Hoja para anotar el peso de hoy, o de un día anterior.
Future<void> mostrarAnotarPeso(BuildContext context, WidgetRef ref) async {
  final pesadas = ref.read(pesosProvider).value ?? const <RegistroPeso>[];
  final r = await mostrarHoja<({DateTime fecha, double kg})>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _HojaAnotar(
      inicial: pesadas.lastOrNull?.kg ?? ref.read(perfilProvider).value?.pesoKg,
      hoy: ref.read(hoyProvider),
      anotados: {for (final p in pesadas) claveFecha(p.fecha)},
    ),
  );
  if (r == null) return;
  await ref.read(pesosManualesProvider.notifier).anotar(r.fecha, r.kg);
  await revisarPeso(ref);
}

/// Borra la pesada de un día, con "Deshacer".
Future<void> borrarPeso(BuildContext context, WidgetRef ref, RegistroPeso r) async {
  final messenger = ScaffoldMessenger.of(context);
  final contenedor = ProviderScope.containerOf(context, listen: false);
  await contenedor.read(pesosManualesProvider.notifier).borrar(r.fecha);
  await revisarPeso(ref);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      persist: false,
      content: Text('Borraste ${kgLegible(r.kg)}.'.tr),
      action: SnackBarAction(
        label: 'Deshacer'.tr,
        onPressed: () async {
          await contenedor.read(pesosManualesProvider.notifier).anotar(r.fecha, r.kg);
          if (context.mounted) await revisarPeso(ref);
        },
      ),
    ));
}

class _HojaAnotar extends StatefulWidget {
  const _HojaAnotar({this.inicial, required this.hoy, required this.anotados});

  final DateTime hoy;

  /// Los días con peso, para marcarlos en el calendario.
  final Set<String> anotados;
  final double? inicial;

  @override
  State<_HojaAnotar> createState() => _HojaAnotarState();
}

class _HojaAnotarState extends State<_HojaAnotar> {
  late final _c = TextEditingController(
    text: widget.inicial == null ? '' : widget.inicial!.toStringAsFixed(1).replaceAll('.', paisActual.decimal),
  );
  String? _error;
  late DateTime _fecha = widget.hoy;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _listo() {
    final n = double.tryParse(_c.text.replaceAll(',', '.'));
    if (n == null || n < 30 || n > 300) {
      setState(() => _error = 'Tiene que estar entre 30 y 300 kg'.tr);
      return;
    }
    Navigator.of(context).pop((fecha: _fecha, kg: n));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_fecha == widget.hoy ? 'Tu peso de hoy'.tr : 'Tu peso de otro día'.tr, style: tema.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Mejor a la mañana, antes de comer. Si ese día ya lo anotaste, se reemplaza.'.tr,
            style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _c,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            decoration: InputDecoration(labelText: 'Peso'.tr, suffixText: 'kg', errorText: _error),
            onSubmitted: (_) => _listo(),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () async {
                final f = await elegirDia(context, elegido: _fecha, hoy: widget.hoy, marcados: widget.anotados);
                if (f != null && mounted) setState(() => _fecha = f);
              },
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(fechaLegible(_fecha, widget.hoy)),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(onPressed: _listo, child: Text('Guardar'.tr)),
        ],
      ),
    );
  }
}

/// Las pesadas como puntos y la tendencia como línea, entre [desde] y
/// [hasta].
class GraficaPeso extends StatelessWidget {
  const GraficaPeso({super.key, required this.resumen, required this.desde, required this.hasta});

  final ResumenPeso resumen;
  final DateTime desde;
  final DateTime hasta;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    // Si las pesadas empiezan después, la gráfica arranca con ellas.
    final primera = resumen.pesadas.first.fecha;
    final inicio = primera.isAfter(soloFecha(desde)) ? primera : soloFecha(desde);
    final enRango = [for (final r in resumen.pesadas) if (!r.fecha.isBefore(inicio)) r];
    final linea = [for (final t in resumen.tendencia) if (!t.$1.isBefore(inicio)) t];
    return Semantics(
      label: 'Gráfica de tu peso'.tr,
      child: CustomPaint(
        size: Size.infinite,
        painter: _PintaPeso(
          pesadas: enRango,
          linea: linea,
          desde: inicio,
          hasta: soloFecha(hasta),
          punto: esquema.onSurfaceVariant.withValues(alpha: 0.45),
          trazo: esquema.primary,
          guia: esquema.outlineVariant,
          texto: tema.textTheme.labelSmall!.copyWith(color: esquema.onSurfaceVariant, fontFeatures: cifras),
          hoy: hasta,
        ),
      ),
    );
  }
}

class _PintaPeso extends CustomPainter {
  _PintaPeso({
    required this.pesadas,
    required this.linea,
    required this.desde,
    required this.hasta,
    required this.punto,
    required this.trazo,
    required this.guia,
    required this.texto,
    required this.hoy,
  });

  final List<RegistroPeso> pesadas;
  final List<(DateTime, double)> linea;
  final DateTime desde;
  final DateTime hasta;
  final DateTime hoy;
  final Color punto;
  final Color trazo;
  final Color guia;
  final TextStyle texto;

  TextPainter _t(String s) => TextPainter(text: TextSpan(text: s, style: texto), textDirection: TextDirection.ltr)..layout();

  @override
  void paint(Canvas canvas, Size size) {
    if (pesadas.isEmpty && linea.isEmpty) return;
    final valores = [for (final p in pesadas) p.kg, for (final l in linea) l.$2];
    var lo = valores.reduce(min), hi = valores.reduce(max);
    // Al menos 2 kg de alto, para que medio kilo no parezca un precipicio.
    final medio = (lo + hi) / 2, alto = max(2.0, (hi - lo) * 1.2);
    lo = medio - alto / 2;
    hi = medio + alto / 2;

    const izq = 36.0, abajo = 18.0;
    final ancho = size.width - izq, alto2 = size.height - abajo;
    final dias = max(1, hasta.difference(desde).inHours / 24);
    double x(DateTime d) => izq + ancho * (d.difference(desde).inHours / 24) / dias;
    double y(double kg) => alto2 * (1 - (kg - lo) / (hi - lo));

    // Tres guías con su peso.
    final pinturaGuia = Paint()
      ..color = guia
      ..strokeWidth = 1;
    for (final f in [0.15, 0.5, 0.85]) {
      final kg = lo + (hi - lo) * (1 - f);
      final yy = alto2 * f;
      canvas.drawLine(Offset(izq, yy), Offset(size.width, yy), pinturaGuia);
      final tp = _t(kg.toStringAsFixed(kg.abs() >= 100 ? 0 : 1).replaceAll('.', paisActual.decimal));
      tp.paint(canvas, Offset(izq - tp.width - 6, yy - tp.height / 2));
    }

    // Las fechas de los extremos.
    final ini = _t(minusculaFecha(fechaLegible(desde, hoy)));
    ini.paint(canvas, Offset(izq, size.height - ini.height));
    final fin = _t(minusculaFecha(fechaLegible(hasta, hoy)));
    fin.paint(canvas, Offset(size.width - fin.width, size.height - fin.height));

    final pinturaPunto = Paint()..color = punto;
    for (final p in pesadas) {
      canvas.drawCircle(Offset(x(p.fecha), y(p.kg)), 3, pinturaPunto);
    }
    if (linea.length >= 2) {
      final camino = Path()..moveTo(x(linea.first.$1), y(linea.first.$2));
      for (final l in linea.skip(1)) {
        camino.lineTo(x(l.$1), y(l.$2));
      }
      canvas.drawPath(
        camino,
        Paint()
          ..color = trazo
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }
    if (linea.isNotEmpty) {
      canvas.drawCircle(Offset(x(linea.last.$1), y(linea.last.$2)), 4.5, Paint()..color = trazo);
    }
  }

  @override
  bool shouldRepaint(covariant _PintaPeso old) =>
      old.pesadas != pesadas || old.linea != linea || old.trazo != trazo || old.desde != desde;
}

