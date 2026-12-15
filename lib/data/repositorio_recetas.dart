import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/alimento.dart';
import '../models/receta.dart';

/// Fuente de alimentos y recetas. Hoy hay una sola implementación que lee
/// los JSON incluidos en la app; cuando existan recetas de usuarios se suma
/// una implementación remota (Firebase/Supabase) sin tocar las pantallas.
abstract class RepositorioRecetas {
  Future<Catalogo> catalogo();
  Future<List<Receta>> todas(Catalogo catalogo);
}

class RepositorioRecetasAsset implements RepositorioRecetas {
  @override
  Future<Catalogo> catalogo() async => parsearCatalogo(
        await rootBundle.loadString('assets/alimentos.json'),
        await rootBundle.loadString('assets/precios.json'),
      );

  @override
  Future<List<Receta>> todas(Catalogo catalogo) async =>
      parsearRecetas(await rootBundle.loadString('assets/recetas.json'), catalogo);
}

/// [precios] es el contenido de `assets/precios.json`: pesos uruguayos por kg
/// (o litro) de cada alimento, con su fuente y fecha.
Catalogo parsearCatalogo(String texto, [String? precios]) {
  final porId = precios == null
      ? const <String, dynamic>{}
      : (jsonDecode(precios) as Map<String, dynamic>)['precios'] as Map<String, dynamic>;
  return Catalogo(
    (jsonDecode(texto) as List).map((e) {
      final a = Alimento.fromJson(e as Map<String, dynamic>);
      final p = porId[a.id] as Map<String, dynamic>?;
      return p == null ? a : a.conPrecio((p['porKg'] as num).toDouble());
    }),
  );
}

List<Receta> parsearRecetas(String texto, Catalogo catalogo) {
  final lista = jsonDecode(texto) as List;
  return lista
      .map((e) => Receta.fromJson(e as Map<String, dynamic>, catalogo))
      .where((r) => r.estado == EstadoReceta.publicada)
      .toList();
}
