import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/analisis_dia.dart';
import '../../logic/nutrientes.dart';
import '../../logic/presupuesto.dart';
import '../../logic/producto.dart';
import '../../logic/texto.dart';
import '../../models/alimento.dart';
import '../../models/dia.dart';
import '../../models/receta.dart' show TipoComida;
import '../../state/alimentos_propios.dart';
import '../../state/entrenamientos.dart';
import '../../state/providers.dart';
import '../tema/colores_nutrientes.dart';
import '../widgets/barra_agregar.dart';
import '../widgets/comunes.dart';
import '../widgets/franja_nutrientes.dart';
import '../widgets/hoja.dart';
import '../widgets/mi_precio.dart';
import '../widgets/selector_cantidad.dart';
import 'cargar_alimento_page.dart';
import 'mi_dia_page.dart';

/// Un alimento antes de sumarlo a un día: macros, precio y todos los
/// nutrientes de la cantidad elegida. "Agregar al día" cierra la página y
/// devuelve la [EntradaAlimento].
class DetalleAlimentoPage extends ConsumerStatefulWidget {
  const DetalleAlimentoPage({super.key, required this.alimento, this.inicial, this.comida});

  final Alimento alimento;

  /// Con qué cantidad arranca. null: la habitual del alimento.
  final EntradaAlimento? inicial;

  /// La comida del día que se propone.
  final TipoComida? comida;

  @override
  ConsumerState<DetalleAlimentoPage> createState() => _DetalleAlimentoPageState();
}

class _DetalleAlimentoPageState extends ConsumerState<DetalleAlimentoPage> {
  late ControlCantidad _control = _nuevoControl(widget.alimento, widget.inicial, widget.comida);

  ControlCantidad _nuevoControl(Alimento a, EntradaAlimento? inicial, TipoComida? comida) =>
      (inicial == null ? ControlCantidad(a) : ControlCantidad.de(a, inicial))
        ..comida = comida
        ..addListener(() => setState(() {}));

  Future<void> _editar(AlimentoPropio propio) async {
    final quedo = await Navigator.of(context).push<Alimento>(
      MaterialPageRoute(builder: (_) => CargarAlimentoPage(propio: propio)),
    );
    if (!mounted) return;
    if (quedo != null) {
      // Puede haber cambiado lo que pesa la porción.
      final viejo = _control;
      setState(() => _control = _nuevoControl(quedo, null, viejo.comida));
      WidgetsBinding.instance.addPostFrameCallback((_) => viejo.dispose());
      return;
    }
    // Se borró: no hay nada más que ver acá.
    if (ref.read(propiosOcultosProvider).contains(widget.alimento.id)) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _control.dispose();
    super.dispose();
  }

  /// En g o ml; 0 mientras lo escrito no es una cantidad.
  double get _cantidad => _control.cantidad;

  void _agregar() {
    if (_cantidad == 0) return;
    Navigator.of(context).pop(_control.entrada);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    // Con el catálogo de ahora: si la persona cambia el precio, se ve acá.
    final a = ref.watch(catalogoProvider).value?.buscar(widget.alimento.id) ?? widget.alimento;
    final propio = (ref.watch(alimentosPropiosProvider).value ?? const <AlimentoPropio>[])
        .where((p) => p.alimento.id == a.id)
        .firstOrNull;
    final perfil = ref.watch(perfilHoyProvider).value ?? ref.watch(perfilProvider).value;
    final conMetas = perfil != null && perfil.tieneDatosCorporales;
    final resultados = analizarDia([Consumo(a, _cantidad)], conMetas ? perfil : null);
    double por(double por100) => por100 * _cantidad / 100;
    final cantidad = _control.legible;

    return Scaffold(
      bottomNavigationBar: BarraAgregar(
        alAgregar: _cantidad == 0 ? null : _agregar,
        arriba: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FilaComidas(control: _control, margen: const EdgeInsets.fromLTRB(20, 8, 20, 0)),
            FilaMedidas(control: _control, margen: const EdgeInsets.fromLTRB(20, 8, 20, 0)),
          ],
        ),
        campo: CampoCantidad(control: _control, alEnviar: _agregar),
      ),
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: Text(a.nombre),
            actions: [
              if (propio != null)
                IconButton(
                  tooltip: 'Corregir los datos'.tr,
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _editar(propio),
                ),
            ],
          ),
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
                if (propio != null && propio.fuente != null) ...[
                  const SizedBox(height: 16),
                  _DatosDelPaquete(propio, alCorregir: () => _editar(propio)),
                ],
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

/// La tabla cada 100 g, como en la etiqueta, y de dónde salió: lo que vino de
/// una base hecha por la gente se tiene que poder comparar con el paquete.
class _DatosDelPaquete extends StatelessWidget {
  const _DatosDelPaquete(this.propio, {required this.alCorregir});

  final AlimentoPropio propio;
  final VoidCallback alCorregir;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final secundario = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    final a = propio.alimento;
    return Card.filled(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Comparalo con el paquete'.tr, style: tema.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Cada 100 ${a.unidad}: ${a.kcalPor100.round()} kcal, ${cantidadLegible(a.proteinaPor100)} g de proteína, ${cantidadLegible(a.carbohidratosPor100)} g de carbohidratos y ${cantidadLegible(a.grasaPor100)} g de grasa.'
                  .tr,
            ),
            const SizedBox(height: 8),
            Text(textoDeFuente(propio)!, style: secundario),
            const SizedBox(height: 4),
            Text('No avisamos de alergias en este producto: mirá los ingredientes en el paquete.'.tr, style: secundario),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(onPressed: alCorregir, child: Text('Corregir los datos'.tr)),
            ),
          ],
        ),
      ),
    );
  }
}
