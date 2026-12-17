import '../models/alimento.dart';
import '../models/ingrediente.dart';
import '../models/pais.dart';
import 'texto.dart';

/// Los pasos de una receta nombran sus ingredientes con referencias que se
/// resuelven al mostrarla, así un reemplazo (por gusto o por presupuesto)
/// cambia también el texto de la preparación:
///
/// - `{pechuga-pollo}` → "pechuga de pollo": el nombre del alimento que
///   quedó en ese lugar, en minúscula y sin lo que va entre paréntesis.
/// - `{el pechuga-pollo}` → "la pechuga de pollo". El artículo se escribe
///   siempre en masculino singular y concuerda con el alimento: `el`, `del`,
///   `al` (y `El`, `Del`, `Al` al empezar una oración); en portugués `o`,
///   `do`, `no`, `ao`, `pelo` (y `O`).
/// - `{el cebolla picado}` → "la cebolla picada": las palabras que siguen al
///   id también concuerdan (las terminadas en -o cambian de género; todas
///   suman la -s del plural).
/// - `{el gluten-trigo=seitán}` → "el seitán" mientras siga el gluten, y el
///   nombre del reemplazo si se cambió. Si el texto no tiene el género del
///   alimento, va después de una barra: `{el huevos=huevo/m}` → "el huevo"
///   (o "las claras de huevo" si se cambió).
/// - `{pechuga-pollo:cortarlo}` → "cortarla": solo las palabras, que
///   concuerdan con el alimento, sin nombrarlo (pronombres, adjetivos
///   sueltos). También con barra: `{huevos:pelarlo/m}` dice "pelarlo"
///   mientras sigan los huevos, para ir con `{el huevos=huevo/m}`.
/// - Un paso que empieza con `{si soja-texturizada}` se muestra solo si ese
///   ingrediente sigue siendo el original: es la preparación propia de ese
///   alimento (hidratar la soja), que no sirve para su reemplazo.
/// - Uno que empieza con `{sino pollo-entero}` se muestra solo si se
///   reemplazó: es cómo se prepara cualquier otro alimento del grupo en ese
///   lugar. Con pasos así, el ingrediente acepta reemplazos de todo su grupo
///   y no solo de su misma forma ([idsConPasosDeReemplazo]).
///
/// Las llaves que no nombran un ingrediente de la receta quedan como están:
/// los pasos de la comunidad son texto libre.
final RegExp referenciaEnPaso = RegExp(r'\{([^{}]+)\}');

/// Un pedazo de un paso ya resuelto.
class TramoPaso {
  const TramoPaso(this.texto, [this.estado = EstadoTramo.texto]);

  final String texto;
  final EstadoTramo estado;

  @override
  String toString() => texto;
}

enum EstadoTramo {
  /// Texto del paso, o un ingrediente que sigue como en la receta.
  texto,

  /// Un ingrediente que se cambió por otro: ya dice el nuevo.
  reemplazado,

  /// Un ingrediente que se sacó: dice el original, para tacharlo.
  quitado,
}

const _articulos = {
  'es': {
    'el': ['el', 'la', 'los', 'las'],
    'del': ['del', 'de la', 'de los', 'de las'],
    'al': ['al', 'a la', 'a los', 'a las'],
  },
  'pt': {
    'o': ['o', 'a', 'os', 'as'],
    'do': ['do', 'da', 'dos', 'das'],
    'no': ['no', 'na', 'nos', 'nas'],
    'ao': ['ao', 'à', 'aos', 'às'],
    'pelo': ['pelo', 'pela', 'pelos', 'pelas'],
  },
};

/// Una referencia leída: artículo, id del ingrediente, palabras que
/// concuerdan y el texto que reemplaza al nombre.
class ReferenciaPaso {
  ReferenciaPaso._(
    this.articulo,
    this.mayuscula,
    this.id,
    this.palabras,
    this.nombre,
    this.condicion, {
    this.generoNombre,
    this.soloPalabras = false,
    this.siReemplazado = false,
  });

