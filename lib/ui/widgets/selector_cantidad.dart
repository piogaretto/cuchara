import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/logros.dart' show comidasPrincipales;
import '../../logic/medidas.dart';
import '../../logic/texto.dart';
import '../../models/alimento.dart';
import '../../models/dia.dart';
import '../../models/medida.dart';
import '../../models/pais.dart';
import '../../models/receta.dart' show TipoComida;

/// Lo que se escribe para decir cuánto de un alimento: un número y en qué se
/// mide (unidades medianas, tazas… o g/ml, con [medida] en null).
class ControlCantidad extends ChangeNotifier {
  /// Una de su medida habitual (un huevo mediano), o 100 g si se mide por peso.
  ControlCantidad(this.alimento) : _medida = alimento.medidaInicial {
    _iniciar(_medida == null ? '100' : '1');
  }

  /// Con la medida habitual elegida y el número por escribir.
  ControlCantidad.vacio(this.alimento) : _medida = alimento.medidaInicial {
    _iniciar('');
  }

  /// Con lo que ya estaba anotado.
  ControlCantidad.de(this.alimento, EntradaAlimento e) : _comida = e.comida {
    final m = e.medida == null ? null : alimento.medida(e.medida!);
    _medida = e.unidades == null ? null : m;
    _iniciar(_medida == null ? cantidadLegible(e.cantidad) : _numero(e.unidades!));
  }

  /// Con [cantidad] g o ml, dicha en medidas si queda a menos de
  /// [tolerancia] de un número redondo.
  ControlCantidad.aproximado(this.alimento, double cantidad, {double tolerancia = 0.1}) {
    final m = enMedidas(alimento, cantidad, tolerancia: tolerancia);
    _medida = m?.medida;
    _iniciar(m == null ? cantidadLegible(cantidad) : _numero(m.unidades));
  }

  final Alimento alimento;
  late final TextEditingController texto;

  /// En qué comida del día va. null: entre comidas.
  TipoComida? get comida => _comida;
  TipoComida? _comida;
  set comida(TipoComida? c) {
    if (c == _comida) return;
    _comida = c;
    notifyListeners();
  }

  Medida? get medida => _medida;
  Medida? _medida;

  void _iniciar(String inicial) => texto = TextEditingController(text: inicial)..addListener(notifyListeners);

  static String _numero(double n) =>
      n.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '').replaceAll('.', paisActual.decimal);

  /// El número escrito; 0 mientras no sea una cantidad.
  double get numero {
    final v = double.tryParse(texto.text.replaceAll(',', '.'));
    return v == null || v <= 0 ? 0 : v;
  }

  /// En g o ml.
  double get cantidad => numero * (_medida?.gramos ?? 1);

  /// "2 medianos (88 g)" o "88 g".
  String get legible =>
      cantidadDeAlimento(alimento, cantidad, medida: _medida?.clave, unidades: _medida == null ? null : numero);

  EntradaAlimento get entrada => EntradaAlimento(
        alimentoId: alimento.id,
        cantidad: cantidad,
        medida: _medida?.clave,
        unidades: _medida == null ? null : numero,
        comida: _comida,
      );

  /// De una medida a otra queda el número (1 chica pasa a 1 grande). Al ir
  /// o venir de g se convierte, a la media unidad más cercana.
  void medirEn(Medida? nueva) {
    if (nueva?.clave == _medida?.clave) return;
    final antes = cantidad;
    final cambiaDePeso = nueva == null || _medida == null;
    _medida = nueva;
    if (cambiaDePeso && antes > 0) {
      final t = nueva == null
          ? cantidadLegible(antes)
          : _numero(((antes / nueva.gramos * 2).round() / 2).clamp(0.5, double.infinity));
      if (t != texto.text) {
        texto.text = t;
        return;
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    texto.dispose();
    super.dispose();
  }
}

String _conMayuscula(String s) => s[0].toUpperCase() + s.substring(1);

/// "Mediano · 44 g", o la unidad de peso.
String _etiqueta(Alimento a, Medida? m) =>
    m == null ? a.unidad : '${_conMayuscula(m.nombre(1, a.genero))} · ${cifraNutriente(m.gramos)} ${a.unidad}';

/// El campo del número, con el nombre de la medida como título.
class CampoCantidad extends StatelessWidget {
  const CampoCantidad({super.key, required this.control, this.autofocus = false, this.alEnviar});

  final ControlCantidad control;
  final bool autofocus;
  final VoidCallback? alEnviar;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: control,
        builder: (context, _) => TextField(
          key: const Key('cantidad-alimento'),
          controller: control.texto,
          autofocus: autofocus,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          decoration: InputDecoration(
            labelText: switch (control.medida) {
              null => 'Cantidad'.tr,
              final m => _conMayuscula(m.nombre(control.numero, control.alimento.genero)),
            },
            suffixText: control.medida == null ? control.alimento.unidad : null,
          ),
          onSubmitted: (_) => alEnviar?.call(),
        ),
      );
}

