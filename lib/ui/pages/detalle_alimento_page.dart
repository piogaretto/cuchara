import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/analisis_dia.dart';
import '../../logic/nutrientes.dart';
import '../../logic/presupuesto.dart';
import '../../logic/texto.dart';
import '../../models/alimento.dart';
import '../../models/dia.dart';
import '../../state/entrenamientos.dart';
import '../../state/providers.dart';
import '../tema/colores_nutrientes.dart';
import '../widgets/barra_agregar.dart';
import '../widgets/comunes.dart';
import '../widgets/franja_nutrientes.dart';
import '../widgets/hoja.dart';
import '../widgets/mi_precio.dart';
import 'mi_dia_page.dart';

/// Un alimento antes de sumarlo a un día: macros, precio y todos los
/// nutrientes de la cantidad elegida. "Agregar al día" cierra la página y
/// devuelve la [EntradaAlimento].
class DetalleAlimentoPage extends ConsumerStatefulWidget {
  const DetalleAlimentoPage({super.key, required this.alimento, this.cantidad = 100});

  final Alimento alimento;

  /// Con la que arranca, en la unidad del alimento.
  final double cantidad;

  @override
  ConsumerState<DetalleAlimentoPage> createState() => _DetalleAlimentoPageState();
}

class _DetalleAlimentoPageState extends ConsumerState<DetalleAlimentoPage> {
  late final _control = TextEditingController(text: cantidadLegible(widget.cantidad));

  @override
  void dispose() {
    _control.dispose();
    super.dispose();
  }

  /// 0 mientras lo escrito no es una cantidad.
  double get _cantidad {
    final v = double.tryParse(_control.text.replaceAll(',', '.'));
    return v == null || v <= 0 ? 0 : v;
  }

  void _agregar() {
    if (_cantidad == 0) return;
    Navigator.of(context).pop(EntradaAlimento(alimentoId: widget.alimento.id, cantidad: _cantidad));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    // Con el catálogo de ahora: si la persona cambia el precio, se ve acá.
    final a = ref.watch(catalogoProvider).value?.buscar(widget.alimento.id) ?? widget.alimento;
    final perfil = ref.watch(perfilHoyProvider).value ?? ref.watch(perfilProvider).value;
    final conMetas = perfil != null && perfil.tieneDatosCorporales;
    final resultados = analizarDia([Consumo(a, _cantidad)], conMetas ? perfil : null);
    double por(double por100) => por100 * _cantidad / 100;
    final cantidad = '${cantidadLegible(_cantidad)} ${a.unidad}';

    return Scaffold(
      bottomNavigationBar: BarraAgregar(
        alAgregar: _cantidad == 0 ? null : _agregar,
        campo: TextField(
          key: const Key('cantidad-alimento'),
          controller: _control,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          decoration: InputDecoration(labelText: 'Cantidad'.tr, suffixText: a.unidad),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _agregar(),
        ),
      ),
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: Text(a.nombre)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
            sliver: SliverList.list(
              children: [
                PrecioDelAlimento(alimentoId: a.id),
                const SizedBox(height: 12),
                FranjaNutrientes(
                  animar: !MediaQuery.disableAnimationsOf(context),
                  valores: [
                    ('kcal', por(a.kcalPor100), ''),
                    ('proteína'.tr, por(a.proteinaPor100), ' g'),
                    ('carbohidratos'.tr, por(a.carbohidratosPor100), ' g'),
                    ('grasa'.tr, por(a.grasaPor100), ' g'),
                    ('fibra'.tr, por(a.nutrientes['fibra'] ?? 0), ' g'),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  a.precioPorKg == null
                      ? 'En $cantidad.'.tr
                      : 'En $cantidad, unos ${pesosDetalle(a.costoPara(_cantidad))} en el súper.'.tr,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 28),
                Text(
                  conMetas ? 'Cuánto de tu día cubre'.tr : 'Todos los nutrientes'.tr,
                  style: tema.textTheme.titleLarge,
                ),
                if (!conMetas) ...[
                  const SizedBox(height: 4),
                  Text(
                    perfil == null
                        ? 'Completá tu perfil con sexo, edad y peso para ver qué parte de cada nutriente cubrís.'.tr
                        : 'Falta tu sexo, edad o peso en el perfil. Con eso calculamos lo que necesitás de cada nutriente.'
                            .tr,
                    style: secundario,
                  ),
                ],
              ],
            ),
          ),
          if (conMetas)
            ...seccionesDeNutrientes(context, resultados)
          else
            for (final seccion in Seccion.values) ...[
              SliverToBoxAdapter(
                child: EncabezadoSeccion(seccion.etiqueta, color: colorDeSeccion(seccion, tema.brightness)),
              ),
              SliverList.list(
                children: [
                  for (final r in resultados.where((r) => r.nutriente.seccion == seccion)) BarraNutriente(r),
                ],
              ),
            ],
          const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
          const FinSeguro(),
        ],
      ),
    );
  }
}
