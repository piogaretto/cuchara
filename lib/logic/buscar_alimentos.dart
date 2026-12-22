import '../l10n/traducir.dart';
import '../models/alimento.dart';
import 'texto.dart';

/// Para recorrer el catálogo por tipo de alimento.
enum CategoriaAlimento {
  verduras,
  frutas,
  carnes,
  lacteos,
  cereales,
  legumbres,
  condimentos,
  dulces,
  bebidas,
  listas,
  otros;

  String get etiqueta => switch (this) {
        CategoriaAlimento.verduras => 'Verduras'.tr,
        CategoriaAlimento.frutas => 'Frutas'.tr,
        CategoriaAlimento.carnes => 'Carnes, pescado y huevos'.tr,
        CategoriaAlimento.lacteos => 'Lácteos'.tr,
        CategoriaAlimento.cereales => 'Cereales y panes'.tr,
        CategoriaAlimento.legumbres => 'Legumbres y frutos secos'.tr,
        CategoriaAlimento.condimentos => 'Condimentos y salsas'.tr,
        CategoriaAlimento.dulces => 'Dulces y snacks'.tr,
        CategoriaAlimento.bebidas => 'Bebidas'.tr,
        CategoriaAlimento.listas => 'Cocidos y comidas listas'.tr,
        CategoriaAlimento.otros => 'Otros'.tr,
      };

  static CategoriaAlimento de(String grupo) => switch (grupo) {
        'verdura-acompanamiento' ||
        'verdura-cruda' ||
        'hoja-verde' ||
        'tuberculo' ||
        'conserva' ||
        'tomate-conserva' =>
          CategoriaAlimento.verduras,
        'fruta' || 'palta' || 'fruta-seca' => CategoriaAlimento.frutas,
        'proteina-principal' || 'marisco' || 'achura' || 'fiambre' || 'huevo' => CategoriaAlimento.carnes,
        'leche' || 'yogur' || 'queso' || 'crema' || 'grasa' || 'leche-en-polvo' => CategoriaAlimento.lacteos,
        'cereal' || 'pan' || 'harina' || 'masa' || 'copos-desayuno' || 'crocante' => CategoriaAlimento.cereales,
        'legumbre' || 'legumbre-cocida' || 'fruto-seco' || 'semillas' || 'untable' => CategoriaAlimento.legumbres,
        'condimento' || 'aromatico' || 'aceite' => CategoriaAlimento.condimentos,
        'dulce' || 'endulzante' || 'galletita-dulce' || 'snack' => CategoriaAlimento.dulces,
        'bebida' || 'agua' => CategoriaAlimento.bebidas,
        'cocido' || 'plato-listo' => CategoriaAlimento.listas,
        _ => CategoriaAlimento.otros,
      };
}

