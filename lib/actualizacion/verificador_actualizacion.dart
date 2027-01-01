import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:material_ui/material_ui.dart';
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'actualizacion.dart';
import '../l10n/traducir.dart';

/// Al abrir la app se fija si hay una versión nueva publicada y, si la hay,
/// ofrece instalarla. Solo corre en Android y en compilaciones release:
/// en debug y en los tests no sale a la red. Tampoco en la versión de
/// Play Store (sabor `play`): ahí actualiza Play, y Play no permite que una
/// app se instale versiones por su cuenta.
class VerificadorActualizacion extends StatefulWidget {
  const VerificadorActualizacion({super.key, required this.child, this.activo});

  final Widget child;

  /// Para forzarlo en un sentido u otro; por defecto, Android + release.
  final bool? activo;

  @override
  State<VerificadorActualizacion> createState() => _VerificadorActualizacionState();
}

class _VerificadorActualizacionState extends State<VerificadorActualizacion> {
  @override
  void initState() {
    super.initState();
    final activo = widget.activo ??
        (!kIsWeb && Platform.isAndroid && kReleaseMode && appFlavor != 'play');
    if (activo) unawaited(_verificar());
  }

  Future<void> _verificar() async {
    final info = await PackageInfo.fromPlatform();
    final instalado = int.tryParse(info.buildNumber) ?? 0;
    final publicada = await buscarVersionPublicada();
    if (publicada == null || !publicada.esMasNuevaQue(instalado) || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _DialogoActualizacion(version: publicada, versionActual: info.version),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _DialogoActualizacion extends StatefulWidget {
  const _DialogoActualizacion({required this.version, required this.versionActual});

  final VersionPublicada version;
  final String versionActual;

  @override
  State<_DialogoActualizacion> createState() => _DialogoActualizacionState();
}

class _DialogoActualizacionState extends State<_DialogoActualizacion> {
  StreamSubscription<OtaEvent>? _descarga;
  double? _progreso;
  String? _error;
  bool get _descargando => _descarga != null && _error == null;

  void _actualizar() {
    setState(() {
      _error = null;
      _progreso = 0;
    });
    _descarga = OtaUpdate()
        .execute(
          widget.version.urlApk,
          destinationFilename: 'recetas.apk',
          sha256checksum: widget.version.sha256,
        )
        .listen(_alEvento, onError: (Object e) => _fallo('No se pudo descargar.'.tr));
  }

  void _alEvento(OtaEvent e) {
    if (!mounted) return;
    switch (e.status) {
      case OtaStatus.DOWNLOADING:
        setState(() => _progreso = (double.tryParse(e.value ?? '') ?? 0) / 100);
      case OtaStatus.INSTALLING:
      case OtaStatus.INSTALLATION_DONE:
        // Android muestra su propio "¿Querés instalar esta actualización?".
        Navigator.of(context).pop();
      case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
        _fallo('Hace falta permitir que Cuchara instale apps. '
            'Activalo en el aviso de Android y volvé a tocar Actualizar.'.tr);
      case OtaStatus.CHECKSUM_ERROR:
        _fallo('El archivo llegó dañado. Probá de nuevo.'.tr);
      case OtaStatus.CANCELED:
        _fallo('Descarga cancelada.'.tr);
      default:
        _fallo('No se pudo actualizar (${e.value ?? e.status.name}).'.tr);
    }
  }

  void _fallo(String mensaje) {
    if (!mounted) return;
    setState(() {
      _error = mensaje;
      _progreso = null;
    });
    _descarga?.cancel();
    _descarga = null;
  }

  @override
  void dispose() {
    _descarga?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final v = widget.version;
    return AlertDialog(
      title: Text('Hay una versión nueva'.tr),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tenés la ${widget.versionActual}; ya está la ${v.nombre}.'.tr,
              style: tema.textTheme.bodyMedium),
          if (v.notas.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(v.notas, style: tema.textTheme.bodyMedium?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            )),
          ],
          if (_progreso != null) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(value: _progreso == 0 ? null : _progreso),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: tema.textTheme.bodyMedium?.copyWith(
              color: tema.colorScheme.error,
            )),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            if (_descargando) OtaUpdate().cancel();
            Navigator.of(context).pop();
          },
          child: Text(_descargando ? 'Cancelar'.tr : 'Más tarde'.tr),
        ),
        FilledButton(
          onPressed: _descargando ? null : _actualizar,
          child: Text('Actualizar'.tr),
        ),
      ],
    );
  }
}
