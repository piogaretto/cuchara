/// Un ingrediente de una receta, con su cantidad para UNA porción.
///
/// Los valores nutricionales se cargan cada 100 g (o 100 ml).
/// Si [ajustable] es true, el ajustador puede mover la cantidad entre
/// [minimo] y [maximo] para acercar la receta a la meta calórica.
class Ingrediente {
  const Ingrediente({
    required this.nombre,
    required this.cantidad,
    required this.unidad,
    required this.kcalPor100,
    this.proteinaPor100 = 0,
    this.carbohidratosPor100 = 0,
    this.grasaPor100 = 0,
    this.ajustable = false,
    double? minimo,
    double? maximo,
  })  : minimo = minimo ?? cantidad,
        maximo = maximo ?? cantidad;

  final String nombre;

  /// Cantidad base por porción, en [unidad] (g o ml).
  final double cantidad;
  final String unidad;

  final double kcalPor100;
  final double proteinaPor100;
  final double carbohidratosPor100;
  final double grasaPor100;

  final bool ajustable;
  final double minimo;
  final double maximo;

  /// kcal que aporta una unidad (1 g o 1 ml) de este ingrediente.
  double get kcalPorUnidad => kcalPor100 / 100;

  double kcalPara(double cant) => cant * kcalPorUnidad;
  double get kcal => kcalPara(cantidad);

  factory Ingrediente.fromJson(Map<String, dynamic> json) {
    final cantidad = (json['cantidad'] as num).toDouble();
    return Ingrediente(
      nombre: json['nombre'] as String,
      cantidad: cantidad,
      unidad: json['unidad'] as String? ?? 'g',
      kcalPor100: (json['kcalPor100'] as num).toDouble(),
      proteinaPor100: (json['proteinaPor100'] as num?)?.toDouble() ?? 0,
      carbohidratosPor100:
          (json['carbohidratosPor100'] as num?)?.toDouble() ?? 0,
      grasaPor100: (json['grasaPor100'] as num?)?.toDouble() ?? 0,
      ajustable: json['ajustable'] as bool? ?? false,
      minimo: (json['minimo'] as num?)?.toDouble(),
      maximo: (json['maximo'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'nombre': nombre,
        'cantidad': cantidad,
        'unidad': unidad,
        'kcalPor100': kcalPor100,
        'proteinaPor100': proteinaPor100,
        'carbohidratosPor100': carbohidratosPor100,
        'grasaPor100': grasaPor100,
        'ajustable': ajustable,
        'minimo': minimo,
        'maximo': maximo,
      };
}
