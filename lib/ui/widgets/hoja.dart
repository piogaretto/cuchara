import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Abre una hoja inferior que nunca queda debajo de los botones virtuales
/// de Android (la app dibuja de borde a borde) ni del teclado.
///
/// El contenido recibe el espacio ya descontado: adentro el teclado y el
/// borde inferior valen cero, así nada se suma dos veces.
Future<T?> mostrarHoja<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool showDragHandle = false,
  bool useSafeArea = true,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: isScrollControlled,
  showDragHandle: showDragHandle,
  useSafeArea: useSafeArea,
  builder: (context) => BordeInferiorSeguro(child: Builder(builder: builder)),
);

/// Deja abajo lo que ocupe más: el teclado o la barra de navegación.
class BordeInferiorSeguro extends StatelessWidget {
  const BordeInferiorSeguro({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final abajo = max(mq.viewInsets.bottom, mq.viewPadding.bottom);
    return Padding(
      padding: EdgeInsets.only(bottom: abajo),
      child: MediaQuery(
        data: mq
            .removeViewInsets(removeBottom: true)
            .removePadding(removeBottom: true)
            .removeViewPadding(removeBottom: true),
        child: child,
      ),
    );
  }
}

/// Último sliver de una lista: espacio para que lo de abajo no quede tapado
/// por la barra de navegación del teléfono.
class FinSeguro extends StatelessWidget {
  const FinSeguro({super.key});

  @override
  Widget build(BuildContext context) =>
      SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom));
}
