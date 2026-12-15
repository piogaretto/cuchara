import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/calculo_calorico.dart';
import '../../models/perfil.dart';
import '../../models/receta.dart';
import '../../state/providers.dart';
import '../../logic/texto.dart';
import '../tema/tema.dart';
import '../widgets/hoja_alimento.dart';

class PerfilPage extends ConsumerStatefulWidget {
  const PerfilPage({super.key, required this.alGuardar});

  final VoidCallback alGuardar;

  @override
  ConsumerState<PerfilPage> createState() => _PerfilPageState();
}

class _PerfilPageState extends ConsumerState<PerfilPage> {
  final _form = GlobalKey<FormState>();
  final _base = TextEditingController();
  final _extra = TextEditingController();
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
    _extra.text = p.gastoExtra == 0 ? '' : p.gastoExtra.round().toString();
    _objetivo = p.objetivo;
  }

  String? _validarBase(String? v) {
    final n = int.tryParse(v ?? '');
    if (n == null) return 'Poné cuántas kcal gastás en un día normal';
    if (n < 800 || n > 6000) return 'Tiene que estar entre 800 y 6000 kcal';
    return null;
  }

  String? _validarExtra(String? v) {
    if (v == null || v.isEmpty) return null;
    final n = int.tryParse(v);
    if (n == null || n > 4000) return 'Tiene que estar entre 0 y 4000 kcal';
    return null;
  }

  Perfil? _perfilActual() {
    final base = int.tryParse(_base.text);
    if (base == null || base < 800) return null;
    final extra = int.tryParse(_extra.text) ?? 0;
    return Perfil(
      gastoBase: base.toDouble(),
      gastoExtra: extra.toDouble(),
      objetivo: _objetivo,
    );
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    await ref.read(perfilProvider.notifier).guardar(_perfilActual()!);
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Listo, las recetas ya están ajustadas')));
    widget.alGuardar();
  }

  @override
  Widget build(BuildContext context) {
    final perfil = ref.watch(perfilProvider);
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;

    if (perfil.isLoading) return const Center(child: CircularProgressIndicator());
    _completarDesde(perfil.value);
    final vista = _perfilActual();

    return Form(
      key: _form,
      onChanged: () => setState(() {}),
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          const SliverAppBar.large(title: Text('Tu perfil')),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            sliver: SliverList.list(
              children: [
                Text(
                  'Con esto calculamos cuánto te conviene comer en cada comida.',
                  style: tema.textTheme.bodyLarge?.copyWith(color: esquema.onSurfaceVariant),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _base,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Gasto diario',
                    suffixText: 'kcal',
                    helperText: 'Lo que gastás en un día normal, sin entrenar.',
                  ),
                  validator: _validarBase,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _extra,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Gasto extra (opcional)',
                    suffixText: 'kcal',
                    helperText: 'Entrenamiento o deporte, en promedio por día.',
                  ),
                  validator: _validarExtra,
                ),
                const SizedBox(height: 28),
                Text('Objetivo', style: tema.textTheme.titleMedium),
                const SizedBox(height: 12),
                SegmentedButton<Objetivo>(
                  showSelectedIcon: false,
                  segments: [
                    for (final o in Objetivo.values)
                      ButtonSegment(value: o, label: Text(_corto(o))),
                  ],
                  selected: {_objetivo},
                  onSelectionChanged: (s) => setState(() => _objetivo = s.first),
                ),
                const SizedBox(height: 28),
                if (vista != null) _Resumen(perfil: vista),
                const SizedBox(height: 24),
                FilledButton(onPressed: _guardar, child: const Text('Guardar y ver mis recetas')),
                const SizedBox(height: 48),
                const _AlimentosEvitados(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _corto(Objetivo o) => switch (o) {
        Objetivo.bajar => 'Bajar',
        Objetivo.mantener => 'Mantener',
        Objetivo.subir => 'Subir',
      };
}

/// Cómo se llega a la meta, con la cuenta a la vista.
class _Resumen extends StatelessWidget {
  const _Resumen({required this.perfil});

  final Perfil perfil;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final total = perfil.gastoBase + perfil.gastoExtra;
    final ajuste = switch (perfil.objetivo) {
      Objetivo.bajar => ', menos 20 % para bajar de peso',
      Objetivo.mantener => '',
      Objetivo.subir => ', más 12 % para subir de peso',
    };
    final numeros = tema.textTheme.bodyMedium?.copyWith(fontFeatures: cifras);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(children: [
            const TextSpan(text: 'Tu meta: '),
            TextSpan(
              text: '${metaDiaria(perfil).round()} kcal por día',
              style: TextStyle(color: esquema.primary, fontFeatures: cifras),
            ),
          ]),
          style: tema.textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          'Gastás ${total.round()} kcal$ajuste.',
          style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        for (final t in TipoComida.values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(child: Text(t.etiqueta, style: tema.textTheme.bodyMedium)),
                Text('${metaPorComida(perfil, t).round()} kcal', style: numeros),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Text(
          'El snack va en lugar de la merienda, no además.',
          style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// Lo que la persona no come, con lo que hacemos en cada caso.
class _AlimentosEvitados extends ConsumerWidget {
  const _AlimentosEvitados();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final catalogo = ref.watch(catalogoProvider).value;
    final preferencias = ref.watch(preferenciasProvider).value ?? const {};
    if (catalogo == null) return const SizedBox.shrink();

    final entradas = preferencias.entries
        .where((e) => catalogo.buscar(e.key) != null)
        .toList()
      ..sort((a, b) => catalogo.obtener(a.key).nombre.compareTo(catalogo.obtener(b.key).nombre));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Alimentos que no comés', style: tema.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          entradas.isEmpty
              ? 'Si algo no te gusta o te cae mal, lo cambiamos por algo parecido o lo sacamos de tus recetas.'
              : 'Tocá uno para cambiar qué hacemos con él.',
          style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        for (final e in entradas)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(catalogo.obtener(e.key).nombre),
            subtitle: Text(_que(catalogo.buscar(e.value.reemplazoId ?? '')?.nombre, e.value.motivo.etiqueta)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => mostrarHojaAlimento(context, catalogo.obtener(e.key)),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => mostrarBuscadorAlimentos(context),
          icon: const Icon(Icons.add),
          label: const Text('Agregar alimento'),
        ),
      ],
    );
  }

  String _que(String? reemplazo, String motivo) =>
      reemplazo == null ? '$motivo · sin reemplazo' : '$motivo · cambiado por ${minuscula(reemplazo)}';
}
