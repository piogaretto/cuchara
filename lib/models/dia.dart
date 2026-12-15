/// Algo que la persona come en el día: una receta o un alimento suelto.
sealed class EntradaDia {
  const EntradaDia();

  Map<String, dynamic> toJson();

  static EntradaDia fromJson(Map<String, dynamic> json) => switch (json['tipo']) {
        'receta' => EntradaReceta(
            recetaId: json['receta'] as String,
            porciones: (json['porciones'] as num).toDouble(),
            paraVos: json['paraVos'] as bool? ?? true,
          ),
        _ => EntradaAlimento(
            alimentoId: json['alimento'] as String,
            cantidad: (json['cantidad'] as num).toDouble(),
          ),
      };
}

class EntradaReceta extends EntradaDia {
  const EntradaReceta({required this.recetaId, this.porciones = 1, this.paraVos = true});

  final String recetaId;
  final double porciones;

  /// true: la versión adaptada (preferencias y calorías). false: la original.
  final bool paraVos;

  EntradaReceta copyWith({double? porciones, bool? paraVos}) => EntradaReceta(
        recetaId: recetaId,
        porciones: porciones ?? this.porciones,
        paraVos: paraVos ?? this.paraVos,
      );

  @override
  Map<String, dynamic> toJson() =>
      {'tipo': 'receta', 'receta': recetaId, 'porciones': porciones, 'paraVos': paraVos};
}

class EntradaAlimento extends EntradaDia {
  const EntradaAlimento({required this.alimentoId, required this.cantidad});

  final String alimentoId;

  /// En la unidad del alimento (g o ml).
  final double cantidad;

  @override
  Map<String, dynamic> toJson() => {'tipo': 'alimento', 'alimento': alimentoId, 'cantidad': cantidad};
}
