import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/receta.dart';

/// Fuente de recetas. Hoy hay una sola implementación que lee el JSON
/// incluido en la app; cuando existan recetas de usuarios se suma una
/// implementación remota (Firebase/Supabase) sin tocar las pantallas.
abstract class RepositorioRecetas {
  Future<List<Receta>> todas();
}

class RepositorioRecetasAsset implements RepositorioRecetas {
  RepositorioRecetasAsset({this.ruta = 'assets/recetas.json'});

  final String ruta;

  @override
  Future<List<Receta>> todas() async {
    final texto = await rootBundle.loadString(ruta);
    return parsearRecetas(texto);
  }
}

List<Receta> parsearRecetas(String texto) {
  final lista = jsonDecode(texto) as List;
  return lista
      .map((e) => Receta.fromJson(e as Map<String, dynamic>))
      .where((r) => r.estado == EstadoReceta.publicada)
      .toList();
}