/// Otros nombres con los que se busca un alimento, en cualquiera de los tres
/// países o en el resto de América. Ya normalizados.
const _sinonimos = {
  'boniato': 'batata camote boniato',
  'palta': 'aguacate',
  'frutillas': 'fresas',
  'durazno': 'melocoton',
  'anana': 'pina',
  'anana-lata': 'pina',
  'choclo': 'maiz elote',
  'choclo-lata': 'maiz',
  'choclo-congelado': 'maiz',
  'calabaza': 'anco zapallo coreano calabaza calabacin butternut cabotia',
  'zapallo': 'kabutia cabutia jerimum',
  'zapallito': 'zucchini calabacin',
  'chauchas': 'judias verdes ejotes vainitas',
  'morron-rojo': 'pimiento aji',
  'morron-verde': 'pimiento aji',
  'morron-amarillo': 'pimiento aji',
  'remolacha': 'betarraga',
  'arvejas-frescas': 'guisantes',
  'arvejas-lata': 'guisantes',
  'arvejas-congeladas': 'guisantes',
  'porotos-negros': 'frijoles',
  'porotos-colorados': 'frijoles',
  'porotos-alubia': 'frijoles judias',
  'mani': 'cacahuete',
  'mantequilla-mani': 'cacahuete crema mantequilla manteca',
  'muzzarella': 'mozzarella',
  'manteca': 'mantequilla',
  'crema-leche': 'nata',
  'pelon': 'nectarina',
  'damasco': 'albaricoque',
  'pomelo': 'toronja',
  'mandioca': 'yuca aipim macaxeira',
  'cuadril': 'cadera',
  'nalga': 'pulpa milanesa',
  'bola-de-lomo': 'milanesa',
  'bife-angosto': 'chorizo entrecot',
  'bife-ancho': 'ojo de bife',
  'aguja': 'paleta',
  'carne-picada-magra': 'molida',
  'carne-picada-comun': 'molida',
  'vacio': 'matambre',
  'panceta': 'tocino bacon',
  'frankfurter': 'panchos salchichas frankfurters',
  'chorizo-seco': 'longaniza calabresa colorado',
  'camarones': 'gambas langostinos',
  'cazon': 'tiburon',
  'gluten-trigo': 'seitan',
  'soja-texturizada': 'carne de soja',
  'lechuga-repollada': 'iceberg',
  'berza': 'kale col',
  'pimenton': 'paprika',
  'aji-molido': 'chile cayena merken',
  'curcuma': 'azafran de la tierra',
  'coriandro': 'cilantro',
  'pimienta-jamaica': 'allspice',
  'azucar-impalpable': 'glass',
  'fecula-mandioca': 'almidon tapioca',
  'maicena': 'almidon de maiz fecula',
  'polvo-hornear': 'royal levadura',
  'ciboulette': 'cebollin',
  'sal': 'cloruro',
  'salsa-soja': 'shoyu soya',
  'papas-chips': 'fritas',
  'pochoclo': 'pop palomitas pochoclo',
  'maiz-pisingallo': 'pop pochoclo palomitas',
  'bebida-cola': 'coca gaseosa refresco',
  'bebida-lima-limon': 'sprite gaseosa refresco',
  'bebida-isotonica': 'gatorade powerade',
  'bebida-energizante': 'red bull',
  'crema-avellanas': 'nutella',
  'cocoa-azucarada': 'nesquik toddy cacao cocoa',
  'mermelada': 'jalea',
  'kanikama': 'surimi',
  'grasa-cerdo': 'manteca lardo',
  'kefir': 'bulgaros',
  'pancho': 'hot dog perro caliente',
  'panqueques': 'pancakes hotcakes',
  'waffles': 'gofres',
  'lasana-carne': 'lasagna bolognesa',
  'lasana-verdura': 'lasagna',
  'pizza-pepperoni': 'calabresa',
  'fideos-cocidos': 'pasta tallarines hervidos',
  'fideos-con-queso': 'mac and cheese macarrones',
  'hamburguesa-con-queso': 'cheeseburger',
  'avena-cocida': 'porridge',
  'batido-chocolate': 'batido licuado',
  'batido-vainilla': 'batido licuado',
  'picada-cocida': 'molida',
  'ensalada-repollo': 'coleslaw',
  'papa-hervida': 'patata',
  'boniato-asado': 'batata camote boniato',
  'pak-choi': 'bok choy acelga china',
  'chips-batata': 'batata camote boniato',
  'melon-casaba': 'melao',
  'clementina': 'mandarina',
  'feijoa': 'guayaba guayabo',
  'fruta-del-conde': 'chirimoya',
  'porotos-frutilla': 'frijoles borlotti cranberry frutilla',
  'porotos-amarillos': 'frijoles canarios',
  'porotos-rosados': 'frijoles',
  'porotos-negros-lata': 'frijoles',
  'porotos-blancos-lata': 'frijoles judias alubia',
  'queso-blanco': 'coalho halloumi',
  'salchicha-ahumada': 'calabresa linguica',
  'bebida-cola-zero': 'coca light diet zero gaseosa refresco',
  'bebida-naranja': 'fanta gaseosa refresco',
  'bebida-uva': 'gaseosa refresco',
  'soda': 'sifon mineral gasificada',
  'ginebra': 'ginebra',
  'licor-crema': 'baileys',
  'licor-cafe': 'kahlua',
  'donas': 'donuts rosquillas',
  'berlinesas': 'berlinas',
  'medialuna-queso': 'croissant',
  'pan-dulce': 'panettone',
  'pan-pancho': 'hot dog',
  'papas-pay': 'palha',
  'snack-queso': 'cheetos',
  'snack-maiz': 'fandangos',
  'fideos-ramen': 'nissin lamen',
  'chile-jalapeno': 'aji picante',
  'tuna': 'chumbera nopal',
  'pomelo-chino': 'pomelo pampelmusa',
  'pescadilla': 'pescada',
  'lubina': 'robalo',
  'pasas-corinto': 'uva',
  'crema-batida': 'nata montada',
  'gomitas': 'gominolas mogul',
  'mani-chocolate': 'cacahuete',
  'salsa-mani': 'cacahuete satay',
  'mermelada-damasco': 'albaricoque',
  'damasco-lata': 'albaricoque',
  'nectar-durazno': 'melocoton',
  'nectar-damasco': 'albaricoque',
  'papa-colorada': 'patata rosada',
  'papa-blanca': 'patata',
  'lentejas-negras': 'urad',
  'obleas': 'wafer',
  'pata-pavo': 'muslo',
  'charque': 'charqui tasajo cecina',
  'alga-nori': 'sushi',
  'jugo-arandano': 'cranberry',
  'salsa-golf': 'rosada',
  'calabaza-asada': 'calabaza calabacin anco butternut',
  'mantequilla-almendras': 'mantequilla crema',
  'mantequilla-caju': 'mantequilla crema',
  'frankfurter-pollo': 'panchos salchichas frankfurters',
  'frankfurter-pavo': 'panchos salchichas frankfurters',
  'pochoclo-caramelo': 'pop pochoclo palomitas',
  'pure-tomate': 'pure pulpa salsa',
  'vainillas': 'plantillas vainillas bizcochos soletilla',
  'tapas-tarta': 'tapas masa pascualina',
  'torrijas': 'torrijas',
  'atun-al-agua': 'agua',
  'mazapan': 'almendra marzipan',
  'pan-pita': 'pita arabe sirio',
  'pan-pita-integral': 'pita arabe sirio',
  'pan-blanco': 'flauta frances',
  'picana': 'picanha tapa cuadril',
  'costilla-cerdo': 'costeleta chuleta carre',
  'chuleta-cerdo': 'costeleta chuleta',
  'leche-semidescremada': 'semidescremada',
  'queso-magro': 'magro cremoso descremado',
  'queso-dambo': 'dambo danbo semiduro maquina',
  'requeson': 'requeson cottage',
  'mandarina': 'mexerica bergamota',
  'acelga': 'penca',
  'repollo-chino': 'hakusai couve',
  'name': 'inhame',
  'malanga': 'taro cara',
  'pez-espada': 'peixe',
  'porotos-pallares': 'manteca lima',
};

