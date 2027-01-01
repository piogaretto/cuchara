import '../models/alimento.dart';
import '../models/ingrediente.dart';
import '../models/pais.dart';
import 'cantidades_pasos.dart';
import 'escalar_pasos.dart';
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
///   lugar. Con `{sino pollo-entero:pieza,picada}`, solo si el reemplazo es
///   de una de esas formas ([Alimento.forma]).
/// - Uno que empieza con `{si pechuga-pollo:picada}` se muestra si el
///   alimento que quedó en ese lugar (el original o su reemplazo) es de esa
///   forma: así la receta trae su técnica para una pieza (`{si
///   pechuga-pollo:pieza}`, a la plancha) y otra para carne picada o soja
///   (dorarla desgranándola).
/// - `{tiempo arroz-blanco=15 minutos}` → "15 minutos", o el tiempo que
///   corresponde al reemplazo en proporción a su cocción
///   ([Alimento.coccion]): "30 minutos" con arroz integral.
///
/// Un ingrediente se reemplaza solo por alimentos de su grupo y de una forma
/// que la receta sabe cocinar ([formasAdmitidas]). Cuando entra uno que se
/// prepara antes (soja que se hidrata, gluten que se hace seitán) o una pieza
/// donde la receta usaba carne picada, la app suma sola ese paso
/// ([resolverPasos]).
///
/// Las llaves que no nombran un ingrediente de la receta quedan como están:
/// los pasos de la comunidad son texto libre.
final RegExp referenciaEnPaso = RegExp(r'\{([^{}]+)\}');