  static final _id = RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$');

  /// null si el contenido de las llaves no tiene la forma de una referencia.
  static ReferenciaPaso? leer(String contenido, String idioma) {
    var resto = contenido.trim();
    final dos = resto.indexOf(':');
    if (dos > 0) {
      final id = resto.substring(0, dos).trim();
      var texto = resto.substring(dos + 1).trim();
      Genero? genero;
      final barra = texto.lastIndexOf('/');
      if (barra >= 0) {
        genero = Genero.values.asNameMap()[texto.substring(barra + 1).trim()];
        if (genero == null) return null;
        texto = texto.substring(0, barra).trim();
      }
      if (!_id.hasMatch(id) || texto.isEmpty) return null;
      return ReferenciaPaso._(null, false, id, texto.split(RegExp(r'\s+')), null, false,
          generoNombre: genero, soloPalabras: true);
    }
    String? nombre;
    Genero? generoNombre;
    final igual = resto.indexOf('=');
    if (igual >= 0) {
      nombre = resto.substring(igual + 1).trim();
      resto = resto.substring(0, igual).trim();
      final barra = nombre.lastIndexOf('/');
      if (barra >= 0) {
        generoNombre = Genero.values.asNameMap()[nombre.substring(barra + 1).trim()];
        if (generoNombre == null) return null;
        nombre = nombre.substring(0, barra).trim();
      }
      if (nombre.isEmpty) return null;
    }
    final partes = resto.split(RegExp(r'\s+'));
    if (partes.length >= 2 && (partes.first == 'si' || partes.first == 'sino') && nombre == null) {
      return partes.length == 2 && _id.hasMatch(partes[1])
          ? ReferenciaPaso._(null, false, partes[1], const [], null, true, siReemplazado: partes.first == 'sino')
          : null;
    }
    String? articulo;
    var mayuscula = false;
    final arts = _articulos[idioma] ?? _articulos['es']!;
    if (partes.length >= 2) {
      final primera = partes.first;
      final baja = primera.toLowerCase();
      if (arts.containsKey(baja) && (primera == baja || primera == _capital(baja))) {
        articulo = baja;
        mayuscula = primera != baja;
        partes.removeAt(0);
      }
    }
    final id = partes.removeAt(0);
    if (!_id.hasMatch(id)) return null;
    return ReferenciaPaso._(articulo, mayuscula, id, partes, nombre, false, generoNombre: generoNombre);
  }

  final String? articulo;
  final bool mayuscula;
  final String id;
  final List<String> palabras;
  final String? nombre;

  /// `{si id}` o `{sino id}`: no se escribe, decide si el paso se muestra.
  final bool condicion;

  /// `{sino id}`: el paso va solo si el ingrediente se reemplazó.
  final bool siReemplazado;

  /// El género de [nombre], si no es el del alimento.
  final Genero? generoNombre;

  /// `{id:palabras}`: se escriben las palabras, sin el nombre.
  final bool soloPalabras;

  /// Si se escribe resaltado cuando el alimento se reemplazó.
  bool get nombra => !soloPalabras;

  String escribir(Alimento alimento, String idioma, {bool original = true}) {
    final conNombre = original && nombre != null;
    final genero = original ? generoNombre ?? alimento.genero : alimento.genero;
    final partes = [
      if (articulo != null) (_articulos[idioma] ?? _articulos['es']!)[articulo]![genero.index],
      if (!soloPalabras) conNombre ? nombre! : minuscula(alimento.nombre),
      for (final p in palabras) concordar(p, genero),
    ];
    final texto = partes.join(' ');
    return mayuscula ? _capital(texto) : texto;
  }
}

