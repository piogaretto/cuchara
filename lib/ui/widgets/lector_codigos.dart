import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../l10n/traducir.dart';

/// Arma la cámara que lee códigos de barras: avisa cada lectura y, si la
/// cámara no anda, llama a `alFallar` (true si falta el permiso).
typedef LectorCodigos = Widget Function({
  required void Function(String) alLeer,
  required void Function(bool sinPermiso) alFallar,
});

/// null donde no se puede escanear: no se ofrece.
final lectorCodigosProvider = Provider<LectorCodigos?>((ref) => kIsWeb || !Platform.isAndroid
    ? null
    : ({required alLeer, required alFallar}) => _Camara(alLeer: alLeer, alFallar: alFallar));

/// La cámara anda mientras esto está en pantalla. El código se lee en el
/// teléfono; la imagen no se guarda ni se manda.
class _Camara extends StatefulWidget {
  const _Camara({required this.alLeer, required this.alFallar});

  final void Function(String) alLeer;
  final void Function(bool sinPermiso) alFallar;

  @override
  State<_Camara> createState() => _CamaraState();
}

class _CamaraState extends State<_Camara> {
  final _control = MobileScannerController(
    formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA],
  );
  bool _fallo = false;

  @override
  void initState() {
    super.initState();
    _control.addListener(_cambio);
  }

  void _cambio() {
    final error = _control.value.error;
    if (error == null || _fallo || !mounted) return;
    _fallo = true;
    widget.alFallar(error.errorCode == MobileScannerErrorCode.permissionDenied);
  }

  @override
  void dispose() {
    _control.removeListener(_cambio);
    unawaited(_control.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _control,
            onDetect: (captura) {
              final texto = captura.barcodes.map((b) => b.rawValue).nonNulls.firstOrNull;
              if (texto != null && mounted) widget.alLeer(texto);
            },
            errorBuilder: (_, _) => const ColoredBox(color: Colors.black),
          ),
          Align(
            alignment: Alignment.bottomRight,
            child: ValueListenableBuilder(
              valueListenable: _control,
              builder: (context, estado, _) => estado.torchState == TorchState.unavailable
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.all(12),
                      child: IconButton.filledTonal(
                        tooltip: estado.torchState == TorchState.on ? 'Apagar la luz'.tr : 'Prender la luz'.tr,
                        icon: Icon(estado.torchState == TorchState.on ? Icons.flash_on : Icons.flash_off),
                        onPressed: _control.toggleTorch,
                      ),
                    ),
            ),
          ),
        ],
      );
}
