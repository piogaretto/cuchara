import '../l10n/traducir.dart';
import '../models/alimento.dart';
import 'analisis_dia.dart';
import 'presupuesto.dart';
import 'texto.dart';

/// Dónde se busca cada cosa en el súper, para recorrerlo una sola vez.
enum Pasillo {
  verduleria,
  carnes,
  lacteos,
  almacen,
  otros;

  String get etiqueta => switch (this) {
    Pasillo.verduleria => 'Verdulería'.tr,
    Pasillo.carnes => 'Carnes, pescado y huevos'.tr,
    Pasillo.lacteos => 'Lácteos'.tr,
    Pasillo.almacen => 'Almacén'.tr,
    Pasillo.otros => 'Otros'.tr,
  };

  static Pasillo de(String grupo) => switch (grupo) {
    'verdura-acompanamiento' ||
    'verdura-cruda' ||
    'hoja-verde' ||
    'fruta' ||
    'tuberculo' ||
    'aromatico' ||
    'palta' => Pasillo.verduleria,
    'proteina-principal' || 'marisco' || 'achura' || 'fiambre' || 'huevo' => Pasillo.carnes,
    'leche' || 'yogur' || 'queso' || 'crema' || 'grasa' || 'untable' => Pasillo.lacteos,
    'cereal' ||
    'legumbre' ||
    'pan' ||
    'aceite' ||
    'harina' ||
    'fruto-seco' ||
    'semillas' ||
    'copos-desayuno' ||
    'crocante' ||
    'endulzante' ||
    'cacao' ||
    'espesante' ||
    'gelificante' ||
    'saborizante' ||
    'leche-en-polvo' ||
    'legumbre-cocida' ||
    'conserva' ||
    'tomate-conserva' ||
    'fruta-seca' ||
    'dulce' ||
    'bebida' ||
    'condimento' ||
    'leudante' ||
    'galletita-dulce' ||
    'masa' ||
    'snack' ||
    'cocido' ||
    'plato-listo' ||
    'harina-proteica' => Pasillo.almacen,
    _ => Pasillo.otros,
  };
}

/// Grupos que no se compran: el agua sale de la canilla.
const _noSeCompran = {'agua'};

/// Gramos que pesa un huevo sin cáscara, para decir cuántos llevar.
const gramosPorHuevo = 50.0;

/// Un renglón de la lista: cuánto llevar de un alimento y cuánto cuesta.
class ItemCompra {
  const ItemCompra(this.alimento, this.cantidad, {this.dias = 1});

  final Alimento alimento;

  /// En la unidad del alimento (g o ml), ya redondeada para comprar.
  final double cantidad;

  Pasillo get pasillo => Pasillo.de(alimento.grupo);

  /// 0 si el alimento no tiene precio.
  double get costo => alimento.costoPara(cantidad);

  bool get tienePrecio => alimento.precioPorKg != null;

  /// Para cuántos días es la compra.
  final int dias;

  /// Cuánto dura desde que se compra.
  Duracion get duracion => duracionDe(alimento);

  /// Si se echa a perder antes de terminar los [dias] de la compra.
  bool get venceAntes => duracion.dias < dias;

  /// Cuántas veces conviene comprarlo para que no se eche a perder.
  int get veces => venceAntes ? (dias / duracion.dias).ceil() : 1;

  /// Lo que se lleva cada vez, si se compra por partes.
  String get cantidadPorVez => ItemCompra(alimento, redondearCompra(cantidad / veces)).cantidadTexto;

  /// Qué hacer con lo que vence antes, o null si aguanta toda la compra.
  String? get aviso {
    if (!venceAntes) return null;
    final d = duracion.dias;
    final dura = d == 1 ? 'Dura 1 día'.tr : 'Dura unos $d días'.tr;
    if (duracion.freezer) return '$dura. Freezá lo que no uses enseguida.'.tr;
    return '$dura. Comprá $cantidadPorVez cada $d días.'.tr;
  }

  /// "750 g", "1,2 kg", "500 ml", "1,5 l"; los huevos, en unidades.
  String get cantidadTexto {
    if (alimento.id == 'huevos') {
      final n = (cantidad / gramosPorHuevo).ceil();
      return n == 1 ? '1 huevo'.tr : '$n huevos'.tr;
    }
    return medida(cantidad, alimento.unidad);
  }
}

