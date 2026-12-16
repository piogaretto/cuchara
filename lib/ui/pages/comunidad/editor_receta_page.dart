import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../logic/presupuesto.dart';

import '../../../data/comunidad.dart';
import '../../../logic/texto.dart';
import '../../../models/alimento.dart';
import '../../../models/ingrediente.dart';
import '../../../models/receta.dart';
import '../../../state/comunidad.dart';
import '../../../state/providers.dart';
import '../../tema/tema.dart';
import '../../widgets/comunes.dart';
import 'cuenta_page.dart';
import '../../widgets/hoja.dart';
import '../../../l10n/traducir.dart';

/// Un ingrediente mientras se edita.
class _Ing {
  _Ing(this.alimento, {double? cantidad, this.ajustable = false, this.opcional = false})
      : cantidad = TextEditingController(text: cantidad == null ? '' : cantidadLegible(cantidad));

  final Alimento alimento;
  final TextEditingController cantidad;
  bool ajustable;
  bool opcional;

  double? get valor => double.tryParse(cantidad.text.replaceAll(',', '.'));

  /// [valor] es para la receta entera; se guarda por porción. Si se puede
  /// ajustar, el ajustador la mueve entre la mitad y una vez y media.
  Ingrediente? aIngrediente(int rinde) {
    final total = valor;
    if (total == null || total <= 0) return null;
    final v = total / rinde;
    return Ingrediente(
      alimento: alimento,
      cantidad: v,
      ajustable: ajustable,
      opcional: opcional,
      minimo: ajustable ? v * 0.5 : null,
      maximo: ajustable ? v * 1.5 : null,
    );
  }
}

/// Crear o editar una receta propia de la comunidad.
class EditorRecetaPage extends ConsumerStatefulWidget {
  const EditorRecetaPage({super.key, this.receta, this.compartir = false});

  /// null para una receta nueva.
  final Receta? receta;

  /// Para una receta nueva: si arranca marcada para compartir (desde
  /// Explorar) o solo para la persona (desde Mis recetas).
  final bool compartir;

  @override
  ConsumerState<EditorRecetaPage> createState() => _EditorRecetaPageState();
}

class _EditorRecetaPageState extends ConsumerState<EditorRecetaPage> {
  final _form = GlobalKey<FormState>();
  late final _titulo = TextEditingController(text: widget.receta?.titulo);
  late final _descripcion = TextEditingController(text: widget.receta?.descripcion);
  late final _tiempo = TextEditingController(text: widget.receta?.tiempoMinutos?.toString());
  late final _etiquetas = TextEditingController(text: widget.receta?.etiquetas.join(', '));
  late final _rinde = TextEditingController(text: '${widget.receta?.rinde ?? 1}');
  late TipoComida _tipo = widget.receta?.tipoComida ?? TipoComida.almuerzo;
  late final List<_Ing> _ingredientes = [
    for (final i in widget.receta?.ingredientes ?? const <Ingrediente>[])
      _Ing(i.alimento,
          cantidad: i.cantidad * (widget.receta?.rinde ?? 1), ajustable: i.ajustable, opcional: i.opcional),
  ];
  late final List<TextEditingController> _pasos = [
    for (final p in widget.receta?.pasos ?? const ['']) TextEditingController(text: p),
  ];
  bool _ocupado = false;
  late bool _compartir = switch (widget.receta?.estado) {
    null => widget.compartir,
    EstadoReceta.borrador => false,
    _ => true,
  };

  @override
  void dispose() {
    for (final c in [_titulo, _descripcion, _tiempo, _etiquetas, _rinde, ..._pasos, for (final i in _ingredientes) i.cantidad]) {
      c.dispose();
    }
    super.dispose();
  }

  int get _porciones => (int.tryParse(_rinde.text) ?? 1).clamp(1, 50);

  /// Por porción, que es como se ve en el resto de la app.
  double get _kcal => _ingredientes.fold(0, (s, i) => s + (i.aIngrediente(_porciones)?.kcal ?? 0));
  double get _costo => _ingredientes.fold(0, (s, i) => s + (i.aIngrediente(_porciones)?.costo ?? 0));

