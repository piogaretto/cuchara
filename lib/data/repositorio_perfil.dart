import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/dia.dart';
import '../models/diario.dart';
import '../models/perfil.dart';
import '../models/preferencias.dart';

/// Lo que la persona carga sobre sí misma, guardado en el teléfono.
class RepositorioPerfil {
  static const _clavePerfil = 'perfil';
  static const _clavePreferencias = 'preferencias';
  static const _claveDia = 'dia';
  static const _claveDiario = 'diario';
  static const _claveMisPrecios = 'mis_precios';
  static const _claveGuiaParaVos = 'guia_para_vos_vista';
  static const _claveElecciones = 'eleccion_para_vos';
  static const _claveLogrosVistos = 'logros_vistos';
  static const _claveHealthConnect = 'health_connect';

  /// Si la persona quiere sumar sus entrenamientos de Health Connect.
  Future<bool> cargarHealthConnect() async =>
      (await SharedPreferences.getInstance()).getBool(_claveHealthConnect) ?? false;

  Future<void> guardarHealthConnect(bool activo) async =>
      (await SharedPreferences.getInstance()).setBool(_claveHealthConnect, activo);

  /// Los logros que ya se festejaron. null si nunca se guardó (la primera
  /// vez se marcan todos los que ya estaban, sin festejo).
  Future<Set<String>?> cargarLogrosVistos() async =>
      (await SharedPreferences.getInstance()).getStringList(_claveLogrosVistos)?.toSet();

  Future<void> guardarLogrosVistos(Set<String> ids) async =>
      (await SharedPreferences.getInstance()).setStringList(_claveLogrosVistos, ids.toList()..sort());

  /// La receta elegida para cada comida en Para vos (nombre de la comida → id).
  Future<Map<String, String>> cargarElecciones() async {
    final texto = (await SharedPreferences.getInstance()).getString(_claveElecciones);
    return texto == null ? {} : (jsonDecode(texto) as Map<String, dynamic>).cast<String, String>();
  }

  Future<void> guardarElecciones(Map<String, String> e) async =>
      (await SharedPreferences.getInstance()).setString(_claveElecciones, jsonEncode(e));

  /// Si la persona ya cerró la explicación de Para vos.
  Future<bool> cargarGuiaVista() async =>
      (await SharedPreferences.getInstance()).getBool(_claveGuiaParaVos) ?? false;

  Future<void> guardarGuiaVista() async =>
      (await SharedPreferences.getInstance()).setBool(_claveGuiaParaVos, true);

  Future<Perfil?> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_clavePerfil);
    if (texto == null) return null;
    return Perfil.fromJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  Future<void> guardar(Perfil perfil) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clavePerfil, jsonEncode(perfil.toJson()));
  }

  Future<Preferencias> cargarPreferencias() async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_clavePreferencias);
    if (texto == null) return {};
    final mapa = jsonDecode(texto) as Map<String, dynamic>;
    return {
      for (final e in mapa.entries)
        e.key: PreferenciaAlimento.fromJson(e.value as Map<String, dynamic>),
    };
  }

  Future<void> guardarPreferencias(Preferencias preferencias) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _clavePreferencias,
      jsonEncode({for (final e in preferencias.entries) e.key: e.value.toJson()}),
    );
  }

  /// Lo que la persona paga por cada alimento, en pesos el kilo o litro.
  Future<Map<String, double>> cargarMisPrecios() async {
    final texto = (await SharedPreferences.getInstance()).getString(_claveMisPrecios);
    if (texto == null) return {};
    return {
      for (final e in (jsonDecode(texto) as Map<String, dynamic>).entries) e.key: (e.value as num).toDouble(),
    };
  }

  Future<void> guardarMisPrecios(Map<String, double> precios) async {
    await (await SharedPreferences.getInstance()).setString(_claveMisPrecios, jsonEncode(precios));
  }

  Future<List<EntradaDia>> cargarDia() async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_claveDia);
    if (texto == null) return [];
    return [
      for (final e in jsonDecode(texto) as List) EntradaDia.fromJson(e as Map<String, dynamic>),
    ];
  }

  Future<void> guardarDia(List<EntradaDia> dia) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_claveDia, jsonEncode([for (final e in dia) e.toJson()]));
  }

  Future<Diario> cargarDiario() async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_claveDiario);
    if (texto == null) return {};
    final json = jsonDecode(texto) as Map<String, dynamic>;
    return {
      for (final MapEntry(:key, :value) in json.entries)
        key: [for (final e in value as List) EntradaDia.fromJson(e as Map<String, dynamic>)],
    };
  }

  Future<void> guardarDiario(Diario diario) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_claveDiario, jsonEncode({
      for (final MapEntry(:key, :value) in diario.entries)
        if (value.isNotEmpty) key: [for (final e in value) e.toJson()],
    }));
  }
}
