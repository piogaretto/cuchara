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
    'palta' => Pasillo.verduleria,
    'proteina-principal' || 'huevo' => Pasillo.carnes,
    'leche' || 'yogur' || 'queso' || 'untable' => Pasillo.lacteos,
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
  const ItemCompra(this.alimento, this.cantidad);

  final Alimento alimento;

  /// En la unidad del alimento (g o ml), ya redondeada para comprar.
  final double cantidad;

  Pasillo get pasillo => Pasillo.de(alimento.grupo);

  /// 0 si el alimento no tiene precio.
  double get costo => alimento.costoPara(cantidad);

  bool get tienePrecio => alimento.precioPorKg != null;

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
/// días iguales. Ordenada por pasillo y, dentro de cada uno, por nombre.
List<ItemCompra> armarListaCompras(Iterable<List<Consumo>> comidas, {int dias = 1}) {
  final total = <String, double>{};
  final alimentos = <String, Alimento>{};
  for (final c in comidas.expand((c) => c)) {
    if (_noSeCompran.contains(c.alimento.grupo) || c.cantidad <= 0) continue;
    total[c.alimento.id] = (total[c.alimento.id] ?? 0) + c.cantidad;
    alimentos[c.alimento.id] = c.alimento;
  }
  final items = [for (final e in total.entries) ItemCompra(alimentos[e.key]!, redondearCompra(e.value * dias))];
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
    }
  }
  final total = faltan.fold<double>(0, (s, i) => s + i.costo);
  if (total > 0) b.write('\n\n${'Total aproximado: ${pesos(total)}'.tr}');
  return b.toString();
}