  Future<void> _agregarIngrediente() async {
    final ya = {for (final i in _ingredientes) i.alimento.id};
    final elegido = await mostrarHoja<Alimento>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _ElegirAlimento(excluir: ya),
    );
    if (elegido != null) setState(() => _ingredientes.add(_Ing(elegido)));
  }

  Future<void> _guardar({required bool enviar}) async {
    final valido = _form.currentState!.validate();
    if (_ingredientes.isEmpty) {
      avisar(context, ErrorComunidad('Agregá al menos un ingrediente.'.tr));
      return;
    }
    if (!valido) return;
    final pasos = [for (final p in _pasos) if (p.text.trim().isNotEmpty) p.text.trim()];
    if (pasos.isEmpty) {
      avisar(context, ErrorComunidad('Escribí al menos un paso.'.tr));
      return;
    }
    final catalogo = await ref.read(catalogoProvider.future);
    final receta = Receta(
      id: widget.receta?.id ?? '',
      titulo: _titulo.text.trim(),
      descripcion: _descripcion.text.trim(),
      tipoComida: _tipo,
      ingredientes: [for (final i in _ingredientes) i.aIngrediente(_porciones)!],
      rinde: _porciones,
      pasos: pasos,
      etiquetas: [
        for (final e in _etiquetas.text.split(','))
          if (e.trim().isNotEmpty) e.trim().toLowerCase(),
      ].take(8).toList(),
      tiempoMinutos: int.tryParse(_tiempo.text),
      origen: OrigenReceta.usuario,
    );
    setState(() => _ocupado = true);
    try {
      await ref.read(repositorioComunidadProvider).guardarReceta(receta, catalogo, enviar: enviar);
      refrescarComunidad(ref);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(enviar
            ? 'Guardada. La revisamos y, cuando esté aprobada, aparece en Explorar.'.tr
            : 'Guardada solo para vos. Ya aparece en Para vos y en Mi día.'.tr),
      ));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) avisar(context, e);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant);
    final rechazo = widget.receta?.estado == EstadoReceta.rechazada ? widget.receta?.motivoRechazo : null;

    return Scaffold(
      body: Form(
        key: _form,
        child: CustomScrollView(
          slivers: [
            SliverAppBar.large(title: Text(widget.receta == null ? 'Nueva receta'.tr : 'Editar receta'.tr)),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              sliver: SliverList.list(
                children: [
                  if (rechazo != null) ...[
                    Text('No se aprobó: $rechazo'.tr, style: tema.textTheme.bodyMedium?.copyWith(color: esquema.error)),
                    const SizedBox(height: 16),
                  ],
                  Text(
                    'Escribí las cantidades de la receta entera y cuántas porciones rinde. '
                    'La app calcula cada porción y la adapta a cada persona.'.tr,
                    style: secundario,
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _titulo,
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: 80,
                    decoration: InputDecoration(labelText: 'Nombre de la receta'.tr),
                    validator: (v) => (v?.trim().length ?? 0) < 3 ? 'Ponele un nombre'.tr : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _descripcion,
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: 400,
                    maxLines: 3,
                    minLines: 1,
                    decoration: InputDecoration(labelText: 'En una frase, ¿qué es?'.tr),
                  ),
                  const SizedBox(height: 16),
                  Text('Comida'.tr, style: tema.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in TipoComida.values)
                        ChoiceChip(
                          label: Text(t.etiqueta),
                          selected: _tipo == t,
                          onSelected: (_) => setState(() => _tipo = t),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 96,
                        child: TextFormField(
                          controller: _rinde,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: InputDecoration(labelText: 'Rinde'.tr, suffixText: 'porc.'.tr),
                          onChanged: (_) => setState(() {}),
                          validator: (v) {
                            final n = int.tryParse(v ?? '') ?? 0;
                            return n < 1 || n > 50 ? '1 a 50' : null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 104,
                        child: TextFormField(
                          controller: _tiempo,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: InputDecoration(labelText: 'Minutos'.tr, suffixText: 'min'),
                          validator: (v) {
                            if (v == null || v.isEmpty) return null;
                            final n = int.tryParse(v) ?? 0;
                            return n < 1 || n > 600 ? 'Entre 1 y 600'.tr : null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _etiquetas,
                    decoration: InputDecoration(
                      labelText: 'Etiquetas'.tr,
                      helperText: 'Separadas por coma: sin tacc, vegana'.tr,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    children: [
                      Expanded(child: Text('Ingredientes'.tr, style: tema.textTheme.titleLarge)),
                      Kcal(_kcal),
                      Text(' · ${pesos(_costo)} por porción'.tr, style: secundario?.copyWith(fontFeatures: cifras)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Marcá "se ajusta" en lo que se puede achicar o agrandar (arroz, aceite) '
                    'y "opcional" en lo que se puede sacar.'.tr,
                    style: secundario,
                  ),
                  for (final (n, ing) in _ingredientes.indexed) _filaIngrediente(n, ing),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _agregarIngrediente,
                    icon: const Icon(Icons.add),
                    label: Text('Agregar ingrediente'.tr),
                  ),
                  const SizedBox(height: 28),
                  Text('Pasos'.tr, style: tema.textTheme.titleLarge),
                  for (final (n, c) in _pasos.indexed)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: TextFormField(
                        controller: c,
                        textCapitalization: TextCapitalization.sentences,
                        maxLines: null,
                        decoration: InputDecoration(
                          labelText: 'Paso ${n + 1}'.tr,
                          suffixIcon: _pasos.length > 1
                              ? IconButton(
                                  tooltip: 'Quitar paso'.tr,
                                  icon: const Icon(Icons.close),
                                  onPressed: () => setState(() => _pasos.removeAt(n).dispose()),
                                )
                              : null,
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _pasos.length >= 30 ? null : () => setState(() => _pasos.add(TextEditingController())),
                      icon: const Icon(Icons.add),
                      label: Text('Otro paso'.tr),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text('¿Quién la ve?'.tr, style: tema.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(value: false, icon: Icon(Icons.lock_outline), label: Text('Solo yo'.tr)),
                      ButtonSegment(value: true, icon: Icon(Icons.public), label: Text('Todos'.tr)),
                    ],
                    selected: {_compartir},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) => setState(() => _compartir = v.first),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _compartir
                        ? 'La revisamos y, cuando esté aprobada, aparece en Explorar para todos. Mientras tanto ya la tenés vos.'.tr
                        : 'Queda para vos: aparece en Para vos y en Mi día, adaptada a tu objetivo. Podés compartirla cuando quieras.'.tr,
                    style: secundario,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _ocupado ? null : () => _guardar(enviar: _compartir),
                    child: Text(_compartir ? 'Guardar y compartir'.tr : 'Guardar para mí'.tr),
                  ),
                ],
              ),
            ),
            const FinSeguro(),
          ],
        ),
      ),
    );
  }

  Widget _filaIngrediente(int n, _Ing ing) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(ing.alimento.nombre, style: tema.textTheme.titleMedium),
                ),
              ),
              SizedBox(
                width: 104,
                child: TextFormField(
                  controller: ing.cantidad,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontFeatures: cifras),
                  decoration: InputDecoration(suffixText: ing.alimento.unidad, isDense: true),
                  onChanged: (_) => setState(() {}),
                  validator: (_) {
                    final v = ing.valor;
                    return v == null || v <= 0 || v > 20000 ? 'Cantidad'.tr : null;
                  },
                ),
              ),
              IconButton(
                tooltip: 'Quitar ${minuscula(ing.alimento.nombre)}'.tr,
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _ingredientes.removeAt(n).cantidad.dispose()),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: Text('Se ajusta'.tr),
                selected: ing.ajustable,
                onSelected: (v) => setState(() => ing.ajustable = v),
              ),
              FilterChip(
                label: Text('Opcional'.tr),
                selected: ing.opcional,
                onSelected: (v) => setState(() => ing.opcional = v),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Buscador del catálogo para sumar un ingrediente.
class _ElegirAlimento extends ConsumerStatefulWidget {
  const _ElegirAlimento({required this.excluir});
  final Set<String> excluir;

  @override
  ConsumerState<_ElegirAlimento> createState() => _ElegirAlimentoState();
}

class _ElegirAlimentoState extends ConsumerState<_ElegirAlimento> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final catalogo = ref.watch(catalogoProvider).value;
    final q = normalizar(_q);
    final lista = (catalogo?.todos ?? const <Alimento>[])
        .where((a) => !widget.excluir.contains(a.id))
        .where((a) => q.isEmpty || normalizar(a.nombre).contains(q))
        .toList()
      ..sort((a, b) => a.nombre.compareTo(b.nombre));
    final secundario =
        Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SearchBar(
              autoFocus: true,
              hintText: '¿Qué ingrediente?'.tr,
              leading: const Icon(Icons.search),
              elevation: const WidgetStatePropertyAll(0),
              onChanged: (v) => setState(() => _q = v.trim()),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: lista.length + 1,
              itemBuilder: (context, i) {
                if (i == lista.length) {
                  return Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      '¿No está? Por ahora solo se puede usar lo del catálogo, así calculamos bien las calorías.'.tr,
                      style: secundario,
                    ),
                  );
                }
                final a = lista[i];
                return ListTile(
                  title: Text(a.nombre),
                  trailing: Text('${a.kcalPor100.round()} kcal / 100 ${a.unidad}'.tr, style: secundario),
                  onTap: () => Navigator.of(context).pop(a),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
