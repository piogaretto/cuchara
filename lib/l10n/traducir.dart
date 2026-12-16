import '../models/pais.dart';
import 'pt.dart';

/// Traducción de la interfaz. Los textos se escriben en español en el código
/// y se marcan con `.tr`; en un país de habla portuguesa se buscan en
/// [traduccionesPt].
///
/// Un texto con valores intercalados ('Unos ${pesos(x)} por día') se busca
/// por su molde, con `{}` donde va cada valor ('Unos {} por día'). En la
/// traducción, `{}` toma los valores en orden y `{0}`, `{1}`… por posición,
/// para cuando el portugués los pide en otro orden.
extension Traducir on String {
  String get tr => traducir(this);
}

String traducir(String texto, [String? idioma]) {
  if ((idioma ?? paisActual.idioma) != 'pt') return texto;
  final exacto = traduccionesPt[texto];
  if (exacto != null) return exacto;
  for (final m in _moldes) {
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
final List<_Molde> _moldes = [
  for (final e in traduccionesPt.entries)
    if (e.key.contains('{}')) _Molde(e.key, e.value),
]..sort((a, b) => b.literales.compareTo(a.literales));
