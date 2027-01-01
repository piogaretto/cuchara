import '../l10n/traducir.dart';
import '../state/alimentos_propios.dart';
import 'texto.dart';

/// Lo que se sabe de un producto por su código de barras. Los nutrientes van
/// cada 100 g o ml y con las claves del catálogo; puede faltar cualquiera.
class Producto {
  const Producto({
    required this.codigo,
    this.nombre = '',
    this.unidad = 'g',
    this.nutrientes = const {},
    this.porcion,
    this.alcohol = 0,
  });

  final String codigo;
  final String nombre;
  final String unidad;
  final Map<String, double> nutrientes;

  /// Lo que pesa una porción, si el paquete lo dice.
  final double? porcion;

  /// Graduación, en %: también suma calorías.
  final double alcohol;

  /// Si está todo lo que hace falta para anotarlo.
  bool get completo => nombre.isNotEmpty && _macros.every(nutrientes.containsKey);

  /// Si los números no pueden estar bien: hay que compararlos con el paquete.
  bool get dudoso {
    if (!completo) return false;
    final [kcal, p, c, g] = [for (final k in _macros) nutrientes[k]!];
    return kcal > 909 ||
        nutrientes.entries.any((e) => e.value < 0 || (e.key != 'energia' && e.value > (e.key == 'sodio' ? 40000 : 100))) ||
        p + c + g > 105 ||
        kcalQueDarian(kcal, p, c, g, alcohol: alcohol) != null;
  }

  AlimentoPropio comoAlimento(String id) => AlimentoPropio.nuevo(
        id: id,
        nombre: nombre,
        unidad: unidad,
        kcal: nutrientes['energia']!,
        proteina: nutrientes['proteina']!,
        carbohidratos: nutrientes['carbohidratos']!,
        grasa: nutrientes['grasa']!,
        fibra: nutrientes['fibra'],
        azucares: nutrientes['azucares'],
        saturadas: nutrientes['saturadas'],
        sodio: nutrientes['sodio'],
        porcion: porcion,
        codigo: codigo,
        fuente: FuenteAlimento.openFoodFacts,
      );

  static const _macros = ['energia', 'proteina', 'carbohidratos', 'grasa'];

  /// Lee el `product` que devuelve Open Food Facts (API 3.4).
  factory Producto.deOpenFoodFacts(String codigo, Map<String, dynamic> j, {String idioma = 'es'}) {
    final n = j['nutriments'] is Map<String, dynamic> ? j['nutriments'] as Map<String, dynamic> : const <String, dynamic>{};
    double? por100(String clave) => _numero(n['${clave}_100g']);
    // La energía sin apellido siempre viene en kJ.
    final kj = por100('energy-kj') ?? por100('energy');
    final sodio = por100('sodium') ?? (por100('salt') == null ? null : por100('salt')! / 2.5);
    final porcion = _numero(j['serving_quantity']);
    return Producto(
      codigo: codigo,
      nombre: _nombre(j, idioma),
      unidad: _esLiquido(j) ? 'ml' : 'g',
      porcion: porcion == null || porcion <= 0 || porcion > 1000 ? null : porcion,
      alcohol: por100('alcohol') ?? 0,
      nutrientes: {
        'energia': ?(por100('energy-kcal') ?? (kj == null ? null : kj / 4.184)),
        'proteina': ?por100('proteins'),
        'carbohidratos': ?por100('carbohydrates'),
        'grasa': ?por100('fat'),
        'fibra': ?por100('fiber'),
        'azucares': ?por100('sugars'),
        'saturadas': ?por100('saturated-fat'),
        // Allá en gramos, acá en miligramos.
        if (sodio != null) 'sodio': sodio * 1000,
      },
    );
  }

