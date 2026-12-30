import '../l10n/traducir.dart';
import '../models/receta.dart';

/// Lo que los pasos nombran sin que esté en los ingredientes, porque se pone
/// a gusto y no se pesa: cómo se busca en los pasos, cómo se muestra y con
/// qué alimentos del catálogo ya está en la lista.
class _AGusto {
  _AGusto(String patron, this.nombre, this.alimentos)
      : patron = RegExp('(?<!\\p{L})(?:$patron)(?!\\p{L})', caseSensitive: false, unicode: true);

  final RegExp patron;
  final String Function() nombre;

  /// Con cualquiera que empiece así entre los ingredientes, no se repite.
  final List<String> alimentos;
}

/// "Salsa de soja o sal" se puede hacer sin ella. Con los nombres de otros
/// países, por las recetas que escribe la gente.
const _salsaDeSoja = r'(?:salsa de so[jy]a|sillao|shoyu|molho de soja)(?! o sal(?!\p{L}))';

final _todos = [
  _AGusto('ajos?', () => 'ajo'.tr, ['ajo']),
  _AGusto('lim[oó]n(?:es)?', () => 'limón'.tr, ['limon', 'jugo-limon', 'ralladura-limon']),
  _AGusto('perejil', () => 'perejil'.tr, ['perejil']),
  _AGusto('albahaca', () => 'albahaca'.tr, ['albahaca']),
  _AGusto('cilantro', () => 'cilantro'.tr, ['cilantro']),
  _AGusto('menta', () => 'menta'.tr, ['menta']),
  _AGusto('eneldo', () => 'eneldo'.tr, ['eneldo']),
  _AGusto('ciboulette', () => 'ciboulette'.tr, ['ciboulette']),
  _AGusto('verdeo', () => 'cebolla de verdeo'.tr, ['cebolla-verdeo']),
  _AGusto('jengibre', () => 'jengibre'.tr, ['jengibre']),
  _AGusto(_salsaDeSoja, () => 'salsa de soja'.tr, ['salsa-soja']),
  _AGusto('mostaza', () => 'mostaza'.tr, ['mostaza']),
  _AGusto('vinagre', () => 'vinagre'.tr, ['vinagre']),
  // "Agua o caldo" se puede hacer con agua, y "el caldo espesa" es el plato.
  _AGusto('(?:en|de|con) caldo', () => 'caldo (o agua con sal)'.tr, ['caldo']),
  _AGusto('polvo de hornear', () => 'polvo de hornear'.tr, ['polvo-hornear']),
  _AGusto('levadura', () => 'levadura'.tr, ['levadura']),
  _AGusto('vainilla', () => 'esencia de vainilla'.tr, ['esencia-vainilla']),
  _AGusto('edulcorante', () => 'edulcorante'.tr, ['edulcorante', 'stevia']),
  _AGusto('pizca de az[uú]car', () => 'azúcar'.tr, ['azucar']),
  _AGusto('canela', () => 'canela'.tr, ['canela']),
  _AGusto('nuez moscada', () => 'nuez moscada'.tr, ['nuez-moscada']),
  _AGusto('an[ií]s', () => 'anís'.tr, ['anis']),
  _AGusto('clavo', () => 'clavo de olor'.tr, ['clavo']),
  _AGusto('or[eé]gano', () => 'orégano'.tr, ['oregano']),
  _AGusto('piment[oó]n', () => 'pimentón'.tr, ['pimenton']),
  _AGusto('comino', () => 'comino'.tr, ['comino']),
  _AGusto('c[uú]rcuma', () => 'cúrcuma'.tr, ['curcuma']),
  // "Servir el curry" es el plato, no la especia.
  _AGusto('(?<!el )curry', () => 'curry'.tr, ['curry']),
  _AGusto('laurel', () => 'laurel'.tr, ['laurel']),
  _AGusto('tomillo', () => 'tomillo'.tr, ['tomillo']),
  _AGusto('romero', () => 'romero'.tr, ['romero']),
  _AGusto('aj[ií] molido', () => 'ají molido'.tr, ['aji-molido']),
  _AGusto('hielo', () => 'hielo'.tr, ['hielo']),
  _AGusto('pimienta|salpimentar\\p{L}*', () => 'pimienta'.tr, ['pimienta']),
  _AGusto('sal|salar\\p{L}*|salpimentar\\p{L}*', () => 'sal'.tr, ['sal']),
];

/// Una referencia a un ingrediente ("{el arroz-blanco}"): no está suelto.
final _referencia = RegExp(r'\{[^}]*\}');

/// El único de los que van a gusto que esconde un alérgeno, según el
/// catálogo, y lo que lleva (`assets/contiene.json`; lo controla un test). El
/// caldo en cubos también, pero se cambia por agua con sal.
const alergenoAGusto = 'salsa-soja';
const _rasgosAlergeno = {'gluten', 'soja'};
final _patronAlergeno = RegExp('(?<!\\p{L})$_salsaDeSoja(?!\\p{L})', caseSensitive: false, unicode: true);
final _nombraAlergeno = Expando<bool>();

/// Si los pasos piden salsa de soja y no está entre los ingredientes: hay que
/// tenerla en cuenta igual para quien no puede comerla.
bool nombraAlergenoAGusto(Receta receta) => _nombraAlergeno[receta] ??=
    !receta.ingredientes.any((i) => i.alimento.id == alergenoAGusto) &&
        receta.pasosEscritos.any((p) => _patronAlergeno.hasMatch(p.replaceAll(_referencia, '·')));

/// Los rasgos (gluten, soja…) que la receta suma por lo que va a gusto.
Set<String> rasgosAGusto(Receta receta) => nombraAlergenoAGusto(receta) ? _rasgosAlergeno : const {};

/// Lo que hay que tener a mano además de los ingredientes: "ajo", "limón",
/// "sal". Sale de los pasos tal como se escribieron, en español, y se
/// devuelve con el nombre de cada país.
List<String> aGustoDe(Receta receta) {
  final texto = receta.pasosEscritos.map((p) => p.replaceAll(_referencia, '·')).join('\n');
  final ids = [for (final i in receta.ingredientes) i.alimento.id];
  return [
    for (final a in _todos)
      if (a.patron.hasMatch(texto) &&
          !ids.any((id) => a.alimentos.any((x) => id == x || id.startsWith('$x-'))))
        a.nombre(),
  ];
}
