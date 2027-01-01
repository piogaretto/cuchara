import '../models/alimento.dart';
import '../models/preferencias.dart';
import '../models/receta.dart';
import 'ajustador_receta.dart';
import 'personalizador.dart';
import 'texto.dart';

/// El aceite se da por hecho hasta que la persona lo desmarque. La sal, las
/// especias y el agua no son ingredientes que falten.
const enCasaDeEntrada = {'aceite-girasol', 'aceite-oliva'};

/// Cuántas cosas pueden faltar para que una receta "esté cerca".
const maximoQueFalta = 2;

/// Una receta que se puede hacer con lo que hay, o casi.
class RecetaConLoQueTengo {
  const RecetaConLoQueTengo({required this.receta, required this.faltan, required this.cambios, required this.usa});

  final Receta receta;

  /// Lo que habría que comprar. Vacío: se puede hacer ya.
  final List<Alimento> faltan;

  /// Lo que hay en casa y entra en lugar de algo de la receta.
  final List<(Alimento, Alimento)> cambios;

  /// Cuántas cosas de las marcadas aprovecha, sin contar el aceite.
  final int usa;

  bool get sePuedeYa => faltan.isEmpty;

  /// Los [cambios] como los guarda una entrada del día: id original → id.
  Map<String, String> get enCasa => {for (final (de, a) in cambios) de.id: a.id};
}

/// Las recetas de [recetas] que se pueden hacer con lo que hay en casa
/// ([tengo]) o a las que les faltan hasta [maximoQueFalta] cosas, de la que
/// menos pide a la que más.
///
/// Respeta lo que la persona no come: si la app ya cambia algo por eso, lo
/// que tiene que haber es el reemplazo. Si falta algo que no es opcional, se
/// busca entre lo que hay un reemplazo que la receta admita.
List<RecetaConLoQueTengo> recetasConLoQueTengo(
  Iterable<RecetaPersonalizada> recetas,
  Set<String> tengo,
  Preferencias preferencias,
  Catalogo catalogo,
) {
  final hay = [for (final id in tengo) ?catalogo.buscar(id)];
  final halladas = <RecetaConLoQueTengo>[];
  for (final p in recetas) {
    if (!p.disponible) continue;
    final r = _conLoQueTengo(p, tengo, hay, preferencias);
    if (r != null) halladas.add(r);
  }
  final orden = {for (final (i, r) in halladas.indexed) r: i};
  return halladas
    ..sort((a, b) {
      for (final c in [
        a.faltan.length.compareTo(b.faltan.length),
        b.usa.compareTo(a.usa),
        a.cambios.length.compareTo(b.cambios.length),
      ]) {
        if (c != 0) return c;
      }
      return orden[a]!.compareTo(orden[b]!);
    });
}

RecetaConLoQueTengo? _conLoQueTengo(
    RecetaPersonalizada p, Set<String> tengo, List<Alimento> hay, Preferencias preferencias) {
  final lugar = LugarEnReceta(p.original);
  final faltan = <Alimento>[];
  final cambios = <(Alimento, Alimento)>[];
  final puestos = {for (final i in p.receta.ingredientes) i.alimento.id};
  var usa = 0;
  for (final original in p.original.ingredientes) {
    final cambio = p.cambioDe(original);
    if (cambio?.quitado ?? false) continue;
    if (esRefuerzo(original) || original.alimento.grupo == 'agua') continue;
    final va = (cambio?.nuevo ?? original).alimento;
    final cuenta = va.grupo == 'aceite' ? 0 : 1;
    if (tengo.contains(va.id)) {
      usa += cuenta;
      continue;
    }
    if (original.opcional) continue;
    if (!original.fijo) {
      final aca = lugar.de(original);
      final sirven = Catalogo([original.alimento, ...hay])
          .alternativas(original.alimento.id, cualquierForma: aca.cualquierForma, formas: aca.formas)
          .where((a) =>
              !preferencias.containsKey(a.id) &&
              !puestos.contains(a.id) &&
              !aca.ocupados.contains(a.id) &&
              _sigueSiendo(p.original, original.alimento, a));
      if (sirven.isNotEmpty) {
        cambios.add((original.alimento, sirven.first));
        puestos.add(sirven.first.id);
        usa += cuenta;
        continue;
      }
    }
    faltan.add(va);
    if (faltan.length > maximoQueFalta) return null;
  }
  return usa == 0 ? null : RecetaConLoQueTengo(receta: p.original, faltan: faltan, cambios: cambios, usa: usa);
}

/// Si con [nuevo] el plato sigue siendo el que dice el nombre: el arroz
/// blanco sigue siendo el "arroz" del bowl, pero un "Seitán al curry" no se
/// hace con pollo, ni una receta vegana con leche.
bool _sigueSiendo(Receta r, Alimento original, Alimento nuevo) {
  final nombrado = palabrasDe('${original.nombre} ${_otroNombre[original.id] ?? ''}').intersection(palabrasDe(r.titulo));
  if (nombrado.isNotEmpty && nombrado.intersection(palabrasDe(nuevo.nombre)).isEmpty) return false;
  final promete = normalizar([r.titulo, ...r.etiquetas].join(' ')).contains(_promesa);
  return !promete || original.contiene.containsAll(nuevo.contiene);
}

const _otroNombre = {'gluten-trigo': 'seitan'};
final _promesa = RegExp(r'vegan|vegetarian|sin (lactosa|gluten|leche|huevo)|sem (lactose|gluten|leite|ovo)');

/// Los alimentos que se pueden marcar: los que usa alguna receta, de los más
/// usados a los menos, y los que podrían entrar en lugar de ellos.
({List<Alimento> usados, List<Alimento> todos}) alimentosParaMarcar(Iterable<Receta> recetas, Catalogo catalogo) {
  final veces = <String, int>{};
  final grupos = <String>{};
  for (final r in recetas) {
    for (final i in r.ingredientes) {
      if (i.alimento.grupo == 'agua') continue;
      grupos.add(i.alimento.grupo);
      veces[i.alimento.id] = (veces[i.alimento.id] ?? 0) + 1;
    }
  }
  final ids = veces.keys.toList()
    ..sort((a, b) => veces[b] != veces[a] ? veces[b]!.compareTo(veces[a]!) : a.compareTo(b));
  return (
    usados: [for (final id in ids) ?catalogo.buscar(id)],
    todos: [for (final a in catalogo.todos) if (!a.esPropio && grupos.contains(a.grupo)) a],
  );
}
