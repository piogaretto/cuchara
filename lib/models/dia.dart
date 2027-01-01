import 'receta.dart' show TipoComida;

/// Algo que la persona come en el día: una receta o un alimento suelto.
sealed class EntradaDia {
  const EntradaDia({this.comida, this.kcal});

  /// En qué comida del día va, dicho por la persona. En un alimento, null es
  /// entre comidas (o anotado antes de que se pudiera decir). En una receta,
  /// null es la comida de la receta.
  final TipoComida? comida;

  /// Las kcal que sumó al anotarla en el diario. Quedan fijas: las recetas de
  /// días pasados se vuelven a armar con los gustos y el presupuesto de
  /// ahora, y el gasto real (logic/gasto_real.dart) necesita lo que se comió.
  /// null: sin comer todavía, o anotada antes de la 1.20.
  final double? kcal;

  /// La misma, con sus kcal.
  EntradaDia conKcal(double? kcal);

  static TipoComida? _comidaDe(Map<String, dynamic> json) =>
      TipoComida.values.where((t) => t.name == json['comida']).firstOrNull;

  Map<String, dynamic> toJson();

  static EntradaDia fromJson(Map<String, dynamic> json) => switch (json['tipo']) {
        'receta' => EntradaReceta(
            recetaId: json['receta'] as String,
            porciones: (json['porciones'] as num).toDouble(),
            paraVos: json['paraVos'] as bool? ?? true,
            metaKcal: (json['metaKcal'] as num?)?.toDouble(),
            metaProteina: (json['metaProteina'] as num?)?.toDouble(),
            comida: _comidaDe(json),
            kcal: (json['kcal'] as num?)?.toDouble(),
          ),
        _ => EntradaAlimento(
            alimentoId: json['alimento'] as String,
            cantidad: (json['cantidad'] as num).toDouble(),
            medida: json['medida'] as String?,
            unidades: (json['unidades'] as num?)?.toDouble(),
            comida: _comidaDe(json),
            kcal: (json['kcal'] as num?)?.toDouble(),
          ),
      };
}

class EntradaReceta extends EntradaDia {
  const EntradaReceta({
    required this.recetaId,
    this.porciones = 1,
    this.paraVos = true,
    this.metaKcal,
    this.metaProteina,
    super.comida,
    super.kcal,
  });

  final String recetaId;
  final double porciones;

  /// true: la versión adaptada (preferencias y calorías). false: la original.
  final bool paraVos;

  /// Las metas (kcal y gramos de proteína) a las que estaba ajustada cuando
  /// se anotó en el diario. Lo que ya se comió no cambia si después la meta
  /// del día sube (un entrenamiento) o se toca el perfil. null: se ajusta a
  /// la meta de ahora (lo guardado sin comer, o lo anotado antes de esto).
  final double? metaKcal;
  final double? metaProteina;

  EntradaReceta copyWith({double? porciones, bool? paraVos}) => EntradaReceta(
        recetaId: recetaId,
        porciones: porciones ?? this.porciones,
        paraVos: paraVos ?? this.paraVos,
        metaKcal: metaKcal,
        metaProteina: metaProteina,
        comida: comida,
        // Más o menos porciones de lo mismo. La otra versión se vuelve a contar.
        kcal: kcal == null || this.porciones == 0 || (paraVos != null && paraVos != this.paraVos)
            ? null
            : kcal! * (porciones ?? this.porciones) / this.porciones,
      );

  @override
  EntradaReceta conKcal(double? kcal) => EntradaReceta(
        recetaId: recetaId,
        porciones: porciones,
        paraVos: paraVos,
        metaKcal: metaKcal,
        metaProteina: metaProteina,
        comida: comida,
        kcal: kcal,
      );

  /// La misma, en otra comida del día.
  EntradaReceta conComida(TipoComida? c) => EntradaReceta(
        recetaId: recetaId,
        porciones: porciones,
        paraVos: paraVos,
        metaKcal: metaKcal,
        metaProteina: metaProteina,
        comida: c,
        kcal: kcal,
      );

  /// La misma entrada con las metas fijas.
  EntradaReceta conMetas(double kcal, double? proteina) => EntradaReceta(
        recetaId: recetaId,
        porciones: porciones,
        paraVos: paraVos,
        metaKcal: kcal,
        metaProteina: proteina,
        comida: comida,
      );

  @override
  Map<String, dynamic> toJson() => {
        'tipo': 'receta',
        'receta': recetaId,
        'porciones': porciones,
        'paraVos': paraVos,
        if (metaKcal != null) 'metaKcal': metaKcal,
        if (metaProteina != null) 'metaProteina': metaProteina,
        if (comida != null) 'comida': comida!.name,
        if (kcal != null) 'kcal': kcal,
      };
}

class EntradaAlimento extends EntradaDia {
  const EntradaAlimento({required this.alimentoId, required this.cantidad, this.medida, this.unidades, super.comida, super.kcal});

  final String alimentoId;

  /// En la unidad del alimento (g o ml).
  final double cantidad;

  /// Cómo lo dijo la persona, si no fue por peso: 2 ([unidades]) de "mediano"
  /// ([medida]). Es solo para mostrarlo; las cuentas usan [cantidad].
  final String? medida;
  final double? unidades;

  EntradaAlimento conComida(TipoComida? c) =>
      EntradaAlimento(alimentoId: alimentoId, cantidad: cantidad, medida: medida, unidades: unidades, comida: c, kcal: kcal);

  @override
  EntradaAlimento conKcal(double? kcal) => EntradaAlimento(
      alimentoId: alimentoId, cantidad: cantidad, medida: medida, unidades: unidades, comida: comida, kcal: kcal);

  @override
  Map<String, dynamic> toJson() => {
        'tipo': 'alimento',
        'alimento': alimentoId,
        'cantidad': cantidad,
        if (medida != null) 'medida': medida,
        if (unidades != null) 'unidades': unidades,
        if (comida != null) 'comida': comida!.name,
        if (kcal != null) 'kcal': kcal,
      };
}
