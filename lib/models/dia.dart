import 'receta.dart' show TipoComida;

/// Algo que la persona come en el día: una receta o un alimento suelto.
sealed class EntradaDia {
  const EntradaDia({this.comida});

  /// En qué comida del día va, dicho por la persona. En un alimento, null es
  /// entre comidas (o anotado antes de que se pudiera decir). En una receta,
  /// null es la comida de la receta.
  final TipoComida? comida;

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
            enCasa: (json['enCasa'] as Map<String, dynamic>?)?.cast<String, String>(),
          ),
        _ => EntradaAlimento(
            alimentoId: json['alimento'] as String,
            cantidad: (json['cantidad'] as num).toDouble(),
            medida: json['medida'] as String?,
            unidades: (json['unidades'] as num?)?.toDouble(),
            comida: _comidaDe(json),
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
    this.enCasa,
    super.comida,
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

  /// Si se eligió en "Con lo que tengo": lo que se usa de lo que hay en casa
  /// en lugar de lo de la receta (id original → id del que entra). Vacío si
  /// va con lo suyo. null: no se eligió ahí.
  final Map<String, String>? enCasa;

  EntradaReceta copyWith({double? porciones, bool? paraVos}) => EntradaReceta(
        recetaId: recetaId,
        porciones: porciones ?? this.porciones,
        paraVos: paraVos ?? this.paraVos,
        metaKcal: metaKcal,
        metaProteina: metaProteina,
        enCasa: enCasa,
        comida: comida,
      );

  /// La misma, en otra comida del día.
  EntradaReceta conComida(TipoComida? c) => EntradaReceta(
        recetaId: recetaId,
        porciones: porciones,
        paraVos: paraVos,
        metaKcal: metaKcal,
        metaProteina: metaProteina,
        enCasa: enCasa,
        comida: c,
      );

  /// La misma entrada con las metas fijas.
  EntradaReceta conMetas(double kcal, double? proteina) => EntradaReceta(
        recetaId: recetaId,
        porciones: porciones,
        paraVos: paraVos,
        metaKcal: kcal,
        metaProteina: proteina,
        enCasa: enCasa,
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
        if (enCasa != null) 'enCasa': enCasa,
        if (comida != null) 'comida': comida!.name,
      };
}

class EntradaAlimento extends EntradaDia {
  const EntradaAlimento({required this.alimentoId, required this.cantidad, this.medida, this.unidades, super.comida});

  final String alimentoId;

  /// En la unidad del alimento (g o ml).
  final double cantidad;

  /// Cómo lo dijo la persona, si no fue por peso: 2 ([unidades]) de "mediano"
  /// ([medida]). Es solo para mostrarlo; las cuentas usan [cantidad].
  final String? medida;
  final double? unidades;

  EntradaAlimento conComida(TipoComida? c) =>
      EntradaAlimento(alimentoId: alimentoId, cantidad: cantidad, medida: medida, unidades: unidades, comida: c);

  @override
  Map<String, dynamic> toJson() => {
        'tipo': 'alimento',
        'alimento': alimentoId,
        'cantidad': cantidad,
        if (medida != null) 'medida': medida,
        if (unidades != null) 'unidades': unidades,
        if (comida != null) 'comida': comida!.name,
      };
}
