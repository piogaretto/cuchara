import '../models/perfil.dart';
import 'calculo_calorico.dart';
import 'macros.dart';
import '../l10n/traducir.dart';

enum Seccion {
  general('General'),
  grasas('Grasas'),
  vitaminas('Vitaminas'),
  minerales('Minerales'),
  aminoacidos('Aminoácidos esenciales');

  const Seccion(this._etiqueta);
  final String _etiqueta;
  String get etiqueta => _etiqueta.tr;
}

/// Cómo leer el porcentaje de un nutriente.
enum TipoMeta {
  /// Hay que llegar: RDA o AI.
  alcanzar,

  /// Conviene no pasarse (sodio, grasas saturadas).
  limitar,

  /// No hay un valor de referencia: solo se muestra cuánto hay.
  informativo,
}

class Meta {
  const Meta(this.tipo, {this.valor, this.maximo});

  final TipoMeta tipo;

  /// Lo recomendado (o el límite, si [tipo] es [TipoMeta.limitar]).
  final double? valor;

  /// Ingesta máxima tolerable (UL), si existe: pasarla puede hacer mal.
  final double? maximo;

  static const sinReferencia = Meta(TipoMeta.informativo);
}

class Nutriente {
  const Nutriente(this.clave, this._nombre, this.unidad, this.seccion, this._meta, {this.suma});

  /// Clave en `alimentos.json`. Si [suma] está, el valor es la suma de esas claves.
  final String clave;
  final String _nombre;
  String get nombre => _nombre.tr;

  /// g, mg, µg o kcal. Los datos del catálogo vienen en esta misma unidad.
  final String unidad;
  final Seccion seccion;
  final List<String>? suma;
  final Meta Function(Perfil p, Sexo s, int edad, double peso) _meta;

  List<String> get claves => suma ?? [clave];

  Meta meta(Perfil p) => _meta(p, p.sexo!, p.edad!, p.pesoKg!);
}

// Tramos de edad de las tablas DRI: 14-18, 19-30, 31-50, 51-70, 71+.
int _tramo(int edad) => edad <= 18 ? 0 : edad <= 30 ? 1 : edad <= 50 ? 2 : edad <= 70 ? 3 : 4;

/// Elige el valor por sexo y tramo de edad. Cada lista tiene 5 valores.
double _dri(Sexo s, int edad, List<double> mujer, List<double> hombre) =>
    (s == Sexo.mujer ? mujer : hombre)[_tramo(edad)];

double _max(double a, double b) => a > b ? a : b;

/// Los aminoácidos esenciales acompañan a la proteína: sus RDA están
/// pensadas para 0,8 g/kg, así que suben en la misma proporción.
double _escalaAa(Perfil p) => _max(1, p.proteinaGPorKg / 0.8);

Meta _alcanzar(double v, [double? ul]) => Meta(TipoMeta.alcanzar, valor: v, maximo: ul);

