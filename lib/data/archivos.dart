import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// El selector de archivos del teléfono: la persona elige dónde dejar o de
/// dónde traer un archivo (Descargas, Drive…), sin dar permisos.
abstract class Archivos {
  /// false si la persona canceló. Falla si no se pudo escribir.
  Future<bool> guardar(String nombre, String texto);

  /// El contenido del archivo elegido, o null si canceló. Falla si no se
  /// pudo leer.
  Future<String?> abrir();
}

/// Lo resuelve MainActivity.kt.
class ArchivosDelTelefono implements Archivos {
  const ArchivosDelTelefono();

  static const _canal = MethodChannel('cuchara/archivos');

  @override
  Future<bool> guardar(String nombre, String texto) async =>
      await _canal.invokeMethod<bool>('guardar', {'nombre': nombre, 'texto': texto}) ?? false;

  @override
  Future<String?> abrir() => _canal.invokeMethod<String>('abrir');
}

final archivosProvider = Provider<Archivos>((ref) => const ArchivosDelTelefono());
