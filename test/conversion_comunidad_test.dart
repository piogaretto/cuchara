import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/comunidad.dart';
import 'package:recetas/models/receta.dart';

import 'ayuda.dart';

void main() {
  final catalogo = catalogoDelArchivo();
  final alimento = catalogo.todos.first.id;

  Map<String, dynamic> fila(String alimentoId) => {
        'id': 'abc',
        'autor_id': 'u1',
        'titulo': 'Bowl',
        'descripcion': '',
        'tipo_comida': 'cena',
        'tiempo_minutos': 20,
        'etiquetas': ['vegana'],
        'ingredientes': [
          {'alimento': alimentoId, 'cantidad': 120, 'ajustable': true, 'minimo': 60, 'maximo': 180},
        ],
        'pasos': ['Cocinar'],
        'estado': 'publicada',
        'me_gusta': 3,
        'autor': {'nombre': 'Ana'},
      };

  test('una fila de la base se convierte en receta de la comunidad', () {
    final r = recetaDeFila(fila(alimento), catalogo)!;
    expect(r.origen, OrigenReceta.usuario);
    expect(r.autorNombre, 'Ana');
    expect(r.meGusta, 3);
    expect(r.tipoComida, TipoComida.cena);
    expect(r.ingredientes.single.ajustable, isTrue);
    expect(r.ingredientes.single.maximo, 180);
  });

  test('las cantidades guardadas son de la receta entera', () {
    final r = recetaDeFila({...fila(alimento), 'rinde': 4}, catalogo)!;
    expect(r.rinde, 4);
    expect(r.ingredientes.single.cantidad, 30); // 120 g / 4 porciones
    expect((filaDeReceta(r, enviar: true)['ingredientes'] as List).single['cantidad'], 120);
  });

  test('si usa un alimento que esta versión no conoce, se ignora', () {
    expect(recetaDeFila(fila('alimento-del-futuro'), catalogo), isNull);
  });

  test('ida y vuelta: lo que se manda es lo que se lee', () {
    final r = recetaDeFila(fila(alimento), catalogo)!;
    final enviada = filaDeReceta(r, enviar: true);
    expect(enviada['estado'], 'pendiente');
    expect(filaDeReceta(r, enviar: false)['estado'], 'borrador');
    final vuelta = recetaDeFila({...fila(alimento), ...enviada}, catalogo)!;
    expect(vuelta.ingredientes.single.cantidad, 120);
    expect(vuelta.etiquetas, ['vegana']);
  });
}
