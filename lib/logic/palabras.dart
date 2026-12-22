import 'dart:math';

import 'texto.dart';

/// Lo que comparten todos los buscadores de la app: por palabras sueltas en
/// cualquier orden, sin importar tildes, plurales ni "de", "con", "y". Si
/// así no aparece nada, se busca de nuevo perdonando errores al escribir.

/// Palabras que no dicen qué se busca, en español y portugués.
const _vacias = {
  'a', 'al', 'con', 'de', 'del', 'e', 'el', 'en', 'la', 'las', 'lo', 'los', 'o', 'para', 'por', 'un', 'una', 'y',
  'as', 'com', 'da', 'das', 'do', 'dos', 'em', 'na', 'no', 'os', 'um', 'uma', //
};

final _separador = RegExp(r'[^a-z0-9]+');

List<String> _partir(String texto) => [for (final p in normalizar(texto).split(_separador)) if (p.isNotEmpty) p];

/// Las palabras a buscar. "sin gluten" queda junto: sueltas, "sin" y
/// "gluten" encontrarían una receta que justamente lleva gluten.
List<String> palabrasBuscadas(String busqueda) {
  final todas = _partir(busqueda);
  final utiles = [for (final p in todas) if (!_vacias.contains(p)) p];
  final palabras = utiles.isEmpty ? todas : utiles;
  final juntas = <String>[];
  for (var i = 0; i < palabras.length; i++) {
    final p = palabras[i];
    if ((p == 'sin' || p == 'sem') && i + 1 < palabras.length) {
      final que = palabras[++i];
      juntas.add('$p ${que == 'tacc' ? 'gluten' : que}');
    } else {
      juntas.add(p);
    }
  }
  return juntas;
}

/// La palabra sin plural: "limones" y "limón", "nueces" y "nuez".
String _raiz(String p) {
  if (p.length <= 3) return p;
  var r = p.endsWith('s') ? p.substring(0, p.length - 1) : p;
  if (r.length > 3 && r.endsWith('e')) r = r.substring(0, r.length - 1);
  return r.endsWith('z') ? '${r.substring(0, r.length - 1)}c' : r;
}

/// Cómo suena, para perdonar faltas: "kinoa" y "quinoa", "calabasa" y
/// "calabaza", "muzarela" y "muzzarella".
String _sonido(String p) => p
    .replaceAll('qu', 'k')
    .replaceAllMapped(RegExp('c(?=[ei])'), (_) => 's')
    .replaceAll('ch', '#')
    .replaceAll('c', 'k')
    .replaceAll('h', '')
    .replaceAll('z', 's')
    .replaceAll('v', 'b')
    .replaceAll('y', 'i')
    .replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);

/// Letras que hay que cambiar, sumar, sacar o dar vuelta para ir de una
/// palabra a la otra.
int _distancia(String a, String b) {
  var antes = <int>[];
  var fila = [for (var j = 0; j <= b.length; j++) j];
  for (var i = 1; i <= a.length; i++) {
    final nueva = [i];
    for (var j = 1; j <= b.length; j++) {
      final igual = a[i - 1] == b[j - 1];
      var d = min(min(fila[j] + 1, nueva[j - 1] + 1), fila[j - 1] + (igual ? 0 : 1));
      if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) d = min(d, antes[j - 2] + 1);
      nueva.add(d);
    }
    antes = fila;
    fila = nueva;
  }
  return fila.last;
}

/// Qué tan bien está una palabra en un texto.
enum Calce { igual, empieza, parecida }

/// Un texto donde se busca, ya partido en palabras.
class TextoBuscable {
  TextoBuscable(String texto) : palabras = _partir(texto);

  final List<String> palabras;
  late final _raices = [for (final p in palabras) _raiz(p)];
  late final _sonidos = [for (final p in palabras) _sonido(p)];
  late final _seguido = ' ${palabras.join(' ')}';

  /// Cómo calza [buscada] (una de [palabrasBuscadas]) y en qué palabra, o
  /// null si no está. Con [laxo], también si se parece o está en el medio.
  (Calce, int)? calce(String buscada, {bool laxo = false}) {
    if (buscada.contains(' ')) return _seguido.contains(' $buscada') ? (Calce.igual, 1) : null;
    final raiz = _raiz(buscada);
    final igual = _raices.indexOf(raiz);
    if (igual >= 0) return (Calce.igual, igual);
    final empieza = palabras.indexWhere((p) => p.startsWith(buscada));
    if (empieza >= 0) return (Calce.empieza, empieza);
    // Con menos de cinco letras todo se parece a todo.
    if (!laxo || buscada.length < 5) return null;
    final parecida = _parecida(buscada);
    return parecida < 0 ? null : (Calce.parecida, parecida);
  }

  int _parecida(String buscada) {
    final enMedio = palabras.indexWhere((p) => p.contains(buscada));
    if (enMedio >= 0) return enMedio;
    final s = _sonido(buscada);
    return _sonidos.indexWhere((p) {
      if (p.length < 4) return false;
      if (_distancia(s, p) <= (buscada.length >= 8 ? 2 : 1)) return true;
      // Todavía se está escribiendo.
      return p.length > s.length && s.length >= 5 && _distancia(s, p.substring(0, s.length)) <= 1;
    });
  }
}

/// Los de [todos] que [puntuar] encuentra (menos puntos, más cerca), en
/// orden. En los empates queda el orden en que venían. Primero sin errores;
/// solo si no hay ninguno, perdonándolos.
List<T> ordenarHallados<T>(Iterable<T> todos, int? Function(T, bool laxo) puntuar) {
  for (final laxo in [false, true]) {
    final hallados = <(T, int, int)>[];
    var i = 0;
    for (final x in todos) {
      final p = puntuar(x, laxo);
      if (p != null) hallados.add((x, p, i));
      i++;
    }
    if (hallados.isEmpty) continue;
    hallados.sort((a, b) => a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$3.compareTo(b.$3));
    return [for (final h in hallados) h.$1];
  }
  return [];
}
