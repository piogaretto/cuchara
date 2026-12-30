import '../l10n/traducir.dart';
import '../models/alimento.dart';
import '../models/ingrediente.dart';
import '../models/necesidad.dart';
import '../models/perfil.dart';
import '../models/preferencias.dart';
import '../models/receta.dart';
import 'a_gusto.dart';
import 'calculo_calorico.dart';

/// Lo que hay que evitar por las [necesidades], como si la persona hubiera
/// marcado cada alimento, más lo que marcó de verdad ([propias]).
///
/// Lo que eligió a mano manda solo si puso un reemplazo; "no me gusta el
/// pollo" no puede volver a traerle pollo a un vegetariano.
Preferencias preferenciasCon(Preferencias propias, Set<Necesidad> necesidades, Catalogo catalogo) {
  final evita = {for (final n in necesidades) ...n.evita};
  if (evita.isEmpty) return propias;
  const porNecesidad = PreferenciaAlimento(motivo: Motivo.necesidad);
  return {
    ...propias,
    for (final a in catalogo.todos)
      if (a.contiene.any(evita.contains) && propias[a.id]?.reemplazoId == null) a.id: porNecesidad,
  };
}

/// Grupos donde un alimento prohibido se puede cambiar solo por otro sin que
/// el plato deje de ser el que es: la leche por bebida de almendras, los
/// fideos por fideos de arroz. En el resto (la carne de un guiso, la harina
/// de un pan) la receta no se ofrece: hay otras pensadas sin eso. Los frutos
/// secos tampoco: a un alérgico no se le cambia uno por otro.
const _gruposCambiables = {
  'leche',
  'yogur',
  'queso',
  'leche-en-polvo',
  'crema',
  'pan',
  'cereal',
  'crocante',
  'endulzante',
  'proteina-en-polvo',
  'harina-proteica',
  'aceite',
  'semillas',
};

bool cambiablePorNecesidad(Ingrediente i) => i.opcional || _gruposCambiables.contains(i.alimento.grupo);

/// Lo que se mide de una porción para saber si ayuda.
class _Medida {
  _Medida(this.receta, this.items);

  final Receta receta;
  final List<(Alimento, double)> items;

  double nutriente(String clave) =>
      items.fold(0, (s, i) => s + (i.$1.nutrientes[clave] ?? 0) * i.$2 / 100);

  late final double kcal = items.fold(0, (s, i) => s + i.$1.kcalPor100 * i.$2 / 100);
  late final double proteina = items.fold(0, (s, i) => s + i.$1.proteinaPor100 * i.$2 / 100);
  late final double carbohidratos = items.fold(0, (s, i) => s + i.$1.carbohidratosPor100 * i.$2 / 100);
  double get parteProteina => kcal <= 0 ? 0 : proteina * 4 / kcal;
  double get parteSaturadas => kcal <= 0 ? 0 : nutriente('saturadas') * 9 / kcal;

  /// Gramos de miel, azúcar, dulces: el azúcar que se agrega, no el de la
  /// fruta ni el de la leche.
  double get azucarAgregada => items.fold(
      0, (s, i) => s + (i.$1.grupo == 'endulzante' || i.$1.grupo == 'dulce' ? i.$1.carbohidratosPor100 * i.$2 / 100 : 0));

  /// kcal por gramo ya cocido: lo seco toma agua al cocinarse.
  double get densidad {
    final gramos = items.fold<double>(0, (s, i) {
      final toma = switch (i.$1.grupo) {
        'cereal' => 2.6,
        'legumbre' => 2.4,
        'copos-desayuno' => 3.0,
        _ => i.$1.id == 'soja-texturizada' ? 3.0 : 1.0,
      };
      return s + i.$2 * toma;
    });
    return gramos <= 0 ? 0 : kcal / gramos;
  }

  /// Cuántas veces más carbohidratos que fibra tiene (10 o menos es lo que
  /// tiene un grano integral), y 0 si casi no tiene carbohidratos.
  double get carbohidratosPorFibra {
    if (carbohidratos < 15) return 0;
    final f = nutriente('fibra');
    return carbohidratos / (f < 0.1 ? 0.1 : f);
  }
}

double _acotar(double x) => x.isNaN ? 0 : x.clamp(0.0, 1.0);

/// Cuánto se aleja de lo que pide [n]: 0 si ayuda, 1 si es lo contrario.
/// [parte] es qué parte de las calorías del día trae la porción: la receta
/// tiene que traer al menos esa parte del hierro o a lo sumo esa del sodio.
double _lejos(Necesidad n, _Medida m, double parte, double metaHierro) {
  double falta(String clave, double meta) => parte <= 0 ? 0 : _acotar(1 - m.nutriente(clave) / (meta * parte));
  return switch (n) {
    Necesidad.presionAlta => parte <= 0 ? 0 : _acotar(m.nutriente('sodio') / (sodioPresionAlta * parte) - 1),
    Necesidad.azucar => _acotar((m.carbohidratosPorFibra - 10) / 15 + (m.azucarAgregada > 5 ? m.azucarAgregada / 20 : 0)),
    Necesidad.colesterol => _acotar(m.parteSaturadas / saturadasColesterol - 1),
    Necesidad.hierro => falta('hierro', metaHierro),
    Necesidad.huesos => falta('calcio', 1000),
    Necesidad.fibra => m.kcal <= 0 ? 0 : _acotar(1 - m.nutriente('fibra') / (m.kcal * 0.014)),
    Necesidad.embarazo1 || Necesidad.embarazo2 || Necesidad.embarazo3 =>
      (falta('folato', 600) + falta('hierro', 27) + falta('calcio', 1000)) / 3,
    Necesidad.lactancia => (falta('folato', 500) + falta('calcio', 1000)) / 2,
    Necesidad.pocoApetito => _acotar((1.6 - m.densidad) / 0.8),
    Necesidad.quedaConHambre => _acotar((m.densidad - 1.0) / 1.0),
    Necesidad.pocoTiempo => _acotar(((m.receta.tiempoMinutos ?? 30) - 20) / 30),
    _ => 0,
  };
}