/// El `{si …}` o `{sino …}` con que empieza un paso condicional.
final RegExp referenciaCondicional = RegExp(r'^\{(si|sino) [a-z0-9-]+(:[a-z,-]+)?\}\s*');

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

  /// Cuánto va de lo que se acaba de nombrar: " (80 g)".
  cantidad,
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
    this.formas,
    this.esTiempo = false,
  });

  static final _id = RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$');

  /// null si el contenido de las llaves no tiene la forma de una referencia.
  static ReferenciaPaso? leer(String contenido, String idioma) {
    var resto = contenido.trim();
    final cond = RegExp(r'^(si|sino) ([a-z0-9]+(?:-[a-z0-9]+)*)(?::([a-z-]+(?:,[a-z-]+)*))?$').firstMatch(resto);
    if (cond != null) {
      return ReferenciaPaso._(null, false, cond.group(2)!, const [], null, true,
          siReemplazado: cond.group(1) == 'sino', formas: cond.group(3)?.split(',').toSet());
    }
    final tiempo = RegExp(r'^tiempo ([a-z0-9]+(?:-[a-z0-9]+)*)=(.+)$').firstMatch(resto);
    if (tiempo != null) {
      return ReferenciaPaso._(null, false, tiempo.group(1)!, const [], tiempo.group(2)!.trim(), false,
          soloPalabras: true, esTiempo: true);
    }
    if (resto.startsWith('si ') || resto.startsWith('sino ') || resto.startsWith('tiempo ')) return null;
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

  /// `{si id:picada,pieza}`: el paso va solo si el alimento que quedó en ese
  /// lugar es de una de esas formas (el original o un reemplazo).
  final Set<String>? formas;

  /// `{tiempo id=15 minutos}`: el tiempo de cocción del original, o el del
  /// reemplazo ([Alimento.coccion]).
  final bool esTiempo;

  /// El género de [nombre], si no es el del alimento.
  final Genero? generoNombre;

  /// `{id:palabras}`: se escriben las palabras, sin el nombre.
  final bool soloPalabras;

  /// Si se escribe resaltado cuando el alimento se reemplazó.
  bool get nombra => !soloPalabras;

  String escribir(Alimento alimento, String idioma, {bool original = true}) {
    final listo = original ? null : _comoQueda[alimento.id]?[idioma];
    final conNombre = original && nombre != null;
    final genero = original ? generoNombre ?? alimento.genero : listo?.$2 ?? alimento.genero;
    final partes = [
      if (articulo != null) (_articulos[idioma] ?? _articulos['es']!)[articulo]![genero.index],
      if (!soloPalabras) conNombre ? nombre! : listo?.$1 ?? minuscula(alimento.nombre),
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
  CantidadesEnPasos? cantidades,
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

  // La cantidad espera a las palabras que siguen al nombre: "los garbanzos
  // hervidos (80 g)".
  (String, String)? pendiente;
  void escribirPendiente() {
    final c = pendiente?.$2;
    pendiente = null;
    if (c == null) return;
    final sigue = _aclaracion.firstMatch(paso.substring(desde));
    if (sigue == null) {
      tramos.add(TramoPaso(' ($c)', EstadoTramo.cantidad));
    } else if (!_conPeso.hasMatch(sigue.group(0)!)) {
      // "El tomate (sin la piel)" → "el tomate (4 medianos, sin la piel)".
      tramos.add(TramoPaso(' ($c', EstadoTramo.cantidad));
      texto(', ');
      desde += 2;
    }
    // Si no, el paso ya trae su cantidad: "(40 g por persona)".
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
      final formas = ref.formas;
      final va = formas != null
          ? ing != null && formas.contains(ing.alimento.forma) && (!ref.siReemplazado || reemplazado)
          : ref.siReemplazado
              ? reemplazado
              : original;
      if (!va) return null;
      continue;
    }
    if (ref.esTiempo) {
      texto(ing == null ? ref.nombre! : tiempoPara(ref.nombre!, ing));
      continue;
    }
    if (ing != null) {
      final t = ref.escribir(ing.alimento, lengua, original: !ing.reemplazado);
      if (ing.reemplazado && ref.nombra) {
        tramos.add(TramoPaso(t, EstadoTramo.reemplazado));
      } else {
        texto(t);
      }
      final despues = paso.substring(m.end);
      // El seitán no pesa lo que el gluten con que se hace.
      if (cantidades != null && ref.nombra && !_esPreparado(ref, ing)) {
        final c = cantidades.para(ing,
            antes: paso.substring(0, m.start), despues: despues, deParte: ref.articulo == 'del' || ref.articulo == 'do');
        if (c != null) pendiente = (ref.id, c);
      }
      if (pendiente != null && !despues.startsWith(' {${pendiente!.$1}:')) escribirPendiente();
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

/// Un paréntesis pegado al ingrediente, y si dice cuánto pesa.
final _aclaracion = RegExp(r'^ \([^)]*\)?');
final _conPeso = RegExp(r'\d (g|ml)\b');

/// Si el paso nombra lo que se hizo con el alimento y no el alimento.
bool _esPreparado(ReferenciaPaso ref, Ingrediente ing) =>
    _comoQueda.containsKey(ing.alimento.id) &&
    (ing.reemplazado || _comoQueda[ing.alimento.id]!.values.any((n) => n.$1 == ref.nombre));

/// Pasos que la app suma sola cuando un alimento entra en lugar de otro que
/// se cocina distinto, por forma original y forma nueva: una pechuga en una
/// receta pensada para carne picada o soja se pica antes de empezar.
const _pasosDeCambio = {
  ('picada', 'pieza'): {
    'es': 'Picar {el ID} bien chico con cuchillo o procesadora antes de empezar.',
    'pt': 'Pique {o ID} bem miudinho na faca ou no processador antes de começar.',
  },
};

/// Lo que hay que hacer antes con un alimento que entra como reemplazo y no
/// se cocina tal como se compra: la soja se hidrata y el gluten se vuelve
/// seitán. Va antes del primer paso que lo usa.
const _preparacion = {
  'soja-texturizada': {
    'es': 'Hidratar {el ID} 10 minutos en caldo caliente y {ID:escurrirlo} apretando bien.',
    'pt': 'Hidrate {o ID} por 10 minutos em caldo quente e escorra apertando bem.',
  },
  'gluten-trigo': {
    'es': 'Para el seitán: mezclar el gluten de trigo con el mismo peso de caldo y amasar '
        '2 minutos. Formar un cilindro, hervirlo 30 minutos en caldo y dejarlo enfriar.',
    'pt': 'Para o seitan: misture o glúten de trigo com o mesmo peso de caldo e sove por '
        '2 minutos. Modele um cilindro, cozinhe por 30 minutos no caldo e deixe esfriar.',
  },
};

/// Cómo se llama en los pasos un alimento que entra como reemplazo, cuando no
/// es como se compra: el gluten de trigo ya preparado es seitán.
const _comoQueda = {
  'gluten-trigo': {'es': ('seitán', Genero.m), 'pt': ('seitan', Genero.m)},
};

/// [tiempo] ("15 minutos", lo que la receta dice para el original) llevado
/// al alimento que quedó, en proporción a sus tiempos de hervor: 15 minutos
/// de arroz blanco son 30 de arroz integral.
String tiempoPara(String tiempo, Ingrediente ing) {
  final antes = ing.origen.coccion, ahora = ing.alimento.coccion;
  final m = RegExp(r'\d+').firstMatch(tiempo);
  if (!ing.reemplazado || antes == null || ahora == null || m == null) return tiempo;
  final v = int.parse(m.group(0)!) * ahora / antes;
  final r = v >= 20 ? (v / 5).round() * 5 : v.round().clamp(1, 1000);
  return tiempo.replaceRange(m.start, m.end, '$r');
}

/// Los pasos de la receta, resueltos; sin los que no corresponden y con los
/// que suma un cambio de forma ([_pasosDeCambio]) antes del primero que usa
/// ese ingrediente. Con [cantidadDe], cada paso dice además cuánto va de cada
/// ingrediente ([CantidadesEnPasos]). [factor], las porciones que se cocinan
/// sobre las que rinde la receta, lleva a esa medida lo que el texto dice
/// para la receta entera ([escalarPaso]).
List<List<TramoPaso>> resolverPasos(
  List<String> pasos,
  List<Ingrediente> ingredientes, {
  Iterable<Ingrediente> quitados = const [],
  String? idioma,
  CantidadDe? cantidadDe,
  double factor = 1,
}) {
  final lengua = idioma ?? paisActual.idioma;
  final cantidades = cantidadDe == null ? null : CantidadesEnPasos(cantidadDe);
  final extra = <int, List<String>>{};
  for (final i in ingredientes) {
    if (!i.reemplazado) continue;
    final moldes = [
      ?_preparacion[i.alimento.id]?[lengua],
      ?_pasosDeCambio[(i.origen.forma, i.alimento.forma)]?[lengua],
    ];
    if (moldes.isEmpty) continue;
    final usa = RegExp('[{ :]${RegExp.escape(i.origen.id)}[}: =]');
    final k = pasos.indexWhere((p) =>
        usa.hasMatch(p.replaceFirst(referenciaCondicional, '')) &&
        resolverPaso(p, ingredientes, quitados: quitados, idioma: lengua) != null);
    (extra[k < 0 ? 0 : k] ??= []).addAll(moldes.map((m) => m.replaceAll('ID', i.origen.id)));
  }
  return [
    for (final (k, p) in pasos.indexed) ...[
      for (final e in extra[k] ?? const <String>[]) 
        ?resolverPaso(e, ingredientes, idioma: lengua, cantidades: cantidades),
      ?resolverPaso(
        escalarPaso(p, factor, idioma: lengua),
        ingredientes,
        quitados: quitados,
        idioma: lengua,
        cantidades: cantidades,
      ),
    ],
  ];
}

/// Las formas de alimento que la receta sabe cocinar en el lugar de
/// [ingrediente]: la suya, las que tienen pasos propios (`{si id:forma}`) y
/// las que la app adapta sola ([_pasosDeCambio]). null: cualquiera, porque
/// hay pasos para cualquier reemplazo (`{sino id}`).
Set<String>? formasAdmitidas(List<String> pasos, Ingrediente ingrediente) {
  final id = RegExp.escape(ingrediente.origen.id);
  final original = ingrediente.origen.forma;
  if (pasos.any((p) => p.contains(RegExp('\\{sino $id\\}')))) return null;
  return {
    original,
    for (final p in pasos)
      for (final m in RegExp('\\{(?:si|sino) $id:([a-z,-]+)\\}').allMatches(p)) ...m.group(1)!.split(','),
    for (final (de, a) in _pasosDeCambio.keys)
      if (de == original) a,
  };
}

/// El paso como texto plano.
String textoDePaso(List<TramoPaso> tramos) => tramos.map((t) => t.texto).join();