  static bool _esLiquido(Map<String, dynamic> j) {
    final unidades = [j['product_quantity_unit'], j['serving_quantity_unit']].whereType<String>();
    if (unidades.isNotEmpty) return unidades.first.toLowerCase() == 'ml';
    return RegExp(r'\d\s*(ml|cc|cl|l|lt|lts|litros?)\b', caseSensitive: false)
        .hasMatch('${j['quantity'] ?? ''} ${j['serving_size'] ?? ''}');
  }

  static String _nombre(Map<String, dynamic> j, String idioma) {
    String texto(String clave) => (j[clave] is String ? j[clave] as String : '')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    var nombre = [texto('product_name_$idioma'), texto('product_name')].firstWhere((t) => t.isNotEmpty, orElse: () => '');
    if (nombre.isEmpty) return '';
    if (nombre.length > 4 && nombre == nombre.toUpperCase()) nombre = nombre.toLowerCase();
    nombre = nombre[0].toUpperCase() + nombre.substring(1);
    // Con la marca se distinguen dos yogures naturales.
    final marca = texto('brands').split(',').first.trim();
    final conMarca = marca.isEmpty || normalizar(nombre).contains(normalizar(marca)) ? nombre : '$nombre $marca';
    final elegido = conMarca.length <= largoMaximo ? conMarca : nombre;
    return elegido.length <= largoMaximo ? elegido : elegido.substring(0, largoMaximo).trim();
  }

  /// El largo del nombre de un alimento propio.
  static const largoMaximo = 60;
}

double? _numero(Object? v) {
  final n = switch (v) { num() => v.toDouble(), String() => double.tryParse(v), _ => null };
  return n == null || !n.isFinite ? null : n;
}

/// Las kcal que darían los macros (todo cada 100 g), si están muy lejos de
/// [kcal]; null si cierran. Casi siempre es un número mal copiado, o los kJ
/// en lugar de las kcal.
double? kcalQueDarian(double kcal, double proteina, double carbohidratos, double grasa, {double alcohol = 0}) {
  // Cada grado de alcohol son 0,8 g, a 7 kcal el gramo.
  final cuenta = 4 * proteina + 4 * carbohidratos + 9 * grasa + 5.6 * alcohol;
  final lejos = (cuenta - kcal).abs();
  return lejos > 20 && lejos > 0.25 * kcal ? cuenta : null;
}

/// Un código como lo guarda Open Food Facts, para que el mismo paquete dé
/// siempre lo mismo: 13 cifras, u 8 los cortos. null si no es un código de
/// producto o la última cifra, que controla a las demás, no da.
String? leerCodigo(String texto) {
  final cifras = texto.replaceAll(RegExp(r'[\s-]'), '');
  if (!RegExp(r'^(\d{8}|\d{12,13})$').hasMatch(cifras)) return null;
  final codigo = cifras.length == 8 ? cifras : cifras.padLeft(13, '0');
  var suma = 0;
  for (var i = 0; i < codigo.length - 1; i++) {
    // De derecha a izquierda, sin contar la última: 3, 1, 3, 1…
    suma += int.parse(codigo[i]) * ((codigo.length - i).isEven ? 3 : 1);
  }
  return (10 - suma % 10) % 10 == int.parse(codigo[codigo.length - 1]) ? codigo : null;
}

/// Los que imprime el súper al pesar o fraccionar (quesos, carnes, fiambres):
/// llevan el peso o el precio, así que cambian en cada paquete y no sirven
/// para reconocerlo.
bool esDeBalanza(String codigo) => codigo.length == 13 && (codigo.startsWith('2') || codigo.startsWith('02'));

/// De dónde salieron los datos, para decirlo en la ficha. null si los copió
/// la persona.
String? textoDeFuente(AlimentoPropio a) => switch (a.fuente) {
      null => null,
      FuenteAlimento.openFoodFacts =>
        'Datos de Open Food Facts (openfoodfacts.org, licencia ODbL), una base libre que carga la gente y puede tener errores.'.tr,
      FuenteAlimento.openFoodFactsRevisado =>
        'Datos de Open Food Facts (openfoodfacts.org, licencia ODbL), revisados por vos.'.tr,
    };
