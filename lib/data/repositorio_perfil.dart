import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/perfil.dart';

class RepositorioPerfil {
  static const _clave = 'perfil';

  Future<Perfil?> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_clave);
    if (texto == null) return null;
    return Perfil.fromJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  Future<void> guardar(Perfil perfil) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clave, jsonEncode(perfil.toJson()));
  }
}
