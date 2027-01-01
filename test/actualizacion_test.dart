import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:recetas/actualizacion/actualizacion.dart';

void main() {
  const json = {
    'codigo': 105,
    'nombre': '1.1.0',
    'apk': 'https://github.com/x/recetas/releases/download/v1.1.0-105/recetas.apk',
    'sha256': 'abc',
    'notas': ' Recetas nuevas de invierno. ',
  };

  test('lee version.json y compara contra lo instalado', () async {
    final cliente = MockClient((_) async => http.Response(jsonEncode(json), 200));
    final v = await buscarVersionPublicada(cliente: cliente, url: 'https://x/version.json');
    expect(v, isNotNull);
    expect(v!.nombre, '1.1.0');
    expect(v.notas, 'Recetas nuevas de invierno.');
    expect(v.esMasNuevaQue(104), isTrue);
    expect(v.esMasNuevaQue(105), isFalse);
  });

  test('las tildes de las notas se leen bien aunque GitHub no diga el charset', () async {
    const notas = 'Más recetas para el año: ñoquis y açaí.';
    final cliente = MockClient((_) async => http.Response.bytes(
          utf8.encode(jsonEncode({...json, 'notas': notas})),
          200,
          headers: {'content-type': 'application/octet-stream'},
        ));
    final v = await buscarVersionPublicada(cliente: cliente, url: 'https://x/version.json');
    expect(v!.notas, notas);
  });

  test('sin Release publicada (404) no hay actualización', () async {
    final cliente = MockClient((_) async => http.Response('Not Found', 404));
    expect(await buscarVersionPublicada(cliente: cliente, url: 'https://x/version.json'), isNull);
  });

  test('un archivo roto no rompe la app', () async {
    final cliente = MockClient((_) async => http.Response('{"codigo": "x"}', 200));
    expect(await buscarVersionPublicada(cliente: cliente, url: 'https://x/version.json'), isNull);
  });

  test('sin red no hay actualización', () async {
    final cliente = MockClient((_) async => throw const SocketExceptionFalsa());
    expect(await buscarVersionPublicada(cliente: cliente, url: 'https://x/version.json'), isNull);
  });

  test('si el repo de descargas todavía está vacío, mira en el de siempre', () async {
    final pedidas = <String>[];
    final cliente = MockClient((r) async {
      pedidas.add(r.url.toString());
      return r.url.path.contains('cuchara-descargas')
          ? http.Response('Not Found', 404)
          : http.Response(jsonEncode(json), 200);
    });
    final v = await buscarVersionPublicada(cliente: cliente);
    expect(v?.codigo, 105);
    expect(pedidas, urlsActualizaciones);
  });
}

class SocketExceptionFalsa implements Exception {
  const SocketExceptionFalsa();
}
