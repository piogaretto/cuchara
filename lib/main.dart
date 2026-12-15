import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'actualizacion/verificador_actualizacion.dart';
import 'ui/pages/explorar_page.dart';
import 'ui/pages/mi_dia_page.dart';
import 'ui/pages/para_vos_page.dart';
import 'ui/pages/perfil_page.dart';
import 'ui/tema/tema.dart';

void main() {
  runApp(const ProviderScope(child: RecetasApp()));
}

class RecetasApp extends StatelessWidget {
  const RecetasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Recetas',
      debugShowCheckedModeBanner: false,
      theme: construirTema(Brightness.light),
      darkTheme: construirTema(Brightness.dark),
      themeMode: ThemeMode.system,
      home: const VerificadorActualizacion(child: Inicio()),
    );
  }
}

class Inicio extends StatefulWidget {
  const Inicio({super.key});

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  int _indice = 0;

  void _irA(int indice) => setState(() => _indice = indice);

  static const _destinos = [
    (Icons.restaurant_outlined, Icons.restaurant, 'Para vos'),
    (Icons.search_outlined, Icons.search, 'Explorar'),
    (Icons.donut_large_outlined, Icons.donut_large, 'Mi día'),
    (Icons.person_outline, Icons.person, 'Perfil'),
  ];

  @override
  Widget build(BuildContext context) {
    final paginas = [
      ParaVosPage(alIrAPerfil: () => _irA(3)),
      const ExplorarPage(),
      MiDiaPage(alIrAPerfil: () => _irA(3)),
      PerfilPage(alGuardar: () => _irA(0)),
    ];
    final contenido = IndexedStack(index: _indice, children: paginas);

    // Teléfono: barra inferior. Tablet o pantalla ancha: riel lateral.
    final ancho = MediaQuery.sizeOf(context).width >= 600;
    if (ancho) {
      return Scaffold(
        body: Row(
          children: [
            SafeArea(
              child: NavigationRail(
                selectedIndex: _indice,
                onDestinationSelected: _irA,
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (final d in _destinos)
                    NavigationRailDestination(
                      icon: Icon(d.$1),
                      selectedIcon: Icon(d.$2),
                      label: Text(d.$3),
                    ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: contenido),
          ],
        ),
      );
    }
    return Scaffold(
      body: contenido,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indice,
        onDestinationSelected: _irA,
        destinations: [
          for (final d in _destinos)
            NavigationDestination(
              icon: Icon(d.$1),
              selectedIcon: Icon(d.$2),
              label: d.$3,
            ),
        ],
      ),
    );
  }
}
