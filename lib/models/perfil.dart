enum Objetivo {
  bajar('Bajar de peso', 0.80),
  mantener('Mantener', 1.00),
  subir('Subir de peso', 1.12);

  const Objetivo(this.etiqueta, this.factor);
  final String etiqueta;

  /// Multiplicador sobre el gasto total del día.
  final double factor;
}

class Perfil {
  const Perfil({
    required this.gastoBase,
    this.gastoExtra = 0,
    this.objetivo = Objetivo.mantener,
  });

  /// Lo que la persona gasta en un día normal (metabolismo + vida diaria), en kcal.
  final double gastoBase;

  /// Gasto adicional (entrenamiento, deporte), en kcal por día.
  final double gastoExtra;
  final Objetivo objetivo;

  Perfil copyWith({double? gastoBase, double? gastoExtra, Objetivo? objetivo}) =>
      Perfil(
        gastoBase: gastoBase ?? this.gastoBase,
        gastoExtra: gastoExtra ?? this.gastoExtra,
        objetivo: objetivo ?? this.objetivo,
      );

  factory Perfil.fromJson(Map<String, dynamic> json) => Perfil(
        gastoBase: (json['gastoBase'] as num).toDouble(),
        gastoExtra: (json['gastoExtra'] as num?)?.toDouble() ?? 0,
        objetivo: Objetivo.values.byName(json['objetivo'] as String? ?? 'mantener'),
      );

  Map<String, dynamic> toJson() => {
        'gastoBase': gastoBase,
        'gastoExtra': gastoExtra,
        'objetivo': objetivo.name,
      };
}