/// [palabra] escrita en masculino singular, llevada a [genero].
String concordar(String palabra, Genero genero) {
  final femenino = genero == Genero.f || genero == Genero.fp;
  final plural = genero == Genero.mp || genero == Genero.fp;
  var p = palabra;
  if (femenino && p.endsWith('o')) p = '${p.substring(0, p.length - 1)}a';
  if (plural) p = RegExp(r'[aeiouáéíóú]$').hasMatch(p) ? '${p}s' : '${p}es';
  return p;
}

String _capital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// [paso] con sus referencias resueltas contra [ingredientes] (los de la
/// receta como se va a cocinar) y [quitados] (los que se sacaron). null si
/// el paso no corresponde porque su `{si …}` cambió.
List<TramoPaso>? resolverPaso(
  String paso,
  List<Ingrediente> ingredientes, {
  Iterable<Ingrediente> quitados = const [],
  String? idioma,
}) {
  final lengua = idioma ?? paisActual.idioma;
  final tramos = <TramoPaso>[];
  var desde = 0;
  void texto(String t) {
    if (t.isEmpty) return;
    if (tramos.isNotEmpty && tramos.last.estado == EstadoTramo.texto) {
      tramos.last = TramoPaso(tramos.last.texto + t);
    } else {
      tramos.add(TramoPaso(t));
    }
  }

  Ingrediente? buscar(String id, Iterable<Ingrediente> lista) {
    for (final i in lista) {
      if (i.origen.id == id) return i;
    }
    return null;
  }

  for (final m in referenciaEnPaso.allMatches(paso)) {
    final ref = ReferenciaPaso.leer(m.group(1)!, lengua);
    final ing = ref == null ? null : buscar(ref.id, ingredientes);
    final quitado = ref == null || ing != null ? null : buscar(ref.id, quitados);
    if (ref == null || (ing == null && quitado == null)) {
      texto(paso.substring(desde, m.end));
      desde = m.end;
      continue;
    }
    texto(paso.substring(desde, m.start));
    desde = m.end;
    if (ref.condicion) {
      final reemplazado = ing != null && ing.reemplazado;
      final original = ing != null && !ing.reemplazado;
      if (ref.siReemplazado ? !reemplazado : !original) return null;
      continue;
    }
    if (ing != null) {
      final t = ref.escribir(ing.alimento, lengua, original: !ing.reemplazado);
      if (ing.reemplazado && ref.nombra) {
        tramos.add(TramoPaso(t, EstadoTramo.reemplazado));
      } else {
        texto(t);
      }
    } else {
      final t = ref.escribir(quitado!.origen, lengua);
      if (ref.nombra) {
        tramos.add(TramoPaso(t, EstadoTramo.quitado));
      } else {
        texto(t);
      }
    }
  }
  texto(paso.substring(desde));
  // Un paso que empezaba con {si …} deja un espacio adelante.
  if (tramos.isNotEmpty && tramos.first.estado == EstadoTramo.texto) {
    tramos.first = TramoPaso(tramos.first.texto.trimLeft());
  }
  return tramos.where((t) => t.texto.isNotEmpty).toList();
}

/// Los pasos de la receta, resueltos; sin los que no corresponden.
List<List<TramoPaso>> resolverPasos(
  List<String> pasos,
  List<Ingrediente> ingredientes, {
  Iterable<Ingrediente> quitados = const [],
  String? idioma,
}) => [
      for (final p in pasos)
        ?resolverPaso(p, ingredientes, quitados: quitados, idioma: idioma),
    ];

/// Los ingredientes que tienen pasos propios para cuando se reemplazan
/// (`{sino id}`).
Set<String> idsConPasosDeReemplazo(List<String> pasos) => {
      for (final p in pasos)
        for (final m in RegExp(r'\{sino ([a-z0-9-]+)\}').allMatches(p)) m.group(1)!,
    };

/// El paso como texto plano.
String textoDePaso(List<TramoPaso> tramos) => tramos.map((t) => t.texto).join();
