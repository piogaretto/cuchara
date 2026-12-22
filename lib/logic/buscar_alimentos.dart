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
        _ => CategoriaAlimento.otros,
      };
}

/// Otros nombres con los que se busca un alimento, en cualquiera de los tres
/// países o en el resto de América. Ya normalizados.
const _sinonimos = {
  'boniato': 'batata camote',
  'palta': 'aguacate',
  'frutillas': 'fresas',
  'durazno': 'melocoton',
  'anana': 'pina',
  'anana-lata': 'pina',
  'choclo': 'maiz elote',
  'choclo-lata': 'maiz',
  'choclo-congelado': 'maiz',
  'calabaza': 'anco zapallo coreano',
  'zapallo': 'kabutia cabutia',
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
  'mantequilla-mani': 'cacahuete crema',
  'muzzarella': 'mozzarella',
  'manteca': 'mantequilla',
  'crema-leche': 'nata',
  'pelon': 'nectarina',
  'damasco': 'albaricoque',
  'pomelo': 'toronja',
  'mandioca': 'yuca',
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
  'frankfurter': 'panchos salchichas',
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
  'pochoclo': 'pop palomitas',
  'maiz-pisingallo': 'pop pochoclo palomitas',
  'bebida-cola': 'coca gaseosa',
  'bebida-lima-limon': 'sprite gaseosa',
  'bebida-isotonica': 'gatorade powerade',
  'bebida-energizante': 'red bull',
  'crema-avellanas': 'nutella',
  'cocoa-azucarada': 'nesquik toddy cacao',
  'mermelada': 'jalea',
  'kanikama': 'surimi',
  'grasa-cerdo': 'manteca lardo',
  'kefir': 'bulgaros',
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
