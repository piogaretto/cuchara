import '../models/pais.dart';

const _sinTilde = {
  'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n',
  'à': 'a', 'â': 'a', 'ã': 'a', 'ê': 'e', 'ô': 'o', 'õ': 'o', 'ç': 'c',
};

/// Minúsculas y sin tildes, para que "limon" encuentre "Limón".
String normalizar(String texto) {
  final buffer = StringBuffer();
  for (final c in texto.toLowerCase().split('')) {
    buffer.write(_sinTilde[c] ?? c);
  }
  return buffer.toString();
}

/// "a", "a y b", "a, b y c".
String enumerar(List<String> partes) {
  if (partes.isEmpty) return '';
  if (partes.length == 1) return partes.first;
  return '${partes.sublist(0, partes.length - 1).join(', ')} ${paisActual.idioma == 'pt' ? 'e' : 'y'} ${partes.last}';
}

/// Formatea una cantidad sin decimales innecesarios: 40, 2,5.
String cantidadLegible(double v) {
  final r = (v * 10).round() / 10;
  return r == r.roundToDouble()
      ? r.toStringAsFixed(0)
      : r.toStringAsFixed(1).replaceAll('.', paisActual.decimal);
}

/// La cantidad de un nutriente, con más decimales cuanto más chica: 120,
/// 12,5, 0,35.
String cifraNutriente(double v) {
  if (v >= 100) return v.round().toString();
  if (v >= 10) return cantidadLegible(v);
  final r2 = (v * 100).round() / 100;
  return r2.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '').replaceAll('.', paisActual.decimal);
}

/// "Arroz integral (crudo)" → "arroz integral".
String minuscula(String nombre) {
  final limpio = nombre.replaceAll(RegExp(r'\s*\(.*?\)'), '').trim();
  if (limpio.isEmpty) return nombre;
  return limpio[0].toLowerCase() + limpio.substring(1);
}
