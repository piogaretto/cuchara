/// Las medidas escritas a mano en los pasos («180 ml de caldo», «media taza de
/// agua») son para la receta entera: acá se llevan a las porciones que se
/// cocinan. Lo que es por pieza o por persona («cada taco con 2 cucharadas») o
/// un recipiente («en dos vasos») no cambia.
library;

import '../models/pais.dart';

enum _Unidad {
  ml(1),
  litro(1000),
  g(0),
  taza(240),
  vaso(200),
  pocillo(80),
  cucharada(15),
  cucharadita(5);

  const _Unidad(this.enMl);

  final double enMl;
}

const _palabras = <String, double>{
  'un': 1, 'una': 1, 'dos': 2, 'tres': 3, 'cuatro': 4, 'medio': .5, 'media': .5, //
  'um': 1, 'uma': 1, 'dois': 2, 'duas': 2, 'três': 3, 'quatro': 4, 'meio': .5, 'meia': .5,
};

final _numero = '(?:\\d+(?:[.,]\\d+)?|${(_palabras.keys.toList()..sort((a, b) => b.length - a.length)).join('|')})';

/// «N unidad», «N o M unidad» y «N unidad y media», fuera de las llaves.
final _medida = RegExp(
  '(?<![\\wáéíóúãõç,.{])($_numero)(?: (o|a|ou) ($_numero))? '
  '(ml|g|litros?|tazas?|x[ií]caras?|vasos?|copos?|pocillos?|'
  'colher(?:es)? de chá|cucharaditas?|cucharitas?|cucharadas?|colher(?:es)?(?: de sopa)?)'
  '(?![\\wáéíóúãõç])( (?:y|e) (?:media|medio|meia|meio)(?![\\wáéíóúãõç]))?',
  caseSensitive: false,
);

/// «2 cucharaditas de curry, 1 de cúrcuma y 1 de comino»: los que siguen van
/// en la misma medida, si en el medio no hay otra («una pizca de…»).
final _siguiente = RegExp(
  '^( de [^,.;:(){}\\d]*?(?:,| y| e) )($_numero)(?= de )',
  caseSensitive: false,
);

final _otraMedida = RegExp(r'\b(pizca|pitada|poco|pouco|diente|dente|chorr|gotas)');

/// Lo que va antes y dice que la medida no es de la receta entera.
final _recipiente = RegExp(
  r'(?<!\p{L})(?:en|em|con|com|vasos? de|copos? de|tazas? de|x[ií]caras? de|latas? de|moldes? de|potes? de|de a|de) $',
  caseSensitive: false,
  unicode: true,
);

/// Lo que es por pieza o por persona.
final _porPieza = RegExp(
  r'(?<!\p{L})(?:cada|por (?:persona|pessoa|porci[oó]n|porção|plato|prato|taza)|medida)(?!\p{L})(?! \d+ min)',
  caseSensitive: false,
  unicode: true,
);

/// «Con una cucharada de yogur encima»: lo que corona cada plato.
final _porPlato = RegExp(r'^[^.;:,]* (?:encima|por cima)(?!\p{L})', caseSensitive: false, unicode: true);

/// «Un puñado (unos 40 g)»: el peso aclara algo que no cambia.
final _aOjo = RegExp(r'(?:puñado|punhado) \((?:unos |uns )?$', caseSensitive: false);

