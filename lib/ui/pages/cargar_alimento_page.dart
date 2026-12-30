import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/presupuesto.dart';
import '../../logic/texto.dart';
import '../../models/alimento.dart';
import '../../models/pais.dart';
import '../../state/alimentos_propios.dart';
import '../widgets/hoja.dart';

/// Cargar un alimento que no está, copiando la tabla del paquete. Al guardar
/// cierra la página y devuelve el [Alimento]. Con [propio], corrige uno.
class CargarAlimentoPage extends ConsumerStatefulWidget {
  const CargarAlimentoPage({super.key, this.nombre = '', this.propio});

  /// Lo que se estaba buscando.
  final String nombre;
  final AlimentoPropio? propio;

  @override
  ConsumerState<CargarAlimentoPage> createState() => _CargarAlimentoPageState();
}

class _CargarAlimentoPageState extends ConsumerState<CargarAlimentoPage> {
  final _form = GlobalKey<FormState>();
  late final Alimento? _a = widget.propio?.alimento;
  late String _unidad = _a?.unidad ?? 'g';

  static String _texto(double? v) => v == null
      ? ''
      : v.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '').replaceAll('.', paisActual.decimal);

  late final _nombre = TextEditingController(
    text: _a?.nombre ?? (widget.nombre.isEmpty ? '' : widget.nombre[0].toUpperCase() + widget.nombre.substring(1)),
  );
  late final _para = TextEditingController(text: '100');
  late final _porcion = TextEditingController(text: _texto(_a?.medida('porcion')?.gramos));
  late final _valores = {
    'energia': TextEditingController(text: _texto(_a?.kcalPor100)),
    for (final k in const ['proteina', 'carbohidratos', 'grasa', 'fibra', 'azucares', 'saturadas', 'sodio'])
      k: TextEditingController(text: _texto(_a?.nutrientes[k])),
  };

  @override
  void dispose() {
    for (final c in [_nombre, _para, _porcion, ..._valores.values]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Coma o punto, los dos separan decimales: "3.125" g son 3,125.
  double? _num(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));

  /// Lo escrito, llevado a cada 100 g o ml.
  double? _por100(String clave) {
    // El sodio sí llega a los miles: "1.200" mg.
    final v = clave == 'sodio' ? leerMonto(_valores[clave]!.text) : _num(_valores[clave]!);
    final para = _num(_para);
    return v == null || para == null || para <= 0 ? null : v * 100 / para;
  }

  /// Las kcal que darían los macros, si están muy lejos de las escritas: casi
  /// siempre es un número mal copiado (o los kJ en lugar de las kcal).
  int? get _kcalQueDarian {
    final [kcal, p, c, g] = [for (final k in const ['energia', 'proteina', 'carbohidratos', 'grasa']) _num(_valores[k]!)];
    if (kcal == null || p == null || c == null || g == null) return null;
    final cuenta = 4 * p + 4 * c + 9 * g;
    final para = _num(_para) ?? 100;
    return (cuenta - kcal).abs() > 20 * para / 100 && (cuenta - kcal).abs() > 0.25 * kcal ? cuenta.round() : null;
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final para = _num(_para)!;
    final navigator = Navigator.of(context);
    final nuevo = AlimentoPropio.nuevo(
      id: _a?.id ?? '${Alimento.prefijoPropio}${DateTime.now().millisecondsSinceEpoch}',
      nombre: _nombre.text.trim(),
      unidad: _unidad,
      kcal: _por100('energia')!,
      proteina: _por100('proteina')!,
      carbohidratos: _por100('carbohidratos')!,
      grasa: _por100('grasa')!,
      fibra: _por100('fibra'),
      azucares: _por100('azucares'),
      saturadas: _por100('saturadas'),
      sodio: _por100('sodio'),
      // Si la etiqueta es por porción, esa es la porción.
      porcion: _num(_porcion) ?? (para == 100 ? null : para),
    );
    await ref.read(alimentosPropiosProvider.notifier).guardar(nuevo);
    navigator.pop(nuevo.alimento);
  }

  Future<void> _borrar() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final n = ref.read(alimentosPropiosProvider.notifier);
    await n.guardar(AlimentoPropio(_a!, oculto: true));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Borraste ${minuscula(_a.nombre)}. Lo que ya anotaste queda igual.'.tr),
        action: SnackBarAction(label: 'Deshacer'.tr, onPressed: () => n.guardar(AlimentoPropio(_a))),
        persist: false,
      ));
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    final numeros = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];

    Widget campo(String clave, String etiqueta, {String unidad = 'g', bool obligatorio = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextFormField(
            key: Key('propio-$clave'),
            controller: _valores[clave],
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.next,
            inputFormatters: numeros,
            decoration: InputDecoration(labelText: etiqueta, suffixText: unidad),
            onChanged: (_) => setState(() {}),
            validator: (t) {
              if (t!.trim().isEmpty) return obligatorio ? 'Copialo del paquete; si no tiene, poné 0'.tr : null;
              final v = _por100(clave);
              if (v == null) return 'Escribí un número'.tr;
              // Ningún alimento pasa de esto: la grasa pura son 900 kcal.
              final tope = switch (clave) { 'energia' => 900, 'sodio' => 40000, _ => 100 };
              return v > tope * 1.01 ? 'Es demasiado para esa cantidad. Revisá el número'.tr : null;
            },
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(_a == null ? 'Cargar un alimento'.tr : 'Corregir los datos'.tr),
        actions: [
          if (_a != null)
            IconButton(tooltip: 'Borrar alimento'.tr, icon: const Icon(Icons.delete_outline), onPressed: _borrar),
        ],
      ),
      bottomNavigationBar: BordeInferiorSeguro(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(onPressed: _guardar, child: Text('Guardar alimento'.tr)),
        ),
      ),
      body: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Copiá los números de la tabla del paquete. Queda guardado para la próxima.'.tr, style: secundario),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('propio-nombre'),
                controller: _nombre,
                autofocus: _nombre.text.isEmpty,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                maxLength: 60,
                decoration: InputDecoration(labelText: 'Nombre'.tr, counterText: ''),
                validator: (t) => t!.trim().isEmpty ? 'Poné cómo se llama'.tr : null,
              ),
              const SizedBox(height: 20),
              Text('¿Para qué cantidad son los números?'.tr, style: tema.textTheme.titleMedium),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      key: const Key('propio-para'),
                      controller: _para,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: numeros,
                      decoration: InputDecoration(
                        labelText: 'Cada'.tr,
                        suffixText: _unidad,
                        helperText: '100, o lo que pesa la porción'.tr,
                        helperMaxLines: 2,
                      ),
                      onChanged: (_) => setState(() {}),
                      validator: (t) => t!.isEmpty || (_num(_para) ?? 0) <= 0 ? 'Escribí un número'.tr : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 'g', label: Text('g')),
                        ButtonSegment(value: 'ml', label: Text('ml')),
                      ],
                      selected: {_unidad},
                      onSelectionChanged: (s) => setState(() => _unidad = s.first),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              campo('energia', 'Calorías'.tr, unidad: 'kcal', obligatorio: true),
              campo('proteina', 'Proteína'.tr, obligatorio: true),
              campo('carbohidratos', 'Carbohidratos'.tr, obligatorio: true),
              campo('grasa', 'Grasas totales'.tr, obligatorio: true),
              if (_kcalQueDarian case final k?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Con esos números darían unas $k kcal. Fijate que no hayas copiado los kJ o una porción distinta.'.tr,
                    style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.error),
                  ),
                ),
              const SizedBox(height: 8),
              Text('Si los tenés a mano'.tr, style: tema.textTheme.titleMedium),
              const SizedBox(height: 8),
              campo('fibra', 'Fibra'.tr),
              campo('azucares', 'Azúcares'.tr),
              campo('saturadas', 'Grasas saturadas'.tr),
              campo('sodio', 'Sodio'.tr, unidad: 'mg'),
              TextFormField(
                key: const Key('propio-porcion'),
                controller: _porcion,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: numeros,
                decoration: InputDecoration(
                  labelText: 'Cuánto pesa una porción'.tr,
                  suffixText: _unidad,
                  helperText: 'Así después podés anotar «1 porción»'.tr,
                ),
                validator: (t) =>
                    t!.trim().isNotEmpty && (_num(_porcion) ?? 0) <= 0 ? 'Escribí un número'.tr : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
