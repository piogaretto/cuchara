import '../models/alimento.dart';
import 'buscar_alimentos.dart';
import 'nutrientes.dart';

/// Lo que se come de una vez de un alimento de cada grupo, en g o ml y tal
/// como está en el catálogo (los secos, en seco). Con esto las sugerencias
/// comparan porciones de verdad: 100 g de semillas de lino o de cacao
/// ganarían siempre, pero nadie los come.
const _porcionPorGrupo = <String, double>{
  'proteina-principal': 150,
  'cereal': 70,
  'legumbre': 60,
  'tuberculo': 200,
  'verdura-acompanamiento': 150,
  'verdura-cruda': 100,
  'hoja-verde': 80,
  'aceite': 10,
  'copos-desayuno': 40,
  'leche': 250,
  'fruta': 150,
  'palta': 70,
  'untable': 20,
  'fruto-seco': 30,
  'semillas': 15,
  'huevo': 100,
  'queso': 40,
  'pan': 60,
  'yogur': 200,
  'crocante': 40,
  'endulzante': 15,
  'proteina-en-polvo': 30,
  'harina-proteica': 30,
  'leche-en-polvo': 25,
  'cacao': 10,
  'marisco': 120,
  'achura': 100,
  'fiambre': 40,
  'legumbre-cocida': 120,
  'conserva': 40,
  'tomate-conserva': 80,
  'fruta-seca': 30,
  'crema': 20,
  'grasa': 10,
  'dulce': 20,
  'bebida': 200,
  'aromatico': 5,
  'condimento': 5,
  'galletita-dulce': 30,
  'snack': 30,
  'plato-listo': 250,
};

/// Los que no siguen a su grupo.
const _porcionPorId = <String, double>{
  'soja-texturizada': 40,
  'gluten-trigo': 30,
  'tempeh': 100,
  'atun-al-agua': 120,
  'ricota-magra': 80,
  'requeson': 80,
  'galletas-arroz': 20,
  'anchoas': 15,
  'salvado-trigo': 12,
  'germen-trigo': 12,
  'coco-rallado': 12,
  'queso-parmesano': 15,
  'limon': 30,
  'lima': 30,
  'acerola': 30,
  'cafe-instantaneo': 2,
  'cocoa-azucarada': 20,
  'tomate-seco': 15,
  'hongos-secos': 10,
  'pure-instantaneo': 30,
  'extracto-tomate': 20,
  'jugo-limon': 30,
  'tamarindo': 20,
  'leche-evaporada': 60,
  'yemas': 35,
  'huevos-codorniz': 50,
  'sardinas-lata': 90,
  'sardinas-tomate': 90,
  'caballa-lata': 100,
  'salmon-lata': 100,
  'atun-en-aceite': 120,
  'salmon-ahumado': 40,
  'bacalao-salado': 60,
  'charque': 60,
  'arenque-escabeche': 60,
  'almejas-lata': 80,
  'cangrejo-lata': 80,
  'huevas': 15,
  'caviar': 15,
  'huevo-polvo': 12,
  'clara-polvo': 20,
  'suero-polvo': 15,
  'queso-parmesano-rallado': 15,
  'tomate-seco-aceite': 20,
  'jugo-maracuya': 60,
  'salvado-arroz': 12,
  'salvado-maiz': 12,
  // Un café chico.
  'cafe-expreso': 40,
  // Una sola: con 30 g se pasa el máximo diario de selenio.
  'castanas-para': 5,
};

/// Ingredientes de cocina que no se comen solos: no sirven de sugerencia.
const _gruposDeCocina = {'espesante', 'gelificante', 'saborizante', 'agua', 'harina', 'leudante', 'masa'};
/// Ya cocidos: son lo mismo que el alimento crudo, que ya se sugiere.
const _gruposRepetidos = {'cocido'};
const _idsDeCocina = {'pan-rallado', 'ralladura-limon', 'ralladura-naranja', 'crutones'};

/// No se recomiendan para sumar un nutriente, aunque traigan mucho. Sí
/// aparecen al mostrar dónde hay más sodio, saturadas o azúcares.
const _gruposSinRecomendar = {'condimento', 'dulce', 'endulzante', 'grasa', 'galletita-dulce', 'snack', 'fiambre', 'plato-listo'};
const _idsSinRecomendar = {
  'vino-tinto',
  'vino-blanco',
  'vino-rosado',
  'cerveza',
  'ron',
  'vodka',
  'whisky',
  'bebida-cola',
  'bebida-lima-limon',
  'agua-tonica',
  'bebida-energizante',
  'bebida-isotonica',
  'cerveza-light',
  'vino-dulce',
  'sake',
  'ginebra',
  'licor-cafe',
  'licor-crema',
  'ponche-huevo',
  'bebida-naranja',
  'bebida-uva',
  'bebida-cola-zero',
  'ginger-ale',
  'te-helado',
  'malta',
  'granadina',
  // Más azúcar agregada que fruta.
  'nectar-durazno',
  'nectar-damasco',
  'nectar-pera',
  'nectar-mango',
  'nectar-papaya',
  'nectar-guayaba',
  'jugo-arandano',
  // Muy salado o frito: no es lo que conviene sumar.
  'bacalao-salado',
  'charque',
  'fideos-ramen',
  'caviar',
  'papas-fritas-congeladas',
  'nuggets-pollo',
  'medallon-pollo',
};

