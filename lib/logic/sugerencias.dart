import '../models/alimento.dart';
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
  'condimento': 5,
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
};

/// Ingredientes de cocina que no se comen solos: no sirven de sugerencia.
const _gruposDeCocina = {'espesante', 'gelificante', 'saborizante', 'agua', 'harina'};
const _idsDeCocina = {'pan-rallado'};

/// La porción de un grupo que todavía no está en [_porcionPorGrupo]:
/// prudente, para no sugerir de más algo que se come de a poco.
const _porcionSinDato = 30.0;

/// Una porción común de [a] en su unidad, o null si no se come solo.
double? porcionComun(Alimento a) {
  if (_gruposDeCocina.contains(a.grupo) || _idsDeCocina.contains(a.id)) return null;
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
  const Sugerencia({required this.alimento, required this.porcion, required this.aporte});

  final Alimento alimento;

  /// En la unidad del alimento.
  final double porcion;

  /// Cuánto del nutriente trae la porción, en la unidad del nutriente.
  final double aporte;

  double get kcal => alimento.kcalPor100 * porcion / 100;

  /// null si no hay precio en este país.
  double? get costo => (alimento.precioPorKg ?? 0) > 0 ? alimento.costoPara(porcion) : null;
}

/// Alimentos del catálogo que traen [nutriente], para sumar lo que falta.
///
/// Sin los de [evitados]. Por precio o por calorías solo compiten los que
/// aportan algo que se note (un 10 % de [meta] o, sin meta, del que más
/// trae): si no, ganaría una lechuga con una pizca.
List<Sugerencia> sugerirAlimentos(
  Nutriente nutriente,
  Catalogo catalogo, {
  double? meta,
  Set<String> evitados = const {},
  OrdenSugerencias orden = OrdenSugerencias.masAporta,
  int maximo = 20,
}) {
  final todas = <Sugerencia>[];
  for (final a in catalogo.todos) {
    if (evitados.contains(a.id)) continue;
    final porcion = porcionComun(a);
    if (porcion == null) continue;
    final por100 = nutriente.claves.fold<double>(0, (s, c) => s + (a.nutrientes[c] ?? 0));
    if (por100 <= 0) continue;
    todas.add(Sugerencia(alimento: a, porcion: porcion, aporte: por100 * porcion / 100));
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
