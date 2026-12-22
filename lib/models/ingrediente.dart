import 'alimento.dart';

/// Grupos que están en la receta por la proteína.
const gruposProteicos = {'proteina-principal', 'marisco', 'achura', 'proteina-en-polvo', 'harina-proteica'};

/// Un ingrediente de una receta: un [alimento] del catálogo con su cantidad
/// para UNA porción.
///
/// Si [ajustable] es true, el ajustador puede mover la cantidad entre
/// [minimo] y [maximo] para acercar la receta a la meta calórica.
/// Si [opcional] es true, la receta funciona sin él (la miel de arriba,
/// el queso de la tortilla), así que se puede sacar si a alguien no le va.
class Ingrediente {
  const Ingrediente({
    required this.alimento,
    required this.cantidad,
    this.ajustable = false,
    this.opcional = false,
    this.fijo = false,
    double? minimo,
    double? maximo,
    this._origen,
  })  : minimo = minimo ?? cantidad,
        maximo = maximo ?? cantidad;

  final Alimento alimento;

  /// El alimento que la receta trae en este lugar, antes de cualquier
  /// reemplazo. Los pasos lo nombran por su id ("{el pechuga-pollo}") y al
  /// mostrarlos se escribe el que quedó ([alimento]).
  Alimento get origen => _origen ?? alimento;
  final Alimento? _origen;

  /// Si la persona o el presupuesto lo cambiaron por otro del grupo.
  bool get reemplazado => origen.id != alimento.id;

  /// Cantidad base por porción, en [unidad] (g o ml).
  final double cantidad;
  final bool ajustable;
  final bool opcional;

  /// La receta no funciona con otro alimento en este lugar (el gluten que
  /// hace la masa del pan): no se reemplaza ni por gusto ni por precio.
  final bool fijo;
  final double minimo;
  final double maximo;

  String get nombre => alimento.nombre;
  String get unidad => alimento.unidad;
  double get kcalPor100 => alimento.kcalPor100;
  double get proteinaPor100 => alimento.proteinaPor100;
  double get carbohidratosPor100 => alimento.carbohidratosPor100;
  double get grasaPor100 => alimento.grasaPor100;

  /// kcal que aporta una unidad (1 g o 1 ml) de este ingrediente.
  double get kcalPorUnidad => kcalPor100 / 100;

  double kcalPara(double cant) => cant * kcalPorUnidad;
  double get kcal => kcalPara(cantidad);

  /// Pesos que cuesta la cantidad base.
  double get costo => alimento.costoPara(cantidad);

  /// El mismo ingrediente con otro alimento del mismo grupo: se conservan
  /// la cantidad y los márgenes, que son culinarios (una taza es una taza).
  Ingrediente conAlimento(Alimento otro) => Ingrediente(
        alimento: otro,
        cantidad: cantidad,
        ajustable: ajustable,
        opcional: opcional,
        fijo: fijo,
        minimo: minimo,
        maximo: maximo,
        origen: _origenPara(otro),
      );

  /// Cambiar el alimento por el mismo (con otro precio) no es un reemplazo.
  Alimento? _origenPara(Alimento otro) => otro.id == alimento.id ? _origen : origen;

  /// El mismo papel en la receta con otro alimento del grupo. Las proteínas
  /// se cambian por la cantidad que da la misma proteína: 150 g de pollo
  /// pasan a 65 g de soja texturizada seca, que hidratada llena el plato
  /// igual. El resto conserva la cantidad, como [conAlimento].
  Ingrediente equivalenteCon(Alimento otro) {
    if (!gruposProteicos.contains(alimento.grupo) ||
        proteinaPor100 <= 0 ||
        otro.proteinaPor100 <= 0) {
      return conAlimento(otro);
    }
    final f = (proteinaPor100 / otro.proteinaPor100).clamp(1 / 3, 3.0);
    double r(double v) => v * f >= 20 ? (v * f / 5).round() * 5.0 : (v * f).roundToDouble();
    return Ingrediente(
      alimento: otro,
      cantidad: r(cantidad),
      ajustable: ajustable,
      opcional: opcional,
      fijo: fijo,
      minimo: r(minimo),
      maximo: r(maximo),
      origen: _origenPara(otro),
    );
  }

  /// En el JSON las cantidades son de la receta entera, que da [rinde]
  /// porciones; acá se guardan por porción.
  factory Ingrediente.fromJson(Map<String, dynamic> json, Catalogo catalogo, {int rinde = 1}) {
    double? leer(String k) => (json[k] as num?)?.toDouble().let((v) => v / rinde);
    return Ingrediente(
      alimento: catalogo.obtener(json['alimento'] as String),
      cantidad: leer('cantidad')!,
      ajustable: json['ajustable'] as bool? ?? false,
      opcional: json['opcional'] as bool? ?? false,
      fijo: json['fijo'] as bool? ?? false,
      minimo: leer('minimo'),
      maximo: leer('maximo'),
    );
  }

  Map<String, dynamic> toJson({int rinde = 1}) => {
        'alimento': alimento.id,
        'cantidad': cantidad * rinde,
        if (ajustable) 'ajustable': true,
        if (opcional) 'opcional': true,
        if (fijo) 'fijo': true,
        if (ajustable) 'minimo': minimo * rinde,
        if (ajustable) 'maximo': maximo * rinde,
      };
}

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}