/// [paso], con sus medidas multiplicadas por [factor] (porciones que se
/// cocinan sobre las que rinde la receta). Con 1, queda como está.
String escalarPaso(String paso, double factor, {String idioma = 'es'}) {
  if ((factor - 1).abs() < 1e-9 || factor <= 0) return paso;
  final pt = idioma == 'pt';
  // «Num litro de água»: la medida va pegada a la preposición.
  if (pt) paso = paso.replaceAll(RegExp(r'\bnum (?=litro de )'), 'em um ');
  final salida = StringBuffer();
  var desde = 0;
  while (true) {
    final m = _medida.allMatches(paso, desde).firstOrNull;
    if (m == null) break;
    salida.write(paso.substring(desde, m.start));
    desde = m.end;
    final unidad = _unidadDe(m.group(4)!);
    if (_fija(paso, m, unidad)) {
      salida.write(m.group(0));
      continue;
    }
    final extra = m.group(5) == null ? 0.0 : .5;
    final a = (_valor(m.group(1)!) + extra) * factor;
    final b = m.group(3) == null ? null : _valor(m.group(3)!) * factor;
    salida.write(_conMayuscula(m.group(0)!, _decir(a, b, m.group(2), unidad, pt)));
    while (true) {
      final s = _siguiente.firstMatch(paso.substring(desde));
      if (s == null || _otraMedida.hasMatch(s.group(1)!)) break;
      salida
        ..write(s.group(1))
        ..write(_decir(_valor(s.group(2)!) * factor, null, null, unidad, pt));
      desde += s.end;
    }
  }
  salida.write(paso.substring(desde));
  return salida.toString();
}

bool _fija(String paso, Match m, _Unidad unidad) {
  final antes = paso.substring(0, m.start), despues = paso.substring(m.end);
  final r = _recipiente.firstMatch(antes);
  if (r != null) {
    // «en media taza de agua» y «con 2 cucharadas de vinagre» sí son medidas;
    // «en dos vasos», «con un vaso grande» y «un vaso de 200 ml», no.
    final previa = r.group(0)!.trim().toLowerCase();
    final suelta = const {'en', 'em', 'con', 'com'}.contains(previa);
    if (!suelta || !RegExp(r'^ (?:de|del|da|do|dessa|\{)').hasMatch(despues) && unidad != _Unidad.ml) return true;
  }
  // «Con una cuchara», no con lo que entra en ella.
  final cubierto = RegExp(r'^(?:cucharitas?|colher(?:es)?)$', caseSensitive: false).hasMatch(m.group(4)!);
  if (cubierto && !RegExp(r'^ (?:\{|(?:de|del|da|do|dessa|desse|para|cheias?)(?![a-z])(?! (?:pau|madera|silicon\w+|metal|medida)))').hasMatch(despues)) {
    return true;
  }
  if (_porPlato.hasMatch(despues) || _aOjo.hasMatch(antes)) return true;
  final inicio = antes.lastIndexOf(RegExp(r'[.;:](?= )')) + 1;
  final fin = despues.indexOf(RegExp(r'[.;:](?= |$)'));
  return _porPieza.hasMatch(paso.substring(inicio, fin < 0 ? paso.length : m.end + fin));
}

_Unidad _unidadDe(String texto) {
  final t = texto.toLowerCase();
  if (t == 'ml') return _Unidad.ml;
  if (t == 'g') return _Unidad.g;
  if (t.startsWith('litro')) return _Unidad.litro;
  if (t.startsWith('taza') || t.startsWith('x')) return _Unidad.taza;
  if (t.startsWith('vaso') || t.startsWith('copo')) return _Unidad.vaso;
  if (t.startsWith('pocillo')) return _Unidad.pocillo;
  if (t.contains('chá') || t.startsWith('cucharadit') || t.startsWith('cucharit')) return _Unidad.cucharadita;
  return _Unidad.cucharada;
}

double _valor(String t) => _palabras[t.toLowerCase()] ?? double.parse(t.replaceFirst(',', '.'));

String _conMayuscula(String original, String nuevo) =>
    original[0] != original[0].toLowerCase() ? nuevo[0].toUpperCase() + nuevo.substring(1) : nuevo;

