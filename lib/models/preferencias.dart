enum Motivo {
  noMeGusta('No me gusta'),
  meCaeMal('Me cae mal');

  const Motivo(this.etiqueta);
  final String etiqueta;
}

/// Qué hacer con un alimento que la persona no quiere comer.
///
/// Sin [reemplazoId] el alimento se evita: si en la receta es opcional se
/// saca, y si no, la receta no aparece en "Para vos".
/// Con [reemplazoId] se usa ese otro alimento (siempre del mismo grupo).
class PreferenciaAlimento {
  const PreferenciaAlimento({required this.motivo, this.reemplazoId});

  final Motivo motivo;
  final String? reemplazoId;

  factory PreferenciaAlimento.fromJson(Map<String, dynamic> json) => PreferenciaAlimento(
        motivo: Motivo.values.byName(json['motivo'] as String),
        reemplazoId: json['reemplazo'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'motivo': motivo.name,
        if (reemplazoId != null) 'reemplazo': reemplazoId,
      };
}

/// Alimento id → qué hacer con él.
typedef Preferencias = Map<String, PreferenciaAlimento>;
