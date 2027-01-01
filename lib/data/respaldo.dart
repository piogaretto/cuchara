import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/traducir.dart';
import '../models/pais.dart';
import '../state/alimentos_propios.dart';
import 'repositorio_perfil.dart';

/// Un problema con una copia, para mostrarle a la persona tal cual.
class ErrorRespaldo implements Exception {
  const ErrorRespaldo(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}

/// Lo que trae un archivo de respaldo.
class Respaldo {
  const Respaldo({required this.fecha, required this.datos});

  final DateTime fecha;

  /// Cada clave guardada en el teléfono con su valor.
  final Map<String, Object> datos;

  /// Cuántos días de diario trae.
  int get diasDeDiario => switch (datos['diario']) {
        final String t => (jsonDecode(t) as Map).length,
        _ => 0,
      };

  static const _formato = 1;

  String escribir() => jsonEncode({
        'app': 'cuchara',
        'formato': _formato,
        'fecha': fecha.toIso8601String(),
        'datos': datos,
      });

  static Respaldo leer(String texto) {
    try {
      final m = jsonDecode(texto.startsWith('\u{FEFF}') ? texto.substring(1) : texto) as Map<String, dynamic>;
      if (m['app'] != 'cuchara') throw const FormatException();
      if ((m['formato'] as int) > _formato) {
        throw ErrorRespaldo('Esa copia es de una versión más nueva de Cuchara. Actualizá la app y probá de nuevo.'.tr);
      }
      final r = Respaldo(
        fecha: DateTime.parse(m['fecha'] as String),
        datos: {
          for (final MapEntry(:key, :value) in (m['datos'] as Map<String, dynamic>).entries)
            if (!_queda(key))
              key: switch (value) {
                final List l => l.cast<String>().toList(),
                final String _ || final bool _ || final num _ => value as Object,
                _ => throw const FormatException(),
              },
        },
      );
      r.diasDeDiario; // que se pueda leer
      return r;
    } on ErrorRespaldo {
      rethrow;
    } catch (_) {
      throw ErrorRespaldo('Ese archivo no es una copia de Cuchara, o está dañado.'.tr);
    }
  }
}

/// Lo que es de este teléfono y no viaja en la copia: no se guarda ni se pisa
/// al recuperar. Todo lo demás va, así un dato nuevo de la app entra solo.
bool _queda(String clave) =>
    // La sesión abierta: con ella cualquiera entraría a la cuenta.
    clave.startsWith('sb-') ||
    clave.toLowerCase().startsWith('supabase') ||
    // Lo que ya se escribió en el Health Connect de este teléfono.
    clave == 'compartir_salud' ||
    clave == _claveAnterior ||
    clave == _claveFecha;

const _claveAnterior = 'respaldo_anterior';
const _claveFecha = 'respaldo_fecha';

/// Arma y recupera copias de todo lo que la app guarda en el teléfono.
class RepositorioRespaldo {
  /// Cuánto tiempo se puede deshacer una recuperación.
  static const plazoDeshacer = Duration(days: 7);

  Future<Respaldo> armar(DateTime ahora) async {
    final prefs = await SharedPreferences.getInstance();
    return Respaldo(
      fecha: ahora,
      datos: {
        for (final k in prefs.getKeys().toList()..sort())
          if (!_queda(k)) k: prefs.get(k)!,
      },
    );
  }

  /// Cuándo se guardó la última copia; null si nunca.
  Future<DateTime?> ultimaCopia() async =>
      DateTime.tryParse((await SharedPreferences.getInstance()).getString(_claveFecha) ?? '');

  Future<void> anotarCopia(DateTime ahora) async =>
      (await SharedPreferences.getInstance()).setString(_claveFecha, ahora.toIso8601String());

  /// Reemplaza lo que hay en el teléfono por [r]. Lo de antes queda guardado
  /// para poder [deshacer]. Si la app no puede leer lo que trae, vuelve todo
  /// como estaba y avisa.
  Future<void> recuperar(Respaldo r, DateTime ahora) async {
    final prefs = await SharedPreferences.getInstance();
    final antes = await armar(ahora);
    final anterior = prefs.getString(_claveAnterior);
    // Antes de tocar nada: si el teléfono se apaga a la mitad, no se pierde.
    await prefs.setString(_claveAnterior, antes.escribir());
    try {
      await _poner(prefs, r.datos);
      await _probar();
    } catch (_) {
      await _poner(prefs, antes.datos);
      await (anterior == null ? prefs.remove(_claveAnterior) : prefs.setString(_claveAnterior, anterior));
      throw ErrorRespaldo('No pudimos leer esa copia. Si la hiciste con una versión más nueva, actualizá Cuchara y probá de nuevo. Tus datos quedaron como estaban.'.tr);
    }
  }

  /// Cuándo se recuperó una copia, si todavía se puede deshacer.
  Future<DateTime?> paraDeshacer(DateTime ahora) async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_claveAnterior);
    if (texto == null) return null;
    try {
      final fecha = Respaldo.leer(texto).fecha;
      if (ahora.difference(fecha) <= plazoDeshacer) return fecha;
    } catch (_) {
      // Ilegible: no sirve para volver.
    }
    await prefs.remove(_claveAnterior);
    return null;
  }

  /// Vuelve a lo que había antes de [recuperar].
  Future<void> deshacer() async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_claveAnterior);
    if (texto == null) return;
    await _poner(prefs, Respaldo.leer(texto).datos);
    await prefs.remove(_claveAnterior);
  }

  Future<void> _poner(SharedPreferences prefs, Map<String, Object> datos) async {
    for (final k in prefs.getKeys().toList()) {
      if (!_queda(k) && !datos.containsKey(k)) await prefs.remove(k);
    }
    for (final MapEntry(key: k, value: v) in datos.entries) {
      await switch (v) {
        final String s => prefs.setString(k, s),
        final bool b => prefs.setBool(k, b),
        final int i => prefs.setInt(k, i),
        final double d => prefs.setDouble(k, d),
        final List l => prefs.setStringList(k, l.cast<String>()),
        _ => throw const FormatException(),
      };
    }
  }

  /// Lee todo como lo lee la app al abrir; falla si algo no se entiende.
  Future<void> _probar() async {
    final p = RepositorioPerfil();
    await p.cargar();
    await p.cargarDiario();
    await p.cargarPlan();
    await p.cargarDia();
    await p.cargarPesos();
    await p.cargarAjustePeso();
    await p.cargarPreferencias();
    (await p.cargarAlimentosPropios()).map(AlimentoPropio.fromJson).toList();
    await p.cargarPais();
    for (final pais in Pais.values) {
      await p.cargarMisPrecios(pais);
    }
    await p.cargarElecciones();
    await p.cargarRecordatorios();
    await p.cargarFavoritas();
    await p.cargarTengo();
    await p.cargarFechaTengo();
    await p.cargarLogrosVistos();
    await p.cargarGuiaVista();
    await p.cargarHealthConnect();
    await p.cargarPasosActivos();
    await p.cargarCopiaRecetas('mias');
    await p.cargarCopiaRecetas('guardadas');
  }
}