/// "750 g", "1,2 kg", "500 ml", "1,5 l".
String medida(double cantidad, String unidad) {
  if (cantidad >= 1000) return '${cantidadLegible(cantidad / 1000)} ${unidad == 'ml' ? 'l' : 'kg'}';
  return '${cantidadLegible(cantidad)} $unidad';
}

/// Redondea hacia arriba a algo que se pueda pedir: de a 5 g hasta 100 g,
/// de a 10 g hasta 1 kg y de a 50 g de ahí para arriba.
double redondearCompra(double cantidad) {
  final paso = cantidad <= 100
      ? 5.0
      : cantidad <= 1000
      ? 10.0
      : 50.0;
  return (cantidad / paso - 1e-9).ceil() * paso;
}

/// Junta lo que piden todas las comidas del día, por alimento, para [dias]
/// días iguales. Lo que [yaComidas] tiene de hoy no se compra para hoy, pero
/// sí para los días que siguen. Ordenada por pasillo y, dentro de cada uno,
/// por nombre.
/// Con [planificados], las [comidas] ya son las de todos esos días (lo que se
/// planificó para cada uno) y no se repiten.
List<ItemCompra> armarListaCompras(
  Iterable<List<Consumo>> comidas, {
  Iterable<List<Consumo>> yaComidas = const [],
  int dias = 1,
  bool planificados = false,
}) {
  final total = <String, double>{};
  final alimentos = <String, Alimento>{};
  void sumar(Iterable<List<Consumo>> lista, int veces) {
    if (veces <= 0) return;
    for (final c in lista.expand((c) => c)) {
      if (_noSeCompran.contains(c.alimento.grupo) || c.cantidad <= 0) continue;
      total[c.alimento.id] = (total[c.alimento.id] ?? 0) + c.cantidad * veces;
      alimentos[c.alimento.id] = c.alimento;
    }
  }

  sumar(comidas, planificados ? 1 : dias);
  sumar(yaComidas, planificados ? 0 : dias - 1);
  final items = [
    for (final e in total.entries) ItemCompra(alimentos[e.key]!, redondearCompra(e.value), dias: dias),
  ];
  items.sort((a, b) {
    final p = a.pasillo.index.compareTo(b.pasillo.index);
    return p != 0 ? p : a.alimento.nombre.compareTo(b.alimento.nombre);
  });
  return items;
}

/// La lista como texto, para mandarla por WhatsApp o pegarla en notas.
/// Sin lo que ya se tiene.
String listaComoTexto(List<ItemCompra> items, {Set<String> tengo = const {}}) {
  final faltan = items.where((i) => !tengo.contains(i.alimento.id)).toList();
  final b = StringBuffer('Lista de compras'.tr);
  for (final p in Pasillo.values) {
    final delPasillo = faltan.where((i) => i.pasillo == p);
    if (delPasillo.isEmpty) continue;
    b.write('\n\n${p.etiqueta}');
    for (final i in delPasillo) {
      b.write('\n• ${i.alimento.nombre}: ${i.cantidadTexto}');
      if (i.aviso != null) b.write(' (${i.aviso})');
    }
  }
  final total = faltan.fold<double>(0, (s, i) => s + i.costo);
  if (total > 0) b.write('\n\n${'Total aproximado: ${pesos(total)}'.tr}');
  return b.toString();
}

/// Cuánto dura un alimento desde que se compra, guardado como corresponde
/// (heladera lo fresco, alacena lo seco), y si se puede freezar.
class Duracion {
  const Duracion(this.dias, {this.freezer = false});

  final int dias;
  final bool freezer;
}

/// Lo seco del almacén, las conservas y los polvos: no vencen en un mes.
const _larga = Duracion(180);

/// Un corte entero de carne en la heladera.
const _carneFresca = Duracion(3, freezer: true);