/// mg de sodio por día con presión alta: el ideal de la American Heart
/// Association (el máximo para todos es 2300).
const sodioPresionAlta = 1500.0;

/// Parte de las calorías que puede venir de grasa saturada con colesterol
/// alto (AHA: menos del 6 %; para todos, 10 %).
const saturadasColesterol = 0.06;

/// Cuánto pesa cada necesidad al ordenar las recetas, frente a llegar justo
/// a las kcal y la proteína (ver `RecetaAjustada.puntaje`).
const _pesoNecesidad = 0.35;

/// Cuánto se aleja una porción de lo que necesita la persona, para sumarle
/// al puntaje de la receta. 0 si no eligió nada o si la receta le va bien.
double desajusteNecesidades(Receta receta, Iterable<(Alimento, double)> items, Perfil perfil) {
  if (perfil.necesidades.every((n) => n.evita.isNotEmpty && !n.esEmbarazo)) return 0;
  final m = _Medida(receta, items.toList());
  final parte = m.kcal / metaDiaria(perfil);
  return _pesoNecesidad *
      perfil.necesidades.fold(0.0, (s, n) => s + _lejos(n, m, parte, _metaHierro(perfil)));
}

/// De las necesidades de salud y del día a día de [perfil], a cuáles ayuda
/// esta porción.
List<Necesidad> necesidadesQueAyuda(Receta receta, Iterable<(Alimento, double)> items, Perfil perfil) {
  final m = _Medida(receta, items.toList());
  return [
    for (final n in Necesidad.values)
      if (perfil.necesidades.contains(n) &&
          (n.grupo == GrupoNecesidad.salud || n.grupo == GrupoNecesidad.dia) &&
          _lejos(n, m, m.kcal / metaDiaria(perfil), _metaHierro(perfil)) <= 0.05)
        n,
  ];
}

double _metaHierro(Perfil p) => p.sexo == Sexo.hombre || (p.edad ?? 30) > 50 ? 8 : 18;

/// Los filtros de Explorar que no son una necesidad del perfil.
enum FiltroReceta {
  subirDePeso('Para subir de peso'),
  bajarDePeso('Para bajar de peso'),
  masMusculo('Para sumar músculo');

  const FiltroReceta(this._etiqueta);
  final String _etiqueta;
  String get etiqueta => _etiqueta.tr;
}

/// Lo que se elige en los filtros de Explorar. Una receta pasa si cumple todo.
class FiltrosReceta {
  const FiltrosReceta({this.objetivos = const {}, this.necesidades = const {}});

  /// Las necesidades por las que se puede filtrar. La etapa del embarazo
  /// cambia las metas, no qué recetas sirven: alcanza con una.
  static final necesidadesFiltrables = [
    for (final n in Necesidad.values)
      if (n.grupo != GrupoNecesidad.etapa || n == Necesidad.embarazo1) n,
  ];

  final Set<FiltroReceta> objetivos;
  final Set<Necesidad> necesidades;

  int get cantidad => objetivos.length + necesidades.length;
  bool get vacio => cantidad == 0;

  bool admite(Receta r) {
    if (vacio) return true;
    final m = _Medida(r, [for (final i in r.ingredientes) (i.alimento, i.cantidad)]);
    return objetivos.every((o) => _cumpleObjetivo(o, r, m)) && necesidades.every((n) => _cumple(n, r, m));
  }
}

bool _cumpleObjetivo(FiltroReceta o, Receta r, _Medida m) => switch (o) {
      // Muchas calorías en poco volumen, con proteína para que sea músculo. Un
      // almuerzo o una cena, con verdura, nunca es tan denso como un snack.
      FiltroReceta.subirDePeso => m.parteProteina >= 0.15 &&
          m.densidad >= (r.tipoComida == TipoComida.almuerzo || r.tipoComida == TipoComida.cena ? 1.2 : 1.5),
      FiltroReceta.bajarDePeso => m.parteProteina >= 0.20 && m.densidad <= 1.25,
      FiltroReceta.masMusculo => m.parteProteina >= 0.25 && m.proteina >= 20,
    };

/// La receta tal como está escrita va con [n]: no lleva nada de lo que evita
/// y, si es de salud, ayuda.
bool _cumple(Necesidad n, Receta r, _Medida m) {
  // Los ingredientes en 0 son refuerzos que se suman aparte: no cuentan.
  if (m.items.any((i) => i.$2 > 0 && i.$1.contiene.any(n.evita.contains))) return false;
  if (rasgosAGusto(r).any(n.evita.contains)) return false;
  if (n.grupo == GrupoNecesidad.etapa) return true;
  return _lejos(n, m, m.kcal / 2000, 18) <= 0.05;
}
