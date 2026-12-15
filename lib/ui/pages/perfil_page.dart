import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/calculo_calorico.dart';
import '../../models/perfil.dart';
import '../../state/providers.dart';

class PerfilPage extends ConsumerStatefulWidget {
  const PerfilPage({super.key, required this.alGuardar});

  final VoidCallback alGuardar;

  @override
  ConsumerState<PerfilPage> createState() => _PerfilPageState();
}

class _PerfilPageState extends ConsumerState<PerfilPage> {
  final _form = GlobalKey<FormState>();
  final _base = TextEditingController();
  final _extra = TextEditingController(text: '0');
  Objetivo _objetivo = Objetivo.mantener;
  bool _cargado = false;

  @override
  void dispose() {
    _base.dispose();
    _extra.dispose();
    super.dispose();
  }

  void _completarDesde(Perfil? p) {
    if (_cargado) return;
    _cargado = true;
    if (p == null) return;
    _base.text = p.gastoBase.round().toString();
    _extra.text = p.gastoExtra.round().toString();
    _objetivo = p.objetivo;
  }

  String? _validar(String? v, {required bool obligatorio}) {
    if (v == null || v.trim().isEmpty) {
      return obligatorio ? 'Completá este dato' : null;
    }
    final n = double.tryParse(v.replaceAll(',', '.'));
    if (n == null || n < 0) return 'Ingresá un número válido';
    if (obligatorio && (n < 800 || n > 6000)) return 'Entre 800 y 6000 kcal';
    return null;
  }

  Perfil? _perfilActual() {
    final base = double.tryParse(_base.text.replaceAll(',', '.'));
    if (base == null) return null;
    final extra = double.tryParse(_extra.text.replaceAll(',', '.')) ?? 0;
    return Perfil(gastoBase: base, gastoExtra: extra, objetivo: _objetivo);
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    await ref.read(perfilProvider.notifier).guardar(_perfilActual()!);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Perfil guardado')));
    widget.alGuardar();
  }

  @override
  Widget build(BuildContext context) {
    final perfil = ref.watch(perfilProvider);
    if (perfil.isLoading) return const Center(child: CircularProgressIndicator());
    _completarDesde(perfil.value);
    final vistaPrevia = _perfilActual();

    return Form(
      key: _form,
      onChanged: () => setState(() {}),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Tu perfil', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 16),
          TextFormField(
            controller: _base,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Gasto diario (kcal)',
              helperText: 'Lo que gastás en un día normal, sin entrenar.',
              border: OutlineInputBorder(),
            ),
            validator: (v) => _validar(v, obligatorio: true),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _extra,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Gasto extra (kcal)',
              helperText: 'Entrenamiento o deporte, en promedio por día.',
              border: OutlineInputBorder(),
            ),
            validator: (v) => _validar(v, obligatorio: false),
          ),
          const SizedBox(height: 16),
          Text('Objetivo', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<Objetivo>(
            segments: [
              for (final o in Objetivo.values)
                ButtonSegment(value: o, label: Text(o.etiqueta)),
            ],
            selected: {_objetivo},
            onSelectionChanged: (s) => setState(() => _objetivo = s.first),
          ),
          const SizedBox(height: 16),
          if (vistaPrevia != null)
            Text('Tu meta: ${metaDiaria(vistaPrevia).round()} kcal por día.',
                style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          FilledButton(onPressed: _guardar, child: const Text('Guardar')),
        ],
      ),
    );
  }
}
