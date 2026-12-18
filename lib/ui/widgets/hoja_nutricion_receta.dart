import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/analisis_dia.dart';
import '../../models/perfil.dart';
import '../pages/mi_dia_page.dart';
import 'hoja.dart';

/// Al tocar las cifras de una receta: qué parte de lo que la persona
/// necesita en el día le da una porción, nutriente por nutriente, con las
/// mismas barras que Mi día.
Future<void> mostrarNutricionReceta(
  BuildContext context, {
  required String titulo,
  required List<Consumo> porcion,
  required Perfil? perfil,
  required bool paraVos,
}) =>
    mostrarHoja<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => HojaNutricionReceta(titulo: titulo, porcion: porcion, perfil: perfil, paraVos: paraVos),
    );

class HojaNutricionReceta extends StatelessWidget {
  const HojaNutricionReceta({
    super.key,
    required this.titulo,
    required this.porcion,
    required this.perfil,
    required this.paraVos,
  });

  final String titulo;

  /// Lo que lleva UNA porción, ya con reemplazos y cantidades ajustadas.
  final List<Consumo> porcion;
  final Perfil? perfil;
  final bool paraVos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    final p = perfil;
    final completo = p != null && p.tieneDatosCorporales;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, control) => CustomScrollView(
        controller: control,
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo, style: tema.textTheme.headlineSmall),
                  const SizedBox(height: 6),
                  Text(
                    completo
                        ? (paraVos
                            ? 'Una porción de tu versión, contra lo que necesitás en todo el día.'.tr
                            : 'Una porción, contra lo que necesitás en todo el día.'.tr)
                        : (p == null
                            ? 'Completá tu perfil con sexo, edad y peso para ver qué parte de lo que necesitás te da esta receta.'.tr
                            : 'Falta tu sexo, edad o peso en el perfil. Con eso calculamos qué parte de lo que necesitás te da esta receta.'.tr),
                    style: secundario,
                  ),
                ],
              ),
            ),
          ),
          if (completo) ...seccionesDeNutrientes(context, analizarDia(porcion, p)),
          const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
        ],
      ),
    );
  }
}
