import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'actualizacion/verificador_actualizacion.dart';
import 'data/comunidad.dart';
import 'data/config_supabase.dart';
import 'models/pais.dart';
import 'state/providers.dart';
import 'state/comunidad.dart';
import 'ui/pages/explorar_page.dart';
import 'ui/pages/logros_page.dart';
import 'ui/pages/mi_dia_page.dart';
import 'ui/pages/para_vos_page.dart';
import 'ui/pages/perfil_page.dart';
import 'ui/raiz.dart';
import 'ui/tema/tema.dart';
import 'ui/widgets/animaciones.dart';
import 'ui/widgets/festejo_logros.dart';
import 'ui/widgets/health_connect.dart';
import 'ui/widgets/recordatorios.dart';
import 'l10n/traducir.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final overrides = <Override>[];
  if (supabaseConfigurado) {
    await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseClave);
    overrides.add(repositorioComunidadProvider.overrideWithValue(ComunidadSupabase(Supabase.instance.client)));
  }
  runApp(Raiz(overrides: overrides, child: const RecetasApp()));
}

class RecetasApp extends ConsumerStatefulWidget {
  const RecetasApp({super.key});

  @override
  ConsumerState<RecetasApp> createState() => _RecetasAppState();
}

class _RecetasAppState extends ConsumerState<RecetasApp> {
  /// La pestaña abierta, para volver a ella cuando la app se rearma al
  /// cambiar de país (eso pasa desde Perfil).
  int _pestana = 0;

  @override
  Widget build(BuildContext context) {
    // El país fija la moneda y el idioma. Los formatos y las traducciones
    // lo leen de [paisActual]; al cambiar, la clave rearma toda la app.
    final Pais pais = ref.watch(paisProvider).value ?? ref.watch<Pais>(paisDetectadoProvider);
    paisActual = pais;
    return MaterialApp(
      key: ValueKey(pais),
      title: 'Cuchara',
      debugShowCheckedModeBanner: false,
      theme: construirTema(Brightness.light),
      darkTheme: construirTema(Brightness.dark),
      themeMode: ThemeMode.system,
      home: VerificadorActualizacion(
        child: RefrescarAlVolver(
          child: Inicio(pestanaInicial: _pestana, alCambiarPestana: (i) => _pestana = i),
        ),
      ),
    );
  }
}

class Inicio extends StatefulWidget {
  const Inicio({super.key, this.pestanaInicial = 0, this.alCambiarPestana});

  final int pestanaInicial;
  final ValueChanged<int>? alCambiarPestana;

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  late int _indice = widget.pestanaInicial;

  @override
  void initState() {
    super.initState();
    // Después de recuperar una copia la app se arma de nuevo: acá lo cuenta.
    if (Raiz.hayAviso(context)) _avisar();
  }

  Future<void> _avisar() async {
    // Si la copia es de otro país, la app se arma otra vez al leerlo: el
    // aviso lo da la que queda.
    await ProviderScope.containerOf(context, listen: false).read(paisProvider.future);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final aviso = Raiz.tomarAviso(context);
    if (aviso != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(aviso)));
  }

  void _irA(int indice) {
    setState(() => _indice = indice);
    widget.alCambiarPestana?.call(indice);
  }

  static List<(IconData, IconData, String)> get _destinos => [
    (Icons.restaurant_outlined, Icons.restaurant, 'Para vos'.tr),
    (Icons.search_outlined, Icons.search, 'Explorar'.tr),
    (Icons.donut_large_outlined, Icons.donut_large, 'Mi día'.tr),
    (Icons.person_outline, Icons.person, 'Perfil'.tr),
  ];

  @override
  Widget build(BuildContext context) {
    final paginas = [
      ParaVosPage(alIrAPerfil: () => _irA(3)),
      const ExplorarPage(),
      MiDiaPage(alIrAPerfil: () => _irA(3)),
      PerfilPage(alGuardar: () => _irA(0)),
    ];
    final contenido = ProgramarRecordatorios(
      // Tocar un recordatorio abre Para vos, con las recetas para lo que falta.
      alTocar: () {
        Navigator.of(context).popUntil((r) => r.isFirst);
        _irA(0);
      },
      child: FestejoLogros(
        alVerLogros: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LogrosPage())),
        child: _CambioDePestana(
          indice: _indice,
          child: IndexedStack(index: _indice, children: paginas),
        ),
      ),
    );

    // Atrás vuelve a Para vos antes de salir de la app.
    Widget conAtras(Widget pantalla) => PopScope(
      canPop: _indice == 0,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) _irA(0);
      },
      child: pantalla,
    );

    // Teléfono: barra inferior. Tablet o pantalla ancha: riel lateral.
    final ancho = MediaQuery.sizeOf(context).width >= 600;
    if (ancho) {
      return conAtras(Scaffold(
        body: Row(
          children: [
            SafeArea(
              child: NavigationRail(
                selectedIndex: _indice,
                onDestinationSelected: _irA,
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (final d in _destinos)
                    NavigationRailDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: Text(d.$3)),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: contenido),
          ],
        ),
      ));
    }
    return conAtras(Scaffold(
      body: contenido,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indice,
        onDestinationSelected: _irA,
        destinations: [
          for (final d in _destinos) NavigationDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: d.$3),
        ],
      ),
    ));
  }
}

/// Al cambiar de pestaña, la nueva aparece con un fundido y sube apenas.
class _CambioDePestana extends StatefulWidget {
  const _CambioDePestana({required this.indice, required this.child});

  final int indice;
  final Widget child;

  @override
  State<_CambioDePestana> createState() => _CambioDePestanaState();
}

class _CambioDePestanaState extends State<_CambioDePestana> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 260), value: 1);
  late final _curva = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void didUpdateWidget(_CambioDePestana old) {
    super.didUpdateWidget(old);
    if (old.indice != widget.indice && !sinAnimaciones(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 0.3, end: 1.0).animate(_curva),
    child: SlideTransition(
      position: Tween(begin: const Offset(0, 0.015), end: Offset.zero).animate(_curva),
      child: widget.child,
    ),
  );
}
