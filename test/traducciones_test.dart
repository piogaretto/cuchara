import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/comunidad.dart';
import 'package:recetas/l10n/pt.dart';
import 'package:recetas/l10n/traducir.dart';
import 'package:recetas/logic/logros.dart';
import 'package:recetas/logic/necesidades.dart';
import 'package:recetas/logic/nutrientes.dart';
import 'package:recetas/logic/presupuesto.dart';
import 'package:recetas/models/necesidad.dart';
import 'package:recetas/models/pais.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/models/preferencias.dart';
import 'package:recetas/models/receta.dart';

/// Los textos marcados con `.tr` en `lib/`, como moldes: cada valor
/// intercalado pasa a `{}`. Lee los literales de Dart a mano (comillas
/// simples, dobles y triples, `r''`, `${...}` anidados) y junta los
/// literales seguidos ('a' 'b'), que Dart concatena.
Set<String> moldesMarcados() {
  final moldes = <String>{};
  for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
    if (!f.path.endsWith('.dart')) continue;
    _Lector(f.readAsStringSync(), moldes).leer();
  }
  return moldes;
}

class _Lector {
  _Lector(this.s, this.moldes);
  final String s;
  final Set<String> moldes;

  bool _esLetra(int i) => i >= 0 && i < s.length && RegExp(r'[A-Za-z0-9_]').hasMatch(s[i]);

  bool _empiezaLiteral(int i) => i < s.length && (s[i] == "'" || s[i] == '"' || ((s[i] == 'r' || s[i] == 'R') && i + 1 < s.length && (s[i + 1] == "'" || s[i + 1] == '"') && !_esLetra(i - 1)));

  int _saltarComentario(int i) {
    if (s.startsWith('//', i)) {
      final j = s.indexOf('\n', i);
      return j < 0 ? s.length : j;
    }
    if (s.startsWith('/*', i)) {
      final j = s.indexOf('*/', i + 2);
      return j < 0 ? s.length : j + 2;
    }
    return i;
  }

  /// Lee un literal desde [i]; devuelve dónde termina y su molde.
  (int, String) _literal(int i) {
    var crudo = false;
    if (s[i] == 'r' || s[i] == 'R') {
      crudo = true;
      i++;
    }
    final q = s[i];
    final fin = s.startsWith(q * 3, i) ? q * 3 : q;
    i += fin.length;
    final molde = StringBuffer();
    while (i < s.length) {
      if (s.startsWith(fin, i)) return (i + fin.length, molde.toString());
      final c = s[i];
      if (c == r'\' && !crudo) {
        final e = s[i + 1];
        molde.write(const {'n': '\n', 't': '\t'}[e] ?? e);
        i += 2;
        continue;
      }
      if (c == r'$' && !crudo) {
        if (i + 1 < s.length && s[i + 1] == '{') {
          var nivel = 1;
          var j = i + 2;
          final inicio = j;
          while (nivel > 0 && j < s.length) {
            if (_empiezaLiteral(j)) {
              j = _literal(j).$1;
              continue;
            }
            if (s[j] == '{') nivel++;
            if (s[j] == '}') nivel--;
            j++;
          }
          // Los textos marcados dentro de la interpolación también cuentan.
          _Lector(s.substring(inicio, j - 1), moldes).leer();
          molde.write('{}');
          i = j;
          continue;
        }
        final m = RegExp(r'\$[A-Za-z_][A-Za-z0-9_]*').matchAsPrefix(s, i);
        if (m != null) {
          molde.write('{}');
          i = m.end;
          continue;
        }
      }
      molde.write(c);
      i++;
    }
    return (i, molde.toString());
  }

  void leer() {
    var i = 0;
    while (i < s.length) {
      final saltado = _saltarComentario(i);
      if (saltado != i) {
        i = saltado;
        continue;
      }
      if (!_empiezaLiteral(i)) {
        i++;
        continue;
      }
      final molde = StringBuffer();
      var fin = i;
      while (true) {
        final (f, m) = _literal(fin);
        molde.write(m);
        fin = f;
        // ¿Sigue otro literal pegado (solo espacios o comentarios en medio)?
        var j = fin;
        while (j < s.length) {
          final k = _saltarComentario(j);
          if (k != j) {
            j = k;
          } else if (s[j].trim().isEmpty) {
            j++;
          } else {
            break;
          }
        }
        if (j < s.length && _empiezaLiteral(j)) {
          fin = j;
          continue;
        }
        break;
      }
      if (s.startsWith('.tr', fin) && !_esLetra(fin + 3)) moldes.add(molde.toString());
      i = fin;
    }
  }
}

