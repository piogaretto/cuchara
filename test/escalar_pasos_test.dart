import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/logic/escalar_pasos.dart';
import 'package:recetas/models/pais.dart';

void main() {
  void dice(String antes, double factor, String despues, {String idioma = 'es'}) =>
      expect(escalarPaso(antes, factor, idioma: idioma), despues, reason: '$antes × $factor');

  test('los líquidos van para las porciones que se cocinan', () {
    dice('Mezclar con 180 ml de caldo.', .5, 'Mezclar con 90 ml de caldo.');
    dice('Sumar 1,5 litros de agua.', .5, 'Sumar 750 ml de agua.');
    dice('Sumar 1,5 litros de agua.', 2, 'Sumar 3 litros de agua.');
    dice('Hervir 600 ml de agua.', 2, 'Hervir 1,2 litros de agua.');
    dice('Cubrir con un litro de agua.', .25, 'Cubrir con 250 ml de agua.');
    dice('Remojar en media taza de agua.', 2, 'Remojar en 1 taza de agua.');
    dice('Remojar en media taza de agua.', .25, 'Remojar en 2 cucharadas de agua.');
    dice('Sumar una taza y media de agua.', 3, 'Sumar 4 tazas y media de agua.');
    dice('Sumar una taza de agua.', 1 / 3, 'Sumar un tercio de taza de agua.');
    dice('Y medio vaso de agua.', .5, 'Y un cuarto de vaso de agua.');
    dice('Media taza de agua.', 3, '1 taza y media de agua.');
    dice('Con 3 o 4 cucharadas de agua.', 2, 'Con 6 o 8 cucharadas de agua.');
    dice('Con 40 ml de {aceite-girasol} y {tiempo avena=8 minutos}.', 2, 'Con 80 ml de {aceite-girasol} y {tiempo avena=8 minutos}.');
  });

  test('las cucharadas de condimentos, también las que no repiten la medida', () {
    dice('Sumar 2 cucharaditas de curry, 1 de cúrcuma y ajo.', .5, 'Sumar 1 cucharadita de curry, media cucharadita de cúrcuma y ajo.');
    dice('Una cucharadita de canela, una pizca de nuez moscada y una de polvo.', 2,
        '2 cucharaditas de canela, una pizca de nuez moscada y una de polvo.');
    dice('Sumar 2 cucharadas de vinagre.', .125, 'Sumar tres cuartos de cucharadita de vinagre.');
  });

  test('en portugués', () {
    dice('Junte 1,5 litro de água.', 2, 'Junte 3 litros de água.', idioma: 'pt');
    dice('Junte meia xícara de água.', 2, 'Junte 1 xícara de água.', idioma: 'pt');
    dice('Cozinhe num litro de água.', .5, 'Cozinhe em 500 ml de água.', idioma: 'pt');
    dice('Junte meio copo de água.', 3, 'Junte 1 copo e meio de água.', idioma: 'pt');
    dice('2 colheres de chá de curry, 1 de cúrcuma.', 2, '4 colheres de chá de curry, 2 colheres de chá de cúrcuma.', idioma: 'pt');
    dice('Guarde 4 colheres para a próxima leva.', .5, 'Guarde 2 colheres para a próxima leva.', idioma: 'pt');
  });

  test('los decimales, como se escriben en el país', () {
    final antes = paisActual;
    addTearDown(() => paisActual = antes);
    paisActual = Pais.mexico;
    dice('Sumar 1.5 litros de agua.', 3, 'Sumar 4.5 litros de agua.');
  });

  test('lo que es por pieza, por plato o un recipiente no cambia', () {
    for (final t in [
      'Armar cada taco con 2 cucharadas de relleno.',
      'Poner una cucharadita de pasta en cada una.',
      'Servir cada porción con un vaso de 200 ml {del leche-descremada}.',
      'Mezclar el resto (40 g por persona) con caldo.',
      'Licuar una medida (30 g, unas 3 cucharadas colmadas) con un vaso grande de líquido.',
      'Servir con una cucharada {del yogur-descremado} encima.',
      'Una porción es un puñado (unos 40 g).',
      'Repartir en dos vasos.',
      'Pisar en una taza grande.',
      'Sumar agua de a una cucharada.',
      'Con una cucharita, sacarle el centro.',
      'Hornear 20 minutos a 200 °C.',
    ]) {
      dice(t, 2, t);
    }
    for (final t in ['Mexa com uma colher de pau.', 'Escave com uma colher deixando a borda.', 'Distribua em dois copos.', 'Dissolva numa xícara.']) {
      dice(t, 2, t, idioma: 'pt');
    }
    dice('Mezclar en una taza 3 cucharadas de agua.', 2, 'Mezclar en una taza 6 cucharadas de agua.');
  });

  test('con las porciones de la receta, el texto queda como está', () {
    dice('Sumar media taza de agua.', 1, 'Sumar media taza de agua.');
  });

  test('en todas las recetas y países, los líquidos con número cambian y las referencias no', () {
    final recetas = jsonDecode(File('assets/recetas.json').readAsStringSync()) as List;
    final textos = <(String, String)>{
      for (final r in recetas)
        for (final p in r['pasos'] as List) ('es', p as String),
      for (final f in Directory('assets').listSync().whereType<File>())
        if (RegExp(r'contenido_(\w\w)\.json$').firstMatch(f.path) case final m?)
          for (final r in ((jsonDecode(f.readAsStringSync()) as Map)['recetas'] as Map).values)
            for (final p in (r['pasos'] ?? const []) as List) (m.group(1) == 'pt' ? 'pt' : 'es', p as String),
    };
    final ref = RegExp(r'\{[^}]*\}');
    final liquido = RegExp(r'[\wçáéíóú,]+ (?:ml|litros?|tazas?|vasos?|pocillos?|x[ií]caras?|copos?)(?: y media| y medio| e meia| e meio)? (?:de|del|da|do) (?:agua|água|caldo)');
    for (final (idioma, t) in textos) {
      for (final factor in [1 / 12, .25, .5, 3.0]) {
        final e = escalarPaso(t, factor, idioma: idioma);
        expect(ref.allMatches(e).map((m) => m[0]), ref.allMatches(t).map((m) => m[0]), reason: t);
        for (final m in liquido.allMatches(t)) {
          if (RegExp('^(el|o) ').hasMatch(m[0]!)) continue;
          expect(e.contains(RegExp('(?<![\\wçáéíóú,])${RegExp.escape(m[0]!)}')), isFalse, reason: '$t\n$e');
        }
      }
    }
  });
}
