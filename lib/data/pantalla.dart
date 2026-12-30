import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Deja la pantalla del teléfono prendida, o la suelta. Lo resuelve
/// MainActivity.kt; donde no se puede, no hace nada.
final pantallaEncendidaProvider = Provider<Future<void> Function(bool)>((ref) => (encendida) async {
      try {
        await const MethodChannel('cuchara/apps').invokeMethod<void>('pantallaEncendida', encendida);
      } catch (e) {
        debugPrint('Pantalla: $e');
      }
    });