void main() {
  tearDown(() => paisActual = Pais.uruguay);

  test('todo texto marcado con .tr tiene traducción al portugués', () {
    final moldes = moldesMarcados();
    expect(moldes.length, greaterThan(400));
    final faltan = moldes.where((m) => !tieneTraduccion(m)).toList();
    expect(faltan, isEmpty, reason: 'Agregar a lib/l10n/pt.dart');
  });

  test('las etiquetas de enums, nutrientes y logros salen en portugués', () {
    paisActual = Pais.brasil;
    final textos = [
      for (final v in TipoComida.values) v.etiqueta,
      for (final v in EstadoReceta.values) v.etiqueta,
      for (final v in Motivo.values) v.etiqueta,
      for (final v in MotivoReporte.values) v.etiqueta,
      for (final v in Objetivo.values) v.etiqueta,
      for (final v in Ritmo.values) v.etiqueta,
      for (final v in GrupoNecesidad.values) v.etiqueta,
      for (final v in FiltroReceta.values) v.etiqueta,
      for (final v in Necesidad.values) ...[v.etiqueta, v.descripcion],
      for (final v in Actividad.values) ...[v.etiqueta, v.descripcion],
      for (final v in Sexo.values) v.etiqueta,
      for (final v in Seccion.values) v.etiqueta,
      for (final n in nutrientes) n.nombre,
      for (final l in logros) ...[l.titulo, l.descripcion],
      for (var p = 0; p < 4000; p += 50) nivelDe(p).nombre,
      for (final p in Pais.values) ...[p.nombre.tr, p.nombreMoneda.tr, p.dondePrecios.tr],
    ];
    final valores = traduccionesPt.values.toSet();
    expect(textos.where((t) => !valores.contains(t)).toSet(), isEmpty);
    expect(TipoComida.almuerzo.etiqueta, 'Almoço');
  });

  test('en español los textos quedan tal cual', () {
    expect('Tu perfil'.tr, 'Tu perfil');
    expect(TipoComida.cena.etiqueta, 'Cena');
  });

  test('en Chile se habla de tú, y la merienda es la once', () {
    paisActual = Pais.chile;
    final voseo = RegExp(r'(?<!\p{L})(vos|sos|\p{L}+[áéí]s|\p{L}+[áéí])(?!\p{L})', caseSensitive: false, unicode: true);
    // Terminan igual, pero no son voseo.
    const noSon = {
      'más', 'sé', 'está', 'así', 'acá', 'ahí', 'qué', 'país', 'además', 'después', 'demás', 'límite', 'comí', //
      'olvidé', 'esté', 'mí', 'aquí', 'té', 'maní', 'café', 'ají', 'anís', 'estás', 'sí',
    };
    final quedan = {
      for (final m in moldesMarcados())
        for (final x in voseo.allMatches(m.tr))
          if (!noSon.contains(x[0]!.toLowerCase())) '${x[0]} en "${m.tr}"',
    };
    expect(quedan, isEmpty, reason: 'Correr tool/generar_tuteo.py');
    expect('Para vos'.tr, 'Para ti');
    expect('¿Cuánto querés gastar en comida por mes?'.tr, '¿Cuánto quieres gastar en comida por mes?');
    expect(TipoComida.merienda.etiqueta, 'Once');
    expect('¿Qué merendás hoy?'.tr, '¿Qué tomas de once hoy?');
    expect('Pasás de ${10} % a ${20} %'.tr, 'Pasas de 10 % a 20 %');
    // En Ecuador la merienda es la cena.
    paisActual = Pais.ecuador;
    expect(TipoComida.merienda.etiqueta, 'Refrigerio');
    expect('¿Qué merendás hoy?'.tr, '¿Qué comes de refrigerio hoy?');
    paisActual = Pais.colombia;
    expect('Para vos'.tr, 'Para ti');
    expect(TipoComida.merienda.etiqueta, 'Merienda');
    paisActual = Pais.espana;
    expect('Por porción'.tr, 'Por ración');
    expect('Agregar receta'.tr, 'Añadir receta');
    // En Paraguay se vosea.
    paisActual = Pais.paraguay;
    expect('Para vos'.tr, 'Para vos');
  });

  test('los moldes traducen textos con valores intercalados', () {
    paisActual = Pais.brasil;
    expect('Unos ${pesos(12.5)} por día. Lo que se pasa lo cambiamos por algo más barato.'.tr, 'Cerca de R\$ 12,50 por dia. O que passar, trocamos por algo mais barato.');
    expect('${3} kcal por día'.tr, '3 kcal por dia');
    expect('${3} kcal hoy'.tr, '3 kcal hoje');
    expect(traducir('Te faltan 40 puntos para el nivel 3.'), 'Faltam 40 pontos para o nível 3.');
    // Lo que no está en el diccionario queda igual.
    expect(traducir('Pechuga de pollo a la plancha'), 'Pechuga de pollo a la plancha');
  });

  test('cada alimento y cada receta tienen su versión en portugués', () {
    final contenido = jsonDecode(File('assets/contenido_pt.json').readAsStringSync()) as Map<String, dynamic>;
    final alimentos = jsonDecode(File('assets/alimentos.json').readAsStringSync()) as List;
    final recetas = jsonDecode(File('assets/recetas.json').readAsStringSync()) as List;
    final nombres = contenido['alimentos'] as Map<String, dynamic>;
    final traducidas = contenido['recetas'] as Map<String, dynamic>;
    final etiquetas = contenido['etiquetas'] as Map<String, dynamic>;
    for (final a in alimentos) {
      expect(nombres[a['id']], isA<String>(), reason: 'Falta el nombre de ${a['id']}');
    }
    for (final r in recetas) {
      final t = traducidas[r['id']] as Map<String, dynamic>?;
      expect(t, isNotNull, reason: 'Falta la receta ${r['id']}');
      expect((t!['titulo'] as String).isNotEmpty, isTrue);
      expect((t['descripcion'] as String).isNotEmpty, isTrue);
      expect((t['pasos'] as List).length, (r['pasos'] as List).length, reason: 'Pasos de ${r['id']}');
      for (final e in r['etiquetas'] as List? ?? const []) {
        expect(etiquetas[e], isA<String>(), reason: 'Falta la etiqueta $e');
      }
    }
  });
}