/// Una porción de hígado pasa el máximo diario de retinol (3000 µg): cubre
/// la vitamina A, pero no es para recomendarla.
const _sinRecomendarPorNutriente = {
  'vitA': {'higado-vacuno', 'higado-pollo', 'higado-cerdo'},
};

bool _recomendable(Alimento a, Nutriente n) =>
    !a.esPropio &&
    !_gruposSinRecomendar.contains(a.grupo) &&
    !_idsSinRecomendar.contains(a.id) &&
    !(_sinRecomendarPorNutriente[n.clave]?.contains(a.id) ?? false);

/// La porción de un grupo que todavía no está en [_porcionPorGrupo]:
/// prudente, para no sugerir de más algo que se come de a poco.
const _porcionSinDato = 30.0;

/// Una porción común de [a] en su unidad, o null si no se come solo.
double? porcionComun(Alimento a) {
  if (_gruposDeCocina.contains(a.grupo) || _gruposRepetidos.contains(a.grupo) || _idsDeCocina.contains(a.id)) return null;
  return _porcionPorId[a.id] ?? _porcionPorGrupo[a.grupo] ?? _porcionSinDato;
}

/// Cómo ordenar las sugerencias.
enum OrdenSugerencias {
  /// Lo que más da en una porción.
  masAporta,

  /// Lo que lo da por menos plata.
  masBarato,

  /// Lo que lo da con menos calorías.
  menosKcal,
}

class Sugerencia {
  const Sugerencia({required this.alimento, required this.porcion, required this.aporte, this.conDato = true});

  final Alimento alimento;

  /// En la unidad del alimento.
  final double porcion;

  /// Cuánto del nutriente trae la porción, en la unidad del nutriente.
  final double aporte;

  /// false si no se sabe cuánto trae: [aporte] es 0.
  final bool conDato;

  double get kcal => alimento.kcalPor100 * porcion / 100;

  /// null si no hay precio en este país.
  double? get costo => (alimento.precioPorKg ?? 0) > 0 ? alimento.costoPara(porcion) : null;
}

/// Cuánto de [n] traen 100 g o ml de [a], o null si no hay dato.
double? nutrienteCada100(Alimento a, Nutriente n) {
  final datos = [for (final c in n.claves) ?a.nutrientes[c]];
  return datos.isEmpty ? null : datos.fold<double>(0, (s, v) => s + v);
}

/// Los alimentos que coinciden con [busqueda] y cuánto de [nutriente] trae
/// una porción de cada uno, aunque sea poco o no se recomiende: es lo que la
/// persona buscó. Lo que no tiene porción propia (lo cocido, lo de cocina),
/// en 100 g.
List<Sugerencia> buscarSugerencias(Nutriente nutriente, Catalogo catalogo, String busqueda) => [
      for (final a in buscarAlimentos(catalogo.todos, busqueda))
        if ((porcionComun(a) ?? 100, nutrienteCada100(a, nutriente)) case (final porcion, final por100))
          Sugerencia(
            alimento: a,
            porcion: porcion,
            aporte: (por100 ?? 0) * porcion / 100,
            conDato: por100 != null,
          ),
    ];

/// Alimentos del catálogo que traen [nutriente], para sumar lo que falta.
/// Con [paraSumar] en false, dónde hay más, incluso lo que no se recomienda.
/// Con [tope] (el máximo tolerable), no se recomienda nada que en una sola
/// porción ya lo pase.
///
/// Sin los de [evitados]. Por precio o por calorías solo compiten los que
/// aportan algo que se note (un 10 % de [meta] o, sin meta, del que más
/// trae): si no, ganaría una lechuga con una pizca.
List<Sugerencia> sugerirAlimentos(
  Nutriente nutriente,
  Catalogo catalogo, {
  double? meta,
  double? tope,
  Set<String> evitados = const {},
  OrdenSugerencias orden = OrdenSugerencias.masAporta,
  int maximo = 20,
  bool paraSumar = true,
}) {
  final todas = <Sugerencia>[];
  for (final a in catalogo.todos) {
    if (evitados.contains(a.id)) continue;
    if (paraSumar && !_recomendable(a, nutriente)) continue;
    final porcion = porcionComun(a);
    if (porcion == null) continue;
    final por100 = nutriente.claves.fold<double>(0, (s, c) => s + (a.nutrientes[c] ?? 0));
    if (por100 <= 0) continue;
    final aporte = por100 * porcion / 100;
    if (paraSumar && tope != null && aporte > tope) continue;
    todas.add(Sugerencia(alimento: a, porcion: porcion, aporte: aporte));
  }
  if (todas.isEmpty) return const [];
  todas.sort((a, b) => b.aporte.compareTo(a.aporte));

  final referencia = meta != null && meta > 0 ? meta : todas.first.aporte;
  List<Sugerencia> desde(double fraccion) => [for (final s in todas) if (s.aporte >= referencia * fraccion) s];

  final List<Sugerencia> lista;
  switch (orden) {
    case OrdenSugerencias.masAporta:
      lista = desde(0.03);
    case OrdenSugerencias.masBarato:
      lista = [for (final s in desde(0.1)) if (s.costo != null) s]
        ..sort((a, b) => (a.costo! / a.aporte).compareTo(b.costo! / b.aporte));
    case OrdenSugerencias.menosKcal:
      lista = desde(0.1)..sort((a, b) => (a.kcal / a.aporte).compareTo(b.kcal / b.aporte));
  }
  return lista.take(maximo).toList();
}
