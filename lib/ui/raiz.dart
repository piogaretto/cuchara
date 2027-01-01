import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Envuelve la app con su estado. [reiniciar] la arma de nuevo desde lo que
/// hay guardado en el teléfono, como si se acabara de abrir.
class Raiz extends StatefulWidget {
  const Raiz({super.key, this.overrides = const [], required this.child});

  final List<Override> overrides;
  final Widget child;

  /// [aviso] se muestra al volver a aparecer la app.
  static void reiniciar(BuildContext context, {String? aviso}) =>
      context.findAncestorStateOfType<_RaizState>()?._reiniciar(aviso);

  static bool hayAviso(BuildContext context) => context.findAncestorStateOfType<_RaizState>()?._aviso != null;

  /// El aviso pendiente, una sola vez.
  static String? tomarAviso(BuildContext context) {
    final raiz = context.findAncestorStateOfType<_RaizState>();
    final aviso = raiz?._aviso;
    raiz?._aviso = null;
    return aviso;
  }

  @override
  State<Raiz> createState() => _RaizState();
}

class _RaizState extends State<Raiz> {
  Key _clave = UniqueKey();
  String? _aviso;

  void _reiniciar(String? aviso) => setState(() {
        _aviso = aviso;
        _clave = UniqueKey();
      });

  @override
  Widget build(BuildContext context) =>
      ProviderScope(key: _clave, overrides: widget.overrides, child: widget.child);
}
