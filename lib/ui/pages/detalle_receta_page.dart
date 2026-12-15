import 'package:material_ui/material_ui.dart';

import '../../logic/ajustador_receta.dart';
import '../../models/receta.dart';

/// Muestra una receta. Si viene [ajustada], muestra las cantidades
/// adaptadas y marca qué cambió respecto de la original.
class DetalleRecetaPage extends StatefulWidget {
  const DetalleRecetaPage({super.key, required this.receta, this.ajustada});

  final Receta receta;
  final RecetaAjustada? ajustada;

  @override
  State<DetalleRecetaPage> createState() => _DetalleRecetaPageState();
}

class _DetalleRecetaPageState extends State<DetalleRecetaPage> {
  int _porciones = 1;

  String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final receta = widget.receta;
    final items = widget.ajustada?.ingredientes ??
        [for (final i in receta.ingredientes) IngredienteAjustado(i, i.cantidad)];
    final kcal = items.fold<double>(0, (s, i) => s + i.kcal);
    final proteina = items.fold<double>(0, (s, i) => s + i.proteina);
    final carbs = items.fold<double>(0, (s, i) => s + i.carbohidratos);
    final grasa = items.fold<double>(0, (s, i) => s + i.grasa);

    return Scaffold(
      appBar: AppBar(title: Text(receta.titulo)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (receta.descripcion.isNotEmpty) Text(receta.descripcion),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 4, children: [
            Chip(label: Text(receta.tipoComida.etiqueta)),
            if (receta.tiempoMinutos != null)
              Chip(label: Text('${receta.tiempoMinutos} min')),
            for (final e in receta.etiquetas) Chip(label: Text(e)),
          ]),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _Dato('kcal', '${kcal.round()}'),
                  _Dato('Proteína', '${proteina.round()} g'),
                  _Dato('Carbos', '${carbs.round()} g'),
                  _Dato('Grasa', '${grasa.round()} g'),
                ],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Valores por porción.', textAlign: TextAlign.center),
          ),
          if (widget.ajustada?.fueAjustada ?? false)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Adaptada a tu meta de ${widget.ajustada!.meta.round()} kcal '
                '(la original tiene ${widget.ajustada!.kcalOriginal.round()}).',
                style: TextStyle(color: tema.colorScheme.primary),
              ),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text('Ingredientes', style: tema.textTheme.titleLarge),
              const Spacer(),
              IconButton(
                onPressed: _porciones > 1 ? () => setState(() => _porciones--) : null,
                icon: const Icon(Icons.remove),
              ),
              Text('$_porciones ${_porciones == 1 ? 'porción' : 'porciones'}'),
              IconButton(
                onPressed: () => setState(() => _porciones++),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          for (final i in items)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(i.ingrediente.nombre),
              subtitle: i.cambio
                  ? Text(
                      'Original: ${_num(i.cantidadOriginal * _porciones)} ${i.ingrediente.unidad}',
                      style: const TextStyle(decoration: TextDecoration.lineThrough),
                    )
                  : null,
              trailing: Text(
                '${_num(i.cantidad * _porciones)} ${i.ingrediente.unidad}',
                style: i.cambio
                    ? TextStyle(color: tema.colorScheme.primary, fontWeight: FontWeight.bold)
                    : null,
              ),
            ),
          const SizedBox(height: 16),
          Text('Preparación', style: tema.textTheme.titleLarge),
          const SizedBox(height: 8),
          for (var k = 0; k < receta.pasos.length; k++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('${k + 1}. ${receta.pasos[k]}'),
            ),
        ],
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.titulo, this.valor);

  final String titulo;
  final String valor;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(valor, style: Theme.of(context).textTheme.titleMedium),
          Text(titulo, style: Theme.of(context).textTheme.bodySmall),
        ],
      );
}
