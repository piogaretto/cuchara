import '../l10n/traducir.dart';
enum Motivo {
  noMeGusta('No me gusta'),
  meCaeMal('Me cae mal'),

  /// No lo marcó la persona: sale de sus necesidades (ver
  /// `logic/necesidades.dart`). No se guarda ni se ofrece para elegir.
  necesidad('No va con lo que necesitás');

  const Motivo(this._etiqueta);
  final String _etiqueta;
  String get etiqueta => _etiqueta.tr;

  /// Los que puede elegir la persona.
  static const elegibles = [noMeGusta, meCaeMal];
}

/// Qué hacer con un alimento que la persona no quiere comer.
///
/// - Por defecto la app elige sola, en cada receta, el reemplazo del mismo
///   grupo que mejor encaja (proteína, calorías y, con presupuesto, precio).
/// - Con [reemplazoId] se usa siempre ese otro alimento (elegido a mano).
/// - Con [sinReemplazo] el alimento solo se evita: si en la receta es
///   opcional se saca, y si no, la receta no aparece en "Para vos".
class PreferenciaAlimento {
  const PreferenciaAlimento({required this.motivo, this.reemplazoId, this.sinReemplazo = false});

  final Motivo motivo;
  final String? reemplazoId;
  final bool sinReemplazo;

  /// La app elige el reemplazo.
  bool get automatico => reemplazoId == null && !sinReemplazo;

  factory PreferenciaAlimento.fromJson(Map<String, dynamic> json) => PreferenciaAlimento(
        motivo: Motivo.values.byName(json['motivo'] as String),
        reemplazoId: json['reemplazo'] as String?,
        sinReemplazo: json['sinReemplazo'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'motivo': motivo.name,
        if (reemplazoId != null) 'reemplazo': reemplazoId,
        if (sinReemplazo) 'sinReemplazo': true,
      };
}

/// Alimento id → qué hacer con él.
typedef Preferencias = Map<String, PreferenciaAlimento>;
