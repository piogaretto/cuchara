import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../logic/compartir_salud.dart';
import '../logic/recordatorios.dart';
import '../models/dia.dart';
import '../models/diario.dart';
import '../models/pais.dart';
import '../models/perfil.dart';
import '../models/peso.dart';
import '../models/preferencias.dart';

/// Recetas bajadas del servidor, como filas de la base, y de qué cuenta son.
typedef CopiaRecetas = ({String cuenta, List<Map<String, dynamic>> filas});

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
  static const _clavePais = 'pais';
  static const _claveRecordatorios = 'recordatorios';
  static const _clavePesos = 'pesos';
  static const _claveAjustePeso = 'ajuste_peso';
  static const _claveCompartir = 'compartir_salud';

  /// Las pesadas anotadas a mano en Cuchara.
  Future<List<RegistroPeso>> cargarPesos() async {
    final texto = (await SharedPreferences.getInstance()).getString(_clavePesos);
    if (texto == null) return [];
    return [for (final e in jsonDecode(texto) as List) RegistroPeso.fromJson(e as Map<String, dynamic>)];
  }

  Future<void> guardarPesos(List<RegistroPeso> pesos) async =>
      (await SharedPreferences.getInstance()).setString(_clavePesos, jsonEncode([for (final p in pesos) p.toJson()]));

  Future<AjustePeso> cargarAjustePeso() async {
    final texto = (await SharedPreferences.getInstance()).getString(_claveAjustePeso);
    if (texto == null) return const AjustePeso();
    return AjustePeso.fromJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  Future<void> guardarAjustePeso(AjustePeso a) async =>
      (await SharedPreferences.getInstance()).setString(_claveAjustePeso, jsonEncode(a.toJson()));
  static const _claveTengo = 'lista_compras_tengo';

  /// El país que eligió la persona; null si nunca eligió (automático).
  Future<Pais?> cargarPais() async => Pais.porCodigo((await SharedPreferences.getInstance()).getString(_clavePais));

  Future<void> guardarPais(Pais? pais) async {
    final prefs = await SharedPreferences.getInstance();
    if (pais == null) {
      await prefs.remove(_clavePais);
    } else {
      await prefs.setString(_clavePais, pais.codigo);
    }
  }

  /// Los precios propios de Uruguay quedan en la clave de siempre; los de
  /// otros países, aparte, porque están en otra moneda.
  static String _claveMisPreciosDe(Pais pais) =>
      pais == Pais.uruguay ? _claveMisPrecios : '${_claveMisPrecios}_${pais.codigo}';

  /// Si la persona quiere sumar sus entrenamientos de Health Connect.
  Future<bool> cargarHealthConnect() async =>
      (await SharedPreferences.getInstance()).getBool(_claveHealthConnect) ?? false;

  Future<void> guardarHealthConnect(bool activo) async =>
      (await SharedPreferences.getInstance()).setBool(_claveHealthConnect, activo);

  static const _clavePasosActivos = 'pasos_activos';

  /// Si la persona quiere ver sus pasos.
  Future<bool> cargarPasosActivos() async =>
      (await SharedPreferences.getInstance()).getBool(_clavePasosActivos) ?? false;

  Future<void> guardarPasosActivos(bool activo) async =>
      (await SharedPreferences.getInstance()).setBool(_clavePasosActivos, activo);

  /// Qué se les pasa a otras apps por Health Connect y qué se mandó ya.
  Future<AjusteCompartir> cargarCompartir() async {
    final texto = (await SharedPreferences.getInstance()).getString(_claveCompartir);
    if (texto == null) return const AjusteCompartir();
    return AjusteCompartir.fromJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  Future<void> guardarCompartir(AjusteCompartir a) async =>
      (await SharedPreferences.getInstance()).setString(_claveCompartir, jsonEncode(a.toJson()));

  /// Qué recordatorios quiere la persona y a qué hora.
  Future<AjustesRecordatorios> cargarRecordatorios() async {
    final texto = (await SharedPreferences.getInstance()).getString(_claveRecordatorios);
    if (texto == null) return const AjustesRecordatorios();
    return AjustesRecordatorios.fromJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  Future<void> guardarRecordatorios(AjustesRecordatorios a) async =>
      (await SharedPreferences.getInstance()).setString(_claveRecordatorios, jsonEncode(a.toJson()));

  /// Lo que se tildó en la lista de compras porque ya está en casa.
  Future<Set<String>> cargarTengo() async =>
      (await SharedPreferences.getInstance()).getStringList(_claveTengo)?.toSet() ?? {};

  Future<void> guardarTengo(Set<String> ids) async =>
      (await SharedPreferences.getInstance()).setStringList(_claveTengo, ids.toList()..sort());

  /// El último día que se tildó algo en la lista de compras (`aaaa-mm-dd`).
  Future<String?> cargarFechaTengo() async => (await SharedPreferences.getInstance()).getString('${_claveTengo}_fecha');

  Future<void> guardarFechaTengo(String fecha) async =>
      (await SharedPreferences.getInstance()).setString('${_claveTengo}_fecha', fecha);

  /// Los ids de las recetas marcadas como favoritas.
  Future<Set<String>> cargarFavoritas() async =>
      (await SharedPreferences.getInstance()).getStringList('favoritas')?.toSet() ?? {};

  Future<void> guardarFavoritas(Set<String> ids) async =>
      (await SharedPreferences.getInstance()).setStringList('favoritas', ids.toList()..sort());

  /// Las recetas planificadas para los días que vienen, por fecha.
  Future<Diario> cargarPlan() async => _diarioDe((await SharedPreferences.getInstance()).getString('plan'));

  Future<void> guardarPlan(Diario plan) async =>
      (await SharedPreferences.getInstance()).setString('plan', _textoDe(plan));

  /// Los alimentos que cargó la persona (ver `state/alimentos_propios.dart`).
  Future<List<Map<String, dynamic>>> cargarAlimentosPropios() async {
    final texto = (await SharedPreferences.getInstance()).getString('alimentos_propios');
    return texto == null ? [] : (jsonDecode(texto) as List).cast<Map<String, dynamic>>();
  }

  Future<void> guardarAlimentosPropios(List<Map<String, dynamic>> alimentos) async =>
      (await SharedPreferences.getInstance()).setString('alimentos_propios', jsonEncode(alimentos));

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

  /// Lo que la persona paga por cada alimento, el kilo o litro en la moneda
  /// de [pais].
  Future<Map<String, double>> cargarMisPrecios([Pais pais = Pais.uruguay]) async {
    final texto = (await SharedPreferences.getInstance()).getString(_claveMisPreciosDe(pais));
    if (texto == null) return {};
    return {
      for (final e in (jsonDecode(texto) as Map<String, dynamic>).entries) e.key: (e.value as num).toDouble(),
    };
  }

  Future<void> guardarMisPrecios(Map<String, double> precios, [Pais pais = Pais.uruguay]) async {
    await (await SharedPreferences.getInstance()).setString(_claveMisPreciosDe(pais), jsonEncode(precios));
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

  Future<Diario> cargarDiario() async => _diarioDe((await SharedPreferences.getInstance()).getString(_claveDiario));

  Future<void> guardarDiario(Diario diario) async =>
      (await SharedPreferences.getInstance()).setString(_claveDiario, _textoDe(diario));

  /// La última copia que se bajó de las recetas de la comunidad de [lista]
  /// (`mias` o `guardadas`), para tenerlas sin conexión.
  Future<CopiaRecetas?> cargarCopiaRecetas(String lista) async {
    final texto = (await SharedPreferences.getInstance()).getString('copia_recetas_$lista');
    if (texto == null) return null;
    final m = jsonDecode(texto) as Map<String, dynamic>;
    return (cuenta: m['cuenta'] as String, filas: (m['filas'] as List).cast<Map<String, dynamic>>());
  }

  /// null la borra.
  Future<void> guardarCopiaRecetas(String lista, CopiaRecetas? copia) async {
    final prefs = await SharedPreferences.getInstance();
    if (copia == null) {
      await prefs.remove('copia_recetas_$lista');
    } else {
      await prefs.setString('copia_recetas_$lista', jsonEncode({'cuenta': copia.cuenta, 'filas': copia.filas}));
    }
  }

  static Diario _diarioDe(String? texto) => texto == null
      ? {}
      : {
          for (final MapEntry(:key, :value) in (jsonDecode(texto) as Map<String, dynamic>).entries)
            key: [for (final e in value as List) EntradaDia.fromJson(e as Map<String, dynamic>)],
        };

  static String _textoDe(Diario diario) => jsonEncode({
        for (final MapEntry(:key, :value) in diario.entries)
          if (value.isNotEmpty) key: [for (final e in value) e.toJson()],
      });
}