/// Alimentos de [alimentos] que coinciden con [busqueda], los más parecidos
/// primero: con "sal", la sal antes que el salame y la ensalada. Sin
/// importar tildes ni el orden de las palabras, y también por los nombres
/// de otros países ("batata", "aguacate"). Sin búsqueda, todos por nombre.
List<Alimento> buscarAlimentos(Iterable<Alimento> alimentos, String busqueda, {CategoriaAlimento? categoria}) {
  final palabras = normalizar(busqueda).split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  final hallados = <(Alimento, int, String)>[];
  for (final a in alimentos) {
    if (categoria != null && CategoriaAlimento.de(a.grupo) != categoria) continue;
    final nombre = normalizar(a.nombre);
    final puntaje = _puntaje(nombre, _sinonimos[a.id] ?? '', palabras);
    if (puntaje != null) hallados.add((a, puntaje, nombre));
  }
  hallados.sort((x, y) => x.$2 != y.$2 ? x.$2.compareTo(y.$2) : x.$3.compareTo(y.$3));
  return [for (final h in hallados) h.$1];
}

/// Cuánto se aleja de lo buscado (0 es lo más cercano), o null si no es.
int? _puntaje(String nombre, String sinonimos, List<String> palabras) {
  if (palabras.isEmpty) return 0;
  final delNombre = nombre.split(RegExp(r'[^a-z0-9]+'));
  final deSinonimos = sinonimos.split(' ');
  var total = 0;
  for (final p in palabras) {
    if (delNombre.first == p) {
      total += 0;
    } else if (delNombre.first.startsWith(p)) {
      total += 1;
    } else if (delNombre.contains(p)) {
      total += 2;
    } else if (deSinonimos.contains(p)) {
      total += 3;
    } else if (delNombre.any((n) => n.startsWith(p))) {
      total += 4;
    } else if (deSinonimos.any((n) => n.startsWith(p))) {
      total += 5;
    } else if (nombre.contains(p)) {
      total += 6;
    } else {
      return null;
    }
  }
  return total;
}
