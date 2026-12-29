import '../models/pais.dart';
import 'es_tu.dart';
import 'pt.dart';

/// Traducción de la interfaz. Los textos se escriben en español en el código
/// y se marcan con `.tr`; en un país de habla portuguesa se buscan en
/// [traduccionesPt]. En uno donde no se vosea salen de [textosDeTu], y las
/// palabras que cambian en ese país, de [Pais.palabras].
///
/// Un texto con valores intercalados ('Unos ${pesos(x)} por día') se busca
/// por su molde, con `{}` donde va cada valor ('Unos {} por día'). En la
/// traducción, `{}` toma los valores en orden y `{0}`, `{1}`… por posición,
/// para cuando el portugués los pide en otro orden.
extension Traducir on String {
  String get tr => traducir(this);
}

String traducir(String texto, [String? idioma]) {
  if ((idioma ?? paisActual.idioma) == 'pt') return _buscar(texto, traduccionesPt, _moldesPt);
  if (idioma != null) return texto;
  final pais = paisActual;
  final dicho = pais.tuteo ? _buscar(texto, textosDeTu, _moldesDeTu) : texto;
  if (pais.palabras.isEmpty) return dicho;
  return dicho.replaceAllMapped(_patrones[pais] ??= _patronDe(pais.palabras.keys), (m) {
    final original = m[0]!;
    final nueva = pais.palabras[original.toLowerCase()]!;
    return original[0] == original[0].toLowerCase() ? nueva : nueva[0].toUpperCase() + nueva.substring(1);
  });
}

/// Las palabras (o frases) de cada país, primero las más largas: "la merienda"
/// tiene que ganarle a "merienda".
final _patrones = <Pais, RegExp>{};

RegExp _patronDe(Iterable<String> palabras) {
  final largas = palabras.toList()..sort((a, b) => b.length.compareTo(a.length));
  return RegExp('(?<!\\p{L})(${largas.map(RegExp.escape).join('|')})(?!\\p{L})', caseSensitive: false, unicode: true);
}

String _buscar(String texto, Map<String, String> textos, List<_Molde> moldes) {
  final exacto = textos[texto];
  if (exacto != null) return exacto;
  for (final m in moldes) {
    final encontrado = m.patron.firstMatch(texto);
    if (encontrado != null) return m.armar(encontrado);
  }
  return texto;
}

/// Si [molde] (en español, con `{}`) tiene traducción.
bool tieneTraduccion(String molde) => traduccionesPt.containsKey(molde);

class _Molde {
  _Molde(String es, this.pt)
      : patron = RegExp(
          '^${es.split('{}').map(RegExp.escape).join('(.*?)')}\$',
          dotAll: true,
        ),
        literales = es.replaceAll('{}', '').length;

  final RegExp patron;
  final String pt;
  final int literales;

  String armar(RegExpMatch m) {
    var siguiente = 0;
    return pt.replaceAllMapped(RegExp(r'\{(\d*)\}'), (x) {
      final i = x.group(1)!.isEmpty ? siguiente++ : int.parse(x.group(1)!);
      return m.group(i + 1) ?? '';
    });
  }
}

/// Los moldes con valores, del más específico (más texto fijo) al más
/// general, para que "{} kcal por día" gane sobre "{} kcal".
final _moldesPt = _moldesDe(traduccionesPt);
final _moldesDeTu = _moldesDe(textosDeTu);

List<_Molde> _moldesDe(Map<String, String> textos) => [
      for (final e in textos.entries)
        if (e.key.contains('{}')) _Molde(e.key, e.value),
    ]..sort((a, b) => b.literales.compareTo(a.literales));