String _decir(double a, double? b, String? union, _Unidad unidad, bool pt) {
  // Lo que ya no se mide bien en una unidad pasa a la que sigue.
  var u = unidad;
  void pasarA(_Unidad otra) {
    a *= u.enMl / otra.enMl;
    if (b != null) b = b! * u.enMl / otra.enMl;
    u = otra;
  }

  if (u == _Unidad.ml && a >= 1000) pasarA(_Unidad.litro);
  if (u == _Unidad.litro && a < .95) pasarA(_Unidad.ml);
  if ((u == _Unidad.taza || u == _Unidad.vaso || u == _Unidad.pocillo) && a < .22) pasarA(_Unidad.cucharada);
  if (u == _Unidad.cucharada && a < .9 && (a - .5).abs() > .01) pasarA(_Unidad.cucharadita);

  if (u == _Unidad.ml || u == _Unidad.g || u == _Unidad.litro) {
    String n(double v) => u == _Unidad.litro ? _decimal((v * 10).round() / 10) : _decimal(_pesable(v, u));
    final texto = b == null || n(a) == n(b!) ? n(a) : '${n(a)} $union ${n(b!)}';
    final ultimo = (b ?? a) * 10;
    return '$texto ${switch (u) {
      _Unidad.ml => 'ml',
      _Unidad.g => 'g',
      _ => ultimo.round() == 10 || pt && ultimo.round() < 20 ? 'litro' : 'litros',
    }}';
  }
  if (b != null) {
    final (x, y) = (a.round().clamp(1, 1000), b!.round().clamp(1, 1000));
    return x == y ? _enCuartos(x * 4, u, pt) : '$x $union ${_enCuartos(y * 4, u, pt)}';
  }
  // En tazas y vasos también hay tercios: un cuarto en su lugar queda corto.
  final cuchara = u == _Unidad.cucharada || u == _Unidad.cucharadita;
  if (!cuchara) {
    if (a > .29 && a < .42) return '${pt ? 'um terço' : 'un tercio'} de ${_nombres(u, pt).$1}';
    if (a > .58 && a < .71) return '${pt ? 'dois terços' : 'dos tercios'} de ${_nombres(u, pt).$1}';
  }
  // De a cuartos hasta 1, de a medias mientras se noten y después enteras.
  final paso = a < .87 ? 1 : a < (cuchara ? 3 : 10) ? 2 : 4;
  final cuartos = (a * 4 / paso).round() * paso;
  if (cuartos == 0) return pt ? 'uma pitada' : 'una pizca';
  return _enCuartos(cuartos, u, pt);
}

double _pesable(double v, _Unidad u) {
  final paso = v < 2 ? .5 : v < (u == _Unidad.ml ? 5 : 20) ? 1 : v < 100 ? 5 : 10;
  final r = (v / paso).round() * paso;
  return (r == 0 ? paso : r).toDouble();
}

String _decimal(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1).replaceFirst('.', paisActual.decimal);

(String, String) _nombres(_Unidad u, bool pt) => switch ((u, pt)) {
      (_Unidad.taza, false) => ('taza', 'tazas'),
      (_Unidad.taza, true) => ('xícara', 'xícaras'),
      (_Unidad.vaso, false) => ('vaso', 'vasos'),
      (_Unidad.vaso, true) => ('copo', 'copos'),
      (_Unidad.pocillo, _) => ('pocillo', 'pocillos'),
      (_Unidad.cucharada, false) => ('cucharada', 'cucharadas'),
      (_Unidad.cucharada, true) => ('colher', 'colheres'),
      (_, false) => ('cucharadita', 'cucharaditas'),
      (_, true) => ('colher de chá', 'colheres de chá'),
    };

String _enCuartos(int cuartos, _Unidad u, bool pt) {
  final masculino = u == _Unidad.vaso || u == _Unidad.pocillo;
  final media = pt ? (masculino ? 'meio' : 'meia') : (masculino ? 'medio' : 'media');
  final (uno, varios) = _nombres(u, pt);
  if (cuartos == 1) return pt ? 'um quarto de $uno' : 'un cuarto de $uno';
  if (cuartos == 2) return '$media $uno';
  if (cuartos == 3) return pt ? 'três quartos de $uno' : 'tres cuartos de $uno';
  final n = cuartos ~/ 4;
  return '$n ${n == 1 ? uno : varios}${cuartos % 4 == 2 ? ' ${pt ? 'e' : 'y'} $media' : ''}';
}
