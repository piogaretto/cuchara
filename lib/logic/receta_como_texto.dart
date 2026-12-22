import '../l10n/traducir.dart';
import 'lista_compras.dart';

/// Una receta como texto, para mandarla por WhatsApp o pegarla en notas.
/// Las cantidades y los totales son para [porciones] porciones.
String recetaComoTexto({
  required String titulo,
  required int porciones,
  required double kcal,
  required double proteina,
  required List<({String nombre, double cantidad, String unidad})> ingredientes,
  required List<String> pasos,
}) {
  final b = StringBuffer('*$titulo*');
  b.write('\n${porciones == 1 ? '1 porción'.tr : '$porciones porciones'.tr}');
  b.write('\n${'Cada una: ${(kcal / porciones).round()} kcal y ${(proteina / porciones).round()} g de proteína'.tr}');
  b.write('\n\n${'Ingredientes'.tr}');
  for (final i in ingredientes) {
    b.write('\n• ${i.nombre}: ${medida(i.cantidad, i.unidad)}');
  }
  if (pasos.isNotEmpty) {
    b.write('\n\n${'Preparación'.tr}');
    for (final (k, p) in pasos.indexed) {
      b.write('\n${k + 1}. $p');
    }
  }
  b.write('\n\n${'Receta de Cuchara'.tr}');
  return b.toString();
}
