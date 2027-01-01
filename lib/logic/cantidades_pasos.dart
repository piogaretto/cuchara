import '../models/alimento.dart';
import '../models/ingrediente.dart';
import 'medidas.dart';
import 'texto.dart';

/// Cuánto lleva la receta que se está viendo de un ingrediente, en g o ml y
/// para todas las porciones. null si no se sabe.
typedef CantidadDe = double? Function(Ingrediente ingrediente);

/// Qué parte de un ingrediente nombra un paso, por lo que dice justo antes:
/// "la mitad {del aceite-oliva}".
enum _Parte { todo, fraccion, resto, vaga }

final _fracciones = <(RegExp, double)>[
  (RegExp(r'\b(mitad|metade)$'), 1 / 2),
  (RegExp(r'\b(dos tercios|dois terços)$'), 2 / 3),
  (RegExp(r'\b(un|otro|um|outro) (tercio|terço)$'), 1 / 3),
  (RegExp(r'\b(un cuarto|um quarto)$'), 1 / 4),
  (RegExp(r'\b(tres cuartos|três quartos)$'), 3 / 4),
];
final _resto = RegExp(r'\b(resto|restante|lo que queda|o que sobrou)$');

/// "Fetas del queso" o "un aderezo de yogur" usan el ingrediente entero; "un
/// poco", "la cáscara" o "40 ml" no dicen cuánto del total.
final _entero = RegExp(
  r'\b(fetas|rodajas|láminas|capas|ensalada|aderezo|un molde|el paquete|'
  r'fatias|rodelas|lâminas|camadas|salada|um molho|uma forminha|o pacote)$',
);
final _deSuelto = RegExp(r'\sde$');
final _restoDespues = RegExp(r'^ (restantes?|que quedan?|que sobr)');
final _yaCocido = RegExp(r'^ (\{[a-z0-9-]+:)?(hervid|cocid|cozid)');
final _enSeco = RegExp(r'\(((?:crud|cru|sec)[a-zà-ú]*)\)', caseSensitive: false);

/// Medidas que para algo sólido dicen menos que el peso: cuánta lechuga entra
/// en una taza depende de cómo se corte.
const _deVolumen = {'taza', 'vaso', 'pote', 'punado', 'copa', 'pocillo'};

/// Reparte las cantidades de una receta entre sus pasos, leídos en orden:
/// cada ingrediente lleva la suya la primera vez que se usa, y las partes
/// ("la mitad", "el resto"), lo que les toca. Donde el texto no dice cuánto
/// va ("un poco"), no escribe ningún número.
class CantidadesEnPasos {
  CantidadesEnPasos(this._cantidadDe);

  final CantidadDe _cantidadDe;

  /// Por ingrediente: la fracción ya usada (null si no se puede saber) y si
  /// ya se escribió alguna cantidad.
  final _usado = <String, double?>{};
  final _nombrado = <String>{};

  /// "2 medianos", "80 g", o null si en esta mención no va. [antes] y
  /// [despues] son el texto del paso que la rodea; [deParte], si el artículo
  /// es "del".
  String? para(Ingrediente ing, {required String antes, required String despues, required bool deParte}) {
    final total = _cantidadDe(ing);
    if (total == null || total <= 0) return null;
    final id = ing.origen.id;
    final previo = antes.trimRight().toLowerCase();
    final (parte, fraccion) = _leer(previo, despues, deParte);
    final primera = _nombrado.add(id);
    final usado = _usado.containsKey(id) ? _usado[id] : 0.0;

    final double? va;
    switch (parte) {
      case _Parte.todo:
        va = primera ? 1 : null;
      case _Parte.fraccion:
        va = fraccion;
        _usado[id] = usado == null ? null : usado + fraccion;
      case _Parte.resto:
        va = usado == null || usado <= 0 || usado > 0.99 ? null : 1 - usado;
        _usado[id] = null;
      case _Parte.vaga:
        va = null;
        _usado[id] = null;
    }
    if (va == null) return null;
    return _texto(ing.alimento, total, va, cocido: _yaCocido.hasMatch(despues));
  }

  static (_Parte, double) _leer(String antes, String despues, bool deParte) {
    if (_restoDespues.hasMatch(despues)) return (_Parte.resto, 0);
    final suelto = !deParte && _deSuelto.hasMatch(antes);
    if (!deParte && !suelto) return (_Parte.todo, 1);
    final cerca = suelto ? antes.replaceFirst(_deSuelto, '') : antes;
    for (final (patron, f) in _fracciones) {
      if (patron.hasMatch(cerca)) return (_Parte.fraccion, f);
    }
    if (_resto.hasMatch(cerca)) return (_Parte.resto, 0);
    return _entero.hasMatch(cerca) ? (_Parte.todo, 1) : (_Parte.vaga, 0);
  }

  static String _texto(Alimento a, double total, double parte, {required bool cocido}) {
    // La medida es la misma que dice la lista de ingredientes, repartida.
    final m = enMedidas(a, total);
    if (m != null && !(a.unidad == 'g' && _deVolumen.contains(m.medida.clave))) {
      final n = m.unidades * parte;
      if (n >= 0.5 && (n * 4 - (n * 4).roundToDouble()).abs() < 1e-6) return unidadesDe(a, m.medida, n);
    }
    final c = total * parte;
    final peso = '${cantidadLegible(parte == 1 || c < 5 ? c : c.roundToDouble())} ${a.unidad}';
    // "Los garbanzos hervidos (80 g secos)": se pesan antes de hervirlos.
    final seco = cocido ? _enSeco.firstMatch(a.nombre)?.group(1) : null;
    return seco == null ? peso : '$peso ${seco.toLowerCase()}';
  }
}
