import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Abre el menú de compartir del teléfono (WhatsApp, Telegram, notas…) con
/// [texto]. En las pruebas, uno de mentira.
typedef Compartir = Future<void> Function(String texto, {String? asunto});

final compartirProvider = Provider<Compartir>(
  (ref) => (texto, {asunto}) async {
    await SharePlus.instance.share(ShareParams(text: texto, subject: asunto));
  },
);
