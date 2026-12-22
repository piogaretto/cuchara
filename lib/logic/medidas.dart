import '../models/alimento.dart';
import '../models/medida.dart';
import 'texto.dart';

/// "½", "1½", "2", "2,3": cuántas unidades, como se dicen.
String unidadesLegibles(double n) {
  final entero = n.floor();
  final fraccion = switch (((n - entero) * 100).round()) {
    25 => '¼',
    50 => '½',
    75 => '¾',
    _ => null,
  };
  if (fraccion == null) return cantidadLegible(n);
  return entero == 0 ? fraccion : '$entero$fraccion';
}

/// "2 medianos", "1½ tazas".
String unidadesDe(Alimento a, Medida m, double n) => '${unidadesLegibles(n)} ${m.nombre(n, a.genero)}';

/// Cuánto se anotó de un alimento: "2 medianos (88 g)", o "88 g" si se anotó
/// por peso.
String cantidadDeAlimento(Alimento a, double cantidad, {String? medida, double? unidades}) {
  final peso = '${cantidadLegible(cantidad)} ${a.unidad}';
  final m = medida == null ? null : a.medida(medida);
  return m == null || unidades == null ? peso : '${unidadesDe(a, m, unidades)} ($peso)';
}

/// Las que se eligen, pero que nadie supondría al leer una cantidad.
const _soloAMano = {'extra-grande', 'cherry'};

/// Una cantidad en g o ml dicha en medidas, si queda cerca de un número
/// redondo: 100 g de huevo son 2 grandes. null si no se parece a ninguna o
/// si el alimento se mide por peso.
///
/// Prueba primero la medida habitual del alimento y después la más parecida;
/// las otras solo hasta 4, y las cucharadas hasta 6, para no decir
/// "17 cucharadas" de leche.
({Medida medida, double unidades})? enMedidas(Alimento a, double cantidad, {double tolerancia = 0.1}) {
  final habitual = a.medidaInicial;
  if (habitual == null || cantidad <= 0) return null;
  ({Medida medida, double unidades, double error}) probar(Medida m) {
    final n = cantidad / m.gramos;
    final redondo = n < 0.75 ? 0.5 : n.roundToDouble();
    return (medida: m, unidades: redondo, error: (redondo * m.gramos - cantidad).abs() / cantidad);
  }

  final primera = probar(habitual);
  final deACucharadas = habitual.clave.startsWith('cuchara');
  if (primera.error <= tolerancia && (!deACucharadas || primera.unidades <= 6)) return (medida: habitual, unidades: primera.unidades);
  final otras = [
    for (final m in a.medidas)
      if (m.clave != habitual.clave && !_soloAMano.contains(m.clave)) probar(m),
  ].where((p) => p.error <= tolerancia && p.unidades <= 4).toList()
    ..sort((x, y) => x.error.compareTo(y.error));
  return otras.isEmpty ? null : (medida: otras.first.medida, unidades: otras.first.unidades);
}
