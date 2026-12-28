import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';

/// El buscador de todas las pantallas, con una cruz para borrar lo escrito.
class CampoBusqueda extends StatefulWidget {
  const CampoBusqueda({super.key, required this.pregunta, required this.alCambiar, this.autofoco = false});

  final String pregunta;

  /// Recibe lo escrito, sin espacios en las puntas.
  final ValueChanged<String> alCambiar;
  final bool autofoco;

  @override
  State<CampoBusqueda> createState() => _CampoBusquedaState();
}

class _CampoBusquedaState extends State<CampoBusqueda> {
  final _control = TextEditingController();

  @override
  void dispose() {
    _control.dispose();
    super.dispose();
  }

  void _cambio(String v) {
    setState(() {});
    widget.alCambiar(v.trim());
  }

  @override
  Widget build(BuildContext context) => SearchBar(
        controller: _control,
        autoFocus: widget.autofoco,
        hintText: widget.pregunta,
        leading: const Icon(Icons.search),
        elevation: const WidgetStatePropertyAll(0),
        textInputAction: TextInputAction.search,
        onChanged: _cambio,
        trailing: [
          if (_control.text.isNotEmpty)
            IconButton(
              tooltip: 'Borrar búsqueda'.tr,
              icon: const Icon(Icons.close),
              onPressed: () {
                _control.clear();
                _cambio('');
              },
            ),
        ],
      );
}