/// Valores aproximados para un alimento fresco comprado en el súper.
const _porAlimento = {
  'pechuga-pollo': Duracion(2, freezer: true),
  'pechuga-pavo': Duracion(2, freezer: true),
  'muslo-pollo': Duracion(2, freezer: true),
  'pollo-entero': Duracion(2, freezer: true),
  'merluza': Duracion(2, freezer: true),
  'bacalao': Duracion(2, freezer: true),
  'salmon': Duracion(2, freezer: true),
  'carne-picada-magra': Duracion(2, freezer: true),
  'carne-picada-comun': Duracion(2, freezer: true),
  'lomo-cerdo': Duracion(3, freezer: true),
  'tofu-firme': Duracion(7, freezer: true),
  'tempeh': Duracion(10, freezer: true),
  'papa': Duracion(30),
  'boniato': Duracion(21),
  'zapallo': Duracion(30),
  'brocoli': Duracion(5),
  'coliflor': Duracion(7),
  'zapallito': Duracion(7),
  'chauchas': Duracion(5),
  'zanahoria': Duracion(21),
  'morron-rojo': Duracion(7),
  'champinones': Duracion(5),
  'repollo': Duracion(21),
  'choclo': Duracion(3, freezer: true),
  'remolacha': Duracion(21),
  'tomate': Duracion(7),
  'cebolla': Duracion(30),
  'lechuga': Duracion(7),
  'rucula': Duracion(3),
  'banana': Duracion(5),
  'manzana': Duracion(30),
  'pera': Duracion(7),
  'naranja': Duracion(21),
  'mandarina': Duracion(14),
  'frutillas': Duracion(3, freezer: true),
  'arandanos': Duracion(7, freezer: true),
  'durazno': Duracion(5),
  'palta': Duracion(5),
  'claras': Duracion(7),
  'ricota-magra': Duracion(7),
  'requeson': Duracion(7),
  'queso-cabra': Duracion(10),
  'pan-blanco': Duracion(2, freezer: true),
  'galletas-arroz': _larga,
  'pan-rallado': _larga,
  'bebida-soja': _larga,
  'bebida-almendras': _larga,
  'bebida-arroz': _larga,
  'lomo-vacuno': _carneFresca,
  'cuadril': _carneFresca,
  'nalga': _carneFresca,
  'bife-angosto': _carneFresca,
  'vacio': _carneFresca,
  'aguja': _carneFresca,
  'osobuco': _carneFresca,
  'asado-de-tira': _carneFresca,
  'bondiola': _carneFresca,
  'costilla-cerdo': _carneFresca,
  'cordero': _carneFresca,
  'carne-picada-cerdo': Duracion(2, freezer: true),
  'carne-picada-pollo': Duracion(2, freezer: true),
  'pata-pollo': Duracion(2, freezer: true),
  'alitas-pollo': Duracion(2, freezer: true),
  'tilapia': Duracion(2, freezer: true),
  'trucha': Duracion(2, freezer: true),
  'lenguado': Duracion(2, freezer: true),
  'corvina': Duracion(2, freezer: true),
  'atun-fresco': Duracion(2, freezer: true),
  'cazon': Duracion(2, freezer: true),
  'tofu-blando': Duracion(5),
  'arvejas-congeladas': _larga,
  'mandioca': Duracion(5, freezer: true),
  'calabaza': Duracion(30),
  'name': Duracion(21),
  'esparragos': Duracion(4, freezer: true),
  'repollo-colorado': Duracion(21),
  'portobello': Duracion(5),
  'girgolas': Duracion(5),
  'shiitake': Duracion(7),
  'nabo': Duracion(14),
  'apio': Duracion(14),
  'puerro': Duracion(10, freezer: true),
  'brotes-soja': Duracion(3),
  'berro': Duracion(3),
  'anana': Duracion(5, freezer: true),
  'mango': Duracion(5, freezer: true),
  'papaya': Duracion(5, freezer: true),
  'kiwi': Duracion(14),
  'granada': Duracion(21),
  'membrillo': Duracion(21),
  'pomelo': Duracion(21),
  'limon': Duracion(21),
  'lima': Duracion(21),
  'cerezas': Duracion(5, freezer: true),
  'frambuesas': Duracion(2, freezer: true),
  'moras': Duracion(2, freezer: true),
  'acerola': Duracion(3, freezer: true),
  'higo': Duracion(3),
  'coco-fresco': Duracion(5, freezer: true),
  'hummus': Duracion(7),
  'queso-parmesano': Duracion(60),
  'queso-crema': Duracion(14),
  'queso-crema-light': Duracion(14),
  'ricota-entera': Duracion(7),
  'queso-brie': Duracion(10),
  'queso-feta': Duracion(10),
  'galletitas-agua': _larga,
  'tostadas': _larga,
  'medialuna': Duracion(2, freezer: true),
  'ajo': Duracion(60),
  'jengibre': Duracion(21, freezer: true),
  'jugo-naranja': Duracion(2),
  'cafe': _larga,
  'peceto': _carneFresca,
  'bola-de-lomo': _carneFresca,
  'bife-ancho': _carneFresca,
  'colita-cuadril': _carneFresca,
  'picana': _carneFresca,
  'entrana': _carneFresca,
  'paleta-vacuna': _carneFresca,
  'roast-beef': _carneFresca,
  'falda': _carneFresca,
  'solomillo-cerdo': _carneFresca,
  'paleta-cerdo': _carneFresca,
  'pierna-cerdo': _carneFresca,
  'conejo': _carneFresca,
  'cordero-picado': Duracion(2, freezer: true),
  'pato': Duracion(2, freezer: true),
  'pavo-entero': Duracion(2, freezer: true),
  'caballa-fresca': Duracion(2, freezer: true),
  'pez-espada': Duracion(2, freezer: true),
  'lisa': Duracion(2, freezer: true),
  'mero': Duracion(2, freezer: true),
  'bagre': Duracion(2, freezer: true),
  'pejerrey': Duracion(2, freezer: true),
  'pan-frances': Duracion(2, freezer: true),
  'bagel': Duracion(2, freezer: true),
  'nuggets-pollo': _larga,
  'medallon-pollo': _larga,
  'espinaca-congelada': _larga,
  'brocoli-congelado': _larga,
  'choclo-congelado': _larga,
  'verduras-congeladas': _larga,
  'papas-fritas-congeladas': _larga,
  'pure-instantaneo': _larga,
  'hongos-secos': _larga,
  'leche-evaporada': _larga,
  'durazno-lata': _larga,
  'anana-lata': _larga,
  'coctel-frutas': _larga,
  'pure-manzana': _larga,
  'galletas-integrales': _larga,
  'salmon-ahumado': Duracion(14),
  'apio-nabo': Duracion(14),
  'chirivia': Duracion(14),
  'colinabo': Duracion(14),
  'bacalao-salado': Duracion(60),
  'queso-romano': Duracion(60),
  'tofu-frito': Duracion(7),
  'yemas': Duracion(7),
  'leche-chocolatada': Duracion(7),
  'kanikama': Duracion(7),
  'jugo-tomate': Duracion(7),
  'falafel': Duracion(5, freezer: true),
  'ostras': Duracion(5, freezer: true),
  'platano-macho': Duracion(5, freezer: true),
  'litchi': Duracion(5, freezer: true),
  'guanabana': Duracion(5, freezer: true),
  'chirimoya': Duracion(5, freezer: true),
  'malanga': Duracion(21),
  'arandano-rojo': Duracion(21),
  'quinoto': Duracion(21),
  'manzana-verde': Duracion(30),
  'tamarindo': _larga,
  'brotes-alfalfa': Duracion(3),
  'brotes-lentejas': Duracion(3),
  'verdolaga': Duracion(3),
  'pitanga': Duracion(3),
  'arvejas-frescas': Duracion(3),
  'jugo-pomelo': Duracion(2),
  'jugo-limon': Duracion(2),
  'pasta-fresca': Duracion(2),
  'queso-fresco': Duracion(5),
  'bizcochuelo': Duracion(5),
  'masa-hojaldre': Duracion(30, freezer: true),
  'masa-filo': Duracion(30, freezer: true),
  'tapas-tarta': Duracion(30, freezer: true),
  'levadura-fresca': Duracion(21, freezer: true),
  'kimchi': Duracion(21),
  'pepperoni': Duracion(21),
  'leberwurst': Duracion(21),
  'queso-camembert': Duracion(10),
  'te-verde': _larga,
  'porotos-refritos': _larga,
  'ternera-pulpa': _carneFresca,
  'chuleta-cerdo': _carneFresca,
  'cabrito': _carneFresca,
  'bufalo': _carneFresca,
  'carne-picada-especial': Duracion(2, freezer: true),
  'pavo-picado': Duracion(2, freezer: true),
  'pata-pavo': Duracion(2, freezer: true),
  'pollo-garron': Duracion(2, freezer: true),
  'codorniz': Duracion(2, freezer: true),
  'ganso': Duracion(2, freezer: true),
  'anchoita-fresca': Duracion(2, freezer: true),
  'dorado-mar': Duracion(2, freezer: true),
  'fletan': Duracion(2, freezer: true),
  'arenque': Duracion(2, freezer: true),
  'anguila': Duracion(2, freezer: true),
  'carpa': Duracion(2, freezer: true),
  'rape': Duracion(2, freezer: true),
  'abadejo': Duracion(2, freezer: true),
  'lubina': Duracion(2, freezer: true),
  'pescadilla': Duracion(2, freezer: true),
  'pargo': Duracion(2, freezer: true),
  'besugo': Duracion(2, freezer: true),
  'salmon-rosado': Duracion(2, freezer: true),
  'bonito': Duracion(2, freezer: true),
  'pez-limon': Duracion(2, freezer: true),
  'anchoa-banco': Duracion(2, freezer: true),
  'almejas-lata': _larga,
  'cangrejo-lata': _larga,
  'caviar': _larga,
  'corned-beef': _larga,
  'salchicha-viena-lata': _larga,
  'foie-gras': _larga,
  'huevo-polvo': _larga,
  'espinaca-lata': _larga,
  'papa-lata': _larga,
  'rambutan': _larga,
  'mangostan': _larga,
  'damasco-lata': _larga,
  'peras-lata': _larga,
  'ciruelas-lata': _larga,
  'cerezas-lata': _larga,
  'bebida-almendras-chocolate': _larga,
  'grisines': _larga,
  'crutones': _larga,
  'galletas-centeno': _larga,
  'galletas-maiz': _larga,
  'manteca-cacao': _larga,
  'grasa-vegetal': _larga,
  'castanas-agua': _larga,
  'repollo-crespo': Duracion(21),
  'daikon': Duracion(14),
  'raiz-loto': Duracion(14),
  'topinambur': Duracion(14),
  'zanahoria-baby': Duracion(14),
  'manzana-gala': Duracion(30),
  'manzana-fuji': Duracion(30),
  'pera-asiatica': Duracion(14),
  'clementina': Duracion(14),
  'pomelo-chino': Duracion(21),
  'melon-casaba': Duracion(10),
  'zapallo-espagueti': Duracion(30),
  'brotes-soja-grano': Duracion(3),
  'flores-zapallo': Duracion(2),
  'canonigos': Duracion(3),
  'mora-morera': Duracion(2),
  'habas-frescas': Duracion(4),
  'jugo-mandarina': Duracion(2),
  'queso-blanco': Duracion(10),
  'queso-cottage-entero': Duracion(7),
  'queso-parmesano-rallado': Duracion(30),
  'queso-cabra-duro': Duracion(60),
  'pasta-fresca-espinaca': Duracion(2),
  'salame-italiano': Duracion(21),
  'cebolla-dulce': Duracion(21),
  'grosella-negra': Duracion(5, freezer: true),
  'fruta-del-conde': Duracion(5, freezer: true),
  'feijoa': Duracion(5, freezer: true),
  'tapas-gyoza': Duracion(30, freezer: true),
  'arenque-escabeche': Duracion(14),
  'charque': Duracion(60),
  'albondigas-vegetales': _larga,
};

const _porGrupo = {
  'proteina-principal': _larga, // soja texturizada, gluten, atún en lata
  'hoja-verde': Duracion(5),
  'verdura-acompanamiento': Duracion(7),
  'verdura-cruda': Duracion(7),
  'fruta': Duracion(7),
  'leche': Duracion(7),
  'yogur': Duracion(14),
  'queso': Duracion(21),
  'huevo': Duracion(28),
  'pan': Duracion(7, freezer: true),
  'untable': Duracion(90),
  'marisco': Duracion(2, freezer: true),
  'achura': Duracion(2, freezer: true),
  'fiambre': Duracion(5, freezer: true),
  'aromatico': Duracion(7, freezer: true),
  'crema': Duracion(14),
  'grasa': Duracion(60, freezer: true),
  'cocido': Duracion(3, freezer: true),
  'plato-listo': Duracion(3, freezer: true),
};

Duracion duracionDe(Alimento a) => _porAlimento[a.id] ?? _porGrupo[a.grupo] ?? _larga;
