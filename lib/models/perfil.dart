enum Objetivo {
  bajar('Bajar de peso', 0.80),
  mantener('Mantener', 1.00),
  subir('Subir de peso', 1.12);

  const Objetivo(this.etiqueta, this.factor);
  final String etiqueta;

  /// Multiplicador sobre el gasto total del día.
  final double factor;
}

/// Sexo biológico: las tablas de requerimientos (DRI) cambian según él.
enum Sexo {
  mujer('Mujer'),
  hombre('Hombre');

  const Sexo(this.etiqueta);
  final String etiqueta;
}

class Perfil {
  const Perfil({
    required this.gastoBase,
    this.gastoExtra = 0,
    this.objetivo = Objetivo.mantener,
    this.sexo,
    this.edad,
    this.pesoKg,
    this.alturaCm,
    this.presupuestoMensual,
  });

  /// Lo que la persona gasta en un día normal (metabolismo + vida diaria), en kcal.
  final double gastoBase;

  /// Gasto adicional (entrenamiento, deporte), en kcal por día.
  final double gastoExtra;
  final Objetivo objetivo;

  // Datos del cuerpo: opcionales para las recetas, necesarios para "Mi día".
  final Sexo? sexo;
  final int? edad;
  final double? pesoKg;
  final double? alturaCm;

  /// Lo que la persona quiere gastar en comida por mes, en pesos uruguayos,
  /// solo para ella. null: sin límite, las recetas quedan como son.
  final double? presupuestoMensual;

  /// El mismo perfil con otro presupuesto (null: sin límite).
  Perfil conPresupuesto(double? mensual) => Perfil(
        gastoBase: gastoBase,
        gastoExtra: gastoExtra,
        objetivo: objetivo,
        sexo: sexo,
        edad: edad,
        pesoKg: pesoKg,
        alturaCm: alturaCm,
        presupuestoMensual: mensual,
      );

  /// Alcanza para calcular requerimientos de nutrientes.
  bool get tieneDatosCorporales => sexo != null && edad != null && pesoKg != null;

  /// Gasto en reposo estimado con Mifflin-St Jeor, si hay datos.
  double? get metabolismoBasal {
    if (sexo == null || edad == null || pesoKg == null || alturaCm == null) return null;
    final base = 10 * pesoKg! + 6.25 * alturaCm! - 5 * edad!;
    return sexo == Sexo.hombre ? base + 5 : base - 161;
  }

  factory Perfil.fromJson(Map<String, dynamic> json) => Perfil(
        gastoBase: (json['gastoBase'] as num).toDouble(),
        gastoExtra: (json['gastoExtra'] as num?)?.toDouble() ?? 0,
        objetivo: Objetivo.values.byName(json['objetivo'] as String? ?? 'mantener'),
        sexo: json['sexo'] == null ? null : Sexo.values.byName(json['sexo'] as String),
        edad: json['edad'] as int?,
        pesoKg: (json['pesoKg'] as num?)?.toDouble(),
        alturaCm: (json['alturaCm'] as num?)?.toDouble(),
        presupuestoMensual: (json['presupuestoMensual'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'gastoBase': gastoBase,
        'gastoExtra': gastoExtra,
        'objetivo': objetivo.name,
        if (sexo != null) 'sexo': sexo!.name,
        if (edad != null) 'edad': edad,
        if (pesoKg != null) 'pesoKg': pesoKg,
        if (alturaCm != null) 'alturaCm': alturaCm,
        if (presupuestoMensual != null) 'presupuestoMensual': presupuestoMensual,
      };
}