/// Las medidas del alimento en una fila que se desliza, con g o ml al final.
/// No ocupa lugar si el alimento solo se mide por peso.
class FilaMedidas extends StatelessWidget {
  const FilaMedidas({super.key, required this.control, this.margen = EdgeInsets.zero});

  final ControlCantidad control;
  final EdgeInsets margen;

  @override
  Widget build(BuildContext context) {
    final a = control.alimento;
    if (a.medidas.isEmpty) return const SizedBox.shrink();
    // La habitual primero, para que se vea sin deslizar.
    final medidas = [?a.medidaInicial, ...a.medidas.where((m) => m.clave != a.medidaInicial?.clave)];
    return ListenableBuilder(
      listenable: control,
      builder: (context, _) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: margen,
        child: Row(
          children: [
            for (final (i, m) in [...medidas, null].indexed)
              Padding(
                padding: EdgeInsetsDirectional.only(start: i == 0 ? 0 : 8),
                child: ChoiceChip(
                  key: Key('medida-${m?.clave ?? a.unidad}'),
                  label: Text(_etiqueta(a, m)),
                  showCheckmark: false,
                  selected: control.medida?.clave == m?.clave,
                  onSelected: (_) => control.medirEn(m),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// En qué comida del día va el alimento: así cuenta como esa comida hecha.
class FilaComidas extends StatelessWidget {
  const FilaComidas({super.key, required this.control, this.margen = EdgeInsets.zero});

  final ControlCantidad control;
  final EdgeInsets margen;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: control,
        builder: (context, _) => ChipsComida(
          elegida: control.comida,
          entreComidas: true,
          margen: margen,
          alElegir: (c) => control.comida = c,
        ),
      );
}

/// Las comidas del día en una fila que se desliza. Con [entreComidas], al
/// final va esa opción (null).
class ChipsComida extends StatelessWidget {
  const ChipsComida({
    super.key,
    required this.elegida,
    required this.alElegir,
    this.entreComidas = false,
    this.margen = EdgeInsets.zero,
  });

  final TipoComida? elegida;
  final ValueChanged<TipoComida?> alElegir;
  final bool entreComidas;
  final EdgeInsets margen;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: margen,
        child: Row(
          children: [
            for (final (i, c) in [...comidasPrincipales, if (entreComidas) null].indexed)
              Padding(
                padding: EdgeInsetsDirectional.only(start: i == 0 ? 0 : 8),
                child: ChoiceChip(
                  key: Key('comida-${c?.name ?? 'ninguna'}'),
                  label: Text(c?.etiqueta ?? 'Entre comidas'.tr),
                  showCheckmark: false,
                  selected: elegida == c,
                  onSelected: (_) => alElegir(c),
                ),
              ),
          ],
        ),
      );
}

/// Lo mismo que [FilaMedidas] en un menú, para donde no entra la fila.
class MenuMedidas extends StatelessWidget {
  const MenuMedidas({super.key, required this.control, this.alCambiar});

  final ControlCantidad control;
  final VoidCallback? alCambiar;

  @override
  Widget build(BuildContext context) {
    final a = control.alimento;
    if (a.medidas.isEmpty) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: control,
      builder: (context, _) => MenuAnchor(
        menuChildren: [
          for (final m in [...a.medidas, null])
            MenuItemButton(
              onPressed: () {
                control.medirEn(m);
                alCambiar?.call();
              },
              child: Text(_etiqueta(a, m)),
            ),
        ],
        builder: (context, menu, _) => ActionChip(
          key: Key('medidas-${a.id}'),
          tooltip: 'Cambiar la medida'.tr,
          avatar: const Icon(Icons.arrow_drop_down),
          label: Text(_etiqueta(a, control.medida)),
          onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        ),
      ),
    );
  }
}
