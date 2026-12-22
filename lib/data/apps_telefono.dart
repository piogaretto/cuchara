import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Health Connect: una app hasta Android 13, parte del sistema desde el 14.
const paqueteHealthConnect = 'com.google.android.apps.healthdata';

/// Las otras apps del teléfono: cuáles están y abrirlas. Solo se puede
/// preguntar por las que están en `<queries>` del AndroidManifest.
abstract class AppsTelefono {
  /// De [paquetes], las instaladas.
  Future<Set<String>> instaladas(List<String> paquetes);

  /// El icono de la app en PNG, o null si no está instalada.
  Future<Uint8List?> icono(String paquete);

  /// false si no se pudo abrir.
  Future<bool> abrir(String paquete);

  /// Abre los ajustes de Health Connect. false si no se pudo.
  Future<bool> abrirHealthConnect();
}

/// Lo resuelve MainActivity.kt.
class AppsTelefonoReal implements AppsTelefono {
  const AppsTelefonoReal();

  static const _canal = MethodChannel('cuchara/apps');

  @override
  Future<Set<String>> instaladas(List<String> paquetes) async {
    try {
      return (await _canal.invokeListMethod<String>('instaladas', paquetes))?.toSet() ?? {};
    } catch (e) {
      debugPrint('Apps: $e');
      return {};
    }
  }

  @override
  Future<Uint8List?> icono(String paquete) async {
    try {
      return await _canal.invokeMethod<Uint8List>('icono', paquete);
    } catch (e) {
      debugPrint('Apps: $e');
      return null;
    }
  }

  @override
  Future<bool> abrir(String paquete) => _abrir('abrir', paquete);

  @override
  Future<bool> abrirHealthConnect() => _abrir('abrirHealthConnect');

  Future<bool> _abrir(String metodo, [String? paquete]) async {
    try {
      return await _canal.invokeMethod<bool>(metodo, paquete) ?? false;
    } catch (e) {
      debugPrint('Apps: $e');
      return false;
    }
  }
}

final appsTelefonoProvider = Provider<AppsTelefono>((ref) => const AppsTelefonoReal());

final iconoAppProvider = FutureProvider.autoDispose.family<Uint8List?, String>(
  (ref, paquete) => ref.watch(appsTelefonoProvider).icono(paquete),
);
