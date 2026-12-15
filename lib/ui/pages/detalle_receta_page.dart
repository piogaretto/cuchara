import 'package:material_ui/material_ui.dart';

import '../../logic/ajustador_receta.dart';
import '../../logic/texto.dart';
import '../../models/receta.dart';
import '../tema/tema.dart';

/// Muestra una receta. Si viene [ajustada], arranca mostrando las cantidades
/// adaptadas y permite comparar con la original.
class DetalleRecetaPage extends StatefulWidget {
  const DetalleRecetaPage({super.key, required this.receta, this.ajustada});

  final Receta receta;
  final RecetaAjustada? ajustada;

  @override
  State<DetalleRecetaPage> createState() => _DetalleRecetaPageState();
}

class _DetalleRecetaPageState extends State<DetalleRecetaPage> {
  int _porciones = 1;
  late bool _verAjustada = widget.ajustada?.fueAjustada ?? false;

  List<IngredienteAjustado> get _items => _verAjustada
      ? widget.ajustada!.ingredientes
      : [for (final i in widget.receta.ingredientes) IngredienteAjustado(i, i.cantidad)];

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final receta = widget.receta;
    final ajustada = widget.ajustada;
    final items = _items;
    final animar = !MediaQuery.disableAnimationsOf(context);

    double suma(double Function(IngredienteAjustado) f) =>
        items.fold(0, (s, i) => s + f(i));

    final contexto = [
      receta.tipoComida.etiqueta,
      if (receta.tiempoMinutos != null) '${receta.tiempoMinutos} min',
      ...receta.etiquetas,
    ].join(' · ');

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: Text(receta.titulo)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            sliver: SliverList.list(
              children: [
                Text(contexto,
                    style: tema.textTheme.labelLarge?.copyWith(color: esquema.onSurfaceVariant)),
                if (receta.descripcion.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(receta.descripcion, style: tema.textTheme.bodyLarge),
                ],
                if (ajustada != null && ajustada.fueAjustada) ...[
                  const SizedBox(height: 20),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Para vos')),
                      ButtonSegment(value: false, label: Text('Original')),
                    ],
                    selected: {_verAjustada},
                    onSelectionChanged: (s) => setState(() => _verAjustada = s.first),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _verAjustada
                        ? 'Para tu meta de ${ajustada.meta.round()} kcal: '
                            '${ajustada.resumenCambios}.'
                        : 'La receta como fue escrita, ${ajustada.kcalOriginal.round()} kcal.',
                    style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
                  ),
                ],
                const SizedBox(height: 20),
                _Nutrientes(
                  animar: animar,
                  valores: [
                    ('kcal', suma((i) => i.kcal) * _porciones, ''),
                    ('proteína', suma((i) => i.proteina) * _porciones, ' g'),
                    ('carbohidratos', suma((i) => i.carbohidratos) * _porciones, ' g'),
                    ('grasa', suma((i) => i.grasa) * _porciones, ' g'),
                  ],
                ),
                const SizedBox(height: 32),
                Row(
                  children: [
                    Expanded(child: Text('Ingredientes', style: tema.textTheme.titleLarge)),
                    IconButton.outlined(
                      tooltip: 'Una porción menos',
                      onPressed: _porciones > 1 ? () => setState(() => _porciones--) : null,
                      icon: const Icon(Icons.remove),
                    ),
                    SizedBox(
                      width: 92,
                      child: Text(
                        '$_porciones ${_porciones == 1 ? 'porción' : 'porciones'}',
                        textAlign: TextAlign.center,
                        style: tema.textTheme.labelLarge?.copyWith(fontFeatures: cifras),
                      ),
                    ),
                    IconButton.outlined(
                      tooltip: 'Una porción más',
                      onPressed: _porciones < 12 ? () => setState(() => _porciones++) : null,
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final i in items)
                  _FilaIngrediente(
                    item: i,
                    porciones: _porciones,
                    mostrarCambio: _verAjustada && i.cambio,
                    animar: animar,
                  ),
                const SizedBox(height: 32),
                Text('Preparación', style: tema.textTheme.titleLarge),
                const SizedBox(height: 12),
                for (var k = 0; k < receta.pasos.length; k++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 32,
                          child: Text(
                            '${k + 1}',
                            style: tema.textTheme.titleMedium?.copyWith(
                              color: esquema.primary,
                              fontFeatures: cifras,
                            ),
                          ),
                        ),
                        Expanded(child: Text(receta.pasos[k], style: tema.textTheme.bodyLarge)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Las cifras de la porción en una sola franja, de mayor a menor importancia.
class _Nutrientes extends StatelessWidget {
  const _Nutrientes({required this.valores, required this.animar});

  final List<(String, double, String)> valores;
  final bool animar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: esquema.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        child: Row(
          children: [
            for (final (etiqueta, valor, unidad) in valores)
              Expanded(
                child: Column(
                  children: [
                    _NumeroAnimado(
                      valor: valor,
                      animar: animar,
                      formato: (v) => '${v.round()}$unidad',
                      estilo: tema.textTheme.titleLarge?.copyWith(fontFeatures: cifras),
                    ),
                    const SizedBox(height: 2),
                    Text(etiqueta,
                        style: tema.textTheme.labelSmall?.copyWith(color: esquema.onSurfaceVariant)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FilaIngrediente extends StatelessWidget {
  const _FilaIngrediente({
    required this.item,
    required this.porciones,
    required this.mostrarCambio,
    required this.animar,
  });

  final IngredienteAjustado item;
  final int porciones;
  final bool mostrarCambio;
  final bool animar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final unidad = item.ingrediente.unidad;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: _NumeroAnimado(
              valor: item.cantidad * porciones,
              animar: animar,
              formato: (v) => v < 0.05 ? 'sin' : '${cantidadLegible(v)} $unidad',
              estilo: tema.textTheme.titleMedium?.copyWith(
                fontFeatures: cifras,
                color: mostrarCambio ? esquema.primary : null,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.ingrediente.nombre, style: tema.textTheme.bodyLarge),
                if (mostrarCambio)
                  Text(
                    'Original: ${cantidadLegible(item.cantidadOriginal * porciones)} $unidad',
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: esquema.onSurfaceVariant,
                      fontFeatures: cifras,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// El único movimiento de la app: al pasar de la receta original a la tuya
/// (o cambiar porciones) las cantidades corren hasta su nuevo valor.
class _NumeroAnimado extends StatelessWidget {
  const _NumeroAnimado({
    required this.valor,
    required this.formato,
    required this.animar,
    this.estilo,
  });

  final double valor;
  final String Function(double) formato;
  final bool animar;
  final TextStyle? estilo;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: valor),
      duration: animar ? const Duration(milliseconds: 450) : Duration.zero,
      curve: Curves.easeOutExpo,
      builder: (context, v, _) => Text(formato(v), style: estilo),
    );
  }
}