/// Fuente: Ingestas Dietéticas de Referencia (DRI) de las Academias Nacionales
/// de EE. UU. (NASEM/IOM), adultos y adolescentes de 14 años en adelante, sin
/// embarazo ni lactancia. Aminoácidos: RDA en mg por kg de peso.
final List<Nutriente> nutrientes = [
  // General
  Nutriente('energia', 'Energía', 'kcal', Seccion.general, (p, s, e, w) => _alcanzar(metaDiaria(p))),
  Nutriente('proteina', 'Proteína', 'g', Seccion.general, (p, s, e, w) => _alcanzar(macrosDe(p).proteina)),
  Nutriente('carbohidratos', 'Carbohidratos', 'g', Seccion.general, (p, s, e, w) => _alcanzar(macrosDe(p).carbohidratos)),
  Nutriente('fibra', 'Fibra', 'g', Seccion.general,
      (p, s, e, w) => _alcanzar(_max(_dri(s, e, [26, 25, 25, 21, 21], [38, 38, 38, 30, 30]), metaDiaria(p) * 14 / 1000))),
  Nutriente('azucares', 'Azúcares', 'g', Seccion.general, (p, s, e, w) => Meta.sinReferencia),
  // Grasas
  Nutriente('grasa', 'Grasas totales', 'g', Seccion.grasas, (p, s, e, w) => _alcanzar(macrosDe(p).grasa)),
  Nutriente('saturadas', 'Saturadas', 'g', Seccion.grasas,
      (p, s, e, w) => Meta(TipoMeta.limitar, valor: metaDiaria(p) * 0.10 / 9)),
  Nutriente('monoinsaturadas', 'Monoinsaturadas', 'g', Seccion.grasas, (p, s, e, w) => Meta.sinReferencia),
  Nutriente('poliinsaturadas', 'Poliinsaturadas', 'g', Seccion.grasas, (p, s, e, w) => Meta.sinReferencia),
  Nutriente('omega3Ala', 'Omega-3 (ALA)', 'g', Seccion.grasas,
      (p, s, e, w) => _alcanzar(_dri(s, e, [1.1, 1.1, 1.1, 1.1, 1.1], [1.6, 1.6, 1.6, 1.6, 1.6]))),
  Nutriente('epaDha', 'Omega-3 (EPA + DHA)', 'g', Seccion.grasas, (p, s, e, w) => Meta.sinReferencia,
      suma: const ['epa', 'dha']),
  Nutriente('omega6La', 'Omega-6 (linoleico)', 'g', Seccion.grasas,
      (p, s, e, w) => _alcanzar(_dri(s, e, [11, 12, 12, 11, 11], [16, 17, 17, 14, 14]))),
  Nutriente('trans', 'Trans', 'g', Seccion.grasas, (p, s, e, w) => const Meta(TipoMeta.limitar, valor: 0)),
  Nutriente('colesterol', 'Colesterol', 'mg', Seccion.grasas, (p, s, e, w) => Meta.sinReferencia),
  // Vitaminas
  Nutriente('vitA', 'Vitamina A', 'µg', Seccion.vitaminas, (p, s, e, w) => _alcanzar(s == Sexo.mujer ? 700 : 900)),
  Nutriente('b1', 'B1 (tiamina)', 'mg', Seccion.vitaminas,
      (p, s, e, w) => _alcanzar(_dri(s, e, [1.0, 1.1, 1.1, 1.1, 1.1], [1.2, 1.2, 1.2, 1.2, 1.2]))),
  Nutriente('b2', 'B2 (riboflavina)', 'mg', Seccion.vitaminas,
      (p, s, e, w) => _alcanzar(_dri(s, e, [1.0, 1.1, 1.1, 1.1, 1.1], [1.3, 1.3, 1.3, 1.3, 1.3]))),
  Nutriente('b3', 'B3 (niacina)', 'mg', Seccion.vitaminas, (p, s, e, w) => _alcanzar(s == Sexo.mujer ? 14 : 16)),
  Nutriente('b5', 'B5 (ácido pantoténico)', 'mg', Seccion.vitaminas, (p, s, e, w) => _alcanzar(5)),
  Nutriente('b6', 'B6 (piridoxina)', 'mg', Seccion.vitaminas,
      (p, s, e, w) => _alcanzar(_dri(s, e, [1.2, 1.3, 1.3, 1.5, 1.5], [1.3, 1.3, 1.3, 1.7, 1.7]), e <= 18 ? 80 : 100)),
  Nutriente('folato', 'B9 (folato)', 'µg', Seccion.vitaminas, (p, s, e, w) => _alcanzar(400)),
  Nutriente('b12', 'B12 (cobalamina)', 'µg', Seccion.vitaminas, (p, s, e, w) => _alcanzar(2.4)),
  Nutriente('colina', 'Colina', 'mg', Seccion.vitaminas,
      (p, s, e, w) => _alcanzar(_dri(s, e, [400, 425, 425, 425, 425], [550, 550, 550, 550, 550]), e <= 18 ? 3000 : 3500)),
  Nutriente('vitC', 'Vitamina C', 'mg', Seccion.vitaminas,
      (p, s, e, w) => _alcanzar(_dri(s, e, [65, 75, 75, 75, 75], [75, 90, 90, 90, 90]), e <= 18 ? 1800 : 2000)),
  Nutriente('vitD', 'Vitamina D', 'µg', Seccion.vitaminas, (p, s, e, w) => _alcanzar(e > 70 ? 20 : 15, 100)),
  Nutriente('vitE', 'Vitamina E', 'mg', Seccion.vitaminas, (p, s, e, w) => _alcanzar(15)),
  Nutriente('vitK', 'Vitamina K', 'µg', Seccion.vitaminas,
      (p, s, e, w) => _alcanzar(_dri(s, e, [75, 90, 90, 90, 90], [75, 120, 120, 120, 120]))),
  // Minerales
  Nutriente('calcio', 'Calcio', 'mg', Seccion.minerales,
      (p, s, e, w) => _alcanzar(_dri(s, e, [1300, 1000, 1000, 1200, 1200], [1300, 1000, 1000, 1000, 1200]),
          e <= 18 ? 3000 : e <= 50 ? 2500 : 2000)),
  Nutriente('cobre', 'Cobre', 'mg', Seccion.minerales, (p, s, e, w) => _alcanzar(e <= 18 ? 0.89 : 0.9, e <= 18 ? 8 : 10)),
  Nutriente('hierro', 'Hierro', 'mg', Seccion.minerales,
      (p, s, e, w) => _alcanzar(_dri(s, e, [15, 18, 18, 8, 8], [11, 8, 8, 8, 8]), 45)),
  Nutriente('magnesio', 'Magnesio', 'mg', Seccion.minerales,
      (p, s, e, w) => _alcanzar(_dri(s, e, [360, 310, 320, 320, 320], [410, 400, 420, 420, 420]))),
  Nutriente('manganeso', 'Manganeso', 'mg', Seccion.minerales,
      (p, s, e, w) => _alcanzar(_dri(s, e, [1.6, 1.8, 1.8, 1.8, 1.8], [2.2, 2.3, 2.3, 2.3, 2.3]), e <= 18 ? 9 : 11)),
  Nutriente('fosforo', 'Fósforo', 'mg', Seccion.minerales,
      (p, s, e, w) => _alcanzar(e <= 18 ? 1250 : 700, e <= 70 ? 4000 : 3000)),
  Nutriente('potasio', 'Potasio', 'mg', Seccion.minerales,
      (p, s, e, w) => _alcanzar(_dri(s, e, [2300, 2600, 2600, 2600, 2600], [3000, 3400, 3400, 3400, 3400]))),
  Nutriente('selenio', 'Selenio', 'µg', Seccion.minerales, (p, s, e, w) => _alcanzar(55, 400)),
  Nutriente('sodio', 'Sodio', 'mg', Seccion.minerales, (p, s, e, w) => const Meta(TipoMeta.limitar, valor: 2300)),
  Nutriente('zinc', 'Zinc', 'mg', Seccion.minerales,
      (p, s, e, w) => _alcanzar(_dri(s, e, [9, 8, 8, 8, 8], [11, 11, 11, 11, 11]), e <= 18 ? 34 : 40)),
  // Aminoácidos esenciales: datos en g, RDA en mg/kg.
  Nutriente('histidina', 'Histidina', 'g', Seccion.aminoacidos, (p, s, e, w) => _alcanzar(14 * w * _escalaAa(p) / 1000)),
  Nutriente('isoleucina', 'Isoleucina', 'g', Seccion.aminoacidos, (p, s, e, w) => _alcanzar(19 * w * _escalaAa(p) / 1000)),
  Nutriente('leucina', 'Leucina', 'g', Seccion.aminoacidos, (p, s, e, w) => _alcanzar(42 * w * _escalaAa(p) / 1000)),
  Nutriente('lisina', 'Lisina', 'g', Seccion.aminoacidos, (p, s, e, w) => _alcanzar(38 * w * _escalaAa(p) / 1000)),
  Nutriente('metCis', 'Metionina + cisteína', 'g', Seccion.aminoacidos, (p, s, e, w) => _alcanzar(19 * w * _escalaAa(p) / 1000),
      suma: const ['metionina', 'cisteina']),
  Nutriente('fenTir', 'Fenilalanina + tirosina', 'g', Seccion.aminoacidos, (p, s, e, w) => _alcanzar(33 * w * _escalaAa(p) / 1000),
      suma: const ['fenilalanina', 'tirosina']),
  Nutriente('treonina', 'Treonina', 'g', Seccion.aminoacidos, (p, s, e, w) => _alcanzar(20 * w * _escalaAa(p) / 1000)),
  Nutriente('triptofano', 'Triptófano', 'g', Seccion.aminoacidos, (p, s, e, w) => _alcanzar(5 * w * _escalaAa(p) / 1000)),
  Nutriente('valina', 'Valina', 'g', Seccion.aminoacidos, (p, s, e, w) => _alcanzar(24 * w * _escalaAa(p) / 1000)),
];
