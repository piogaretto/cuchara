import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/productos.dart';
import '../../l10n/traducir.dart';
import '../../logic/producto.dart';
import '../../models/alimento.dart';
import '../../state/alimentos_propios.dart';
import '../widgets/hoja.dart';
import '../widgets/lector_codigos.dart';
import 'cargar_alimento_page.dart';

enum _Estado { leyendo, buscando, sinRespuesta, deBalanza, sinPermiso, sinCamara }

/// Busca un producto por su código de barras: primero entre los que ya tiene
/// la persona y después en Open Food Facts. Si no está, o los datos no
/// alcanzan, abre la carga a mano con lo que se sepa. Queda guardado como
/// alimento propio; cierra la página y devuelve el [Alimento].
class EscanearPage extends ConsumerStatefulWidget {
  const EscanearPage({super.key});

  @override
  ConsumerState<EscanearPage> createState() => _EscanearPageState();
}

class _EscanearPageState extends ConsumerState<EscanearPage> with WidgetsBindingObserver {
  _Estado _estado = _Estado.leyendo;
  String _codigo = '';

  /// La cámara se suelta al dejar la app. El pedido de permiso no la oculta.
  bool _enPantalla = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final enPantalla = switch (state) {
      AppLifecycleState.resumed => true,
      AppLifecycleState.inactive => _enPantalla,
      _ => false,
    };
    if (enPantalla == _enPantalla) return;
    setState(() {
      _enPantalla = enPantalla;
      // Puede volver de dar el permiso en los ajustes del teléfono.
      if (enPantalla && _estado == _Estado.sinPermiso) _estado = _Estado.leyendo;
    });
  }

  void _pasarA(_Estado estado) {
    if (mounted) setState(() => _estado = estado);
  }

  void _leido(String texto) {
    if (_estado != _Estado.leyendo) return;
    final codigo = leerCodigo(texto);
    if (codigo == null) return;
    HapticFeedback.mediumImpact();
    _buscar(codigo);
  }

  Future<void> _buscar(String codigo) async {
    _codigo = codigo;
    if (esDeBalanza(codigo)) return _pasarA(_Estado.deBalanza);
    _pasarA(_Estado.buscando);
    final propios = await ref.read(alimentosPropiosProvider.future);
    if (!mounted) return;
    final mio = propios.where((a) => a.codigo == codigo && !a.oculto).firstOrNull;
    if (mio != null) return Navigator.of(context).pop(mio.alimento);

    final Producto? encontrado;
    try {
      encontrado = await ref.read(buscadorProductosProvider).buscar(codigo);
    } on SinRespuesta {
      return _pasarA(_Estado.sinRespuesta);
    }
    if (!mounted) return;
    if (encontrado == null || !encontrado.completo || encontrado.dudoso) {
      return _cargar(encontrado ?? Producto(codigo: codigo));
    }
    final nuevo = encontrado.comoAlimento('${Alimento.prefijoPropio}${DateTime.now().millisecondsSinceEpoch}');
    await ref.read(alimentosPropiosProvider.notifier).guardar(nuevo);
    if (mounted) Navigator.of(context).pop(nuevo.alimento);
  }

  Future<void> _cargar(Producto producto) async {
    final a = await Navigator.of(context).push<Alimento>(
      MaterialPageRoute(builder: (_) => CargarAlimentoPage(producto: producto)),
    );
    if (!mounted) return;
    if (a != null) return Navigator.of(context).pop(a);
    _pasarA(_Estado.leyendo);
  }

  Future<void> _escribir() async {
    final codigo = await showDialog<String>(context: context, builder: (_) => const _EscribirCodigo());
    if (codigo != null && mounted) await _buscar(codigo);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final lector = ref.watch(lectorCodigosProvider);
    final (titulo, detalle) = switch (_estado) {
      _Estado.leyendo => ('Apuntá al código de barras'.tr, 'Acercá el paquete hasta que entre entero.'.tr),
      _Estado.buscando => ('Buscando el producto…'.tr, null),
      _Estado.sinRespuesta => (
          'No pudimos buscar el producto'.tr,
          'Fijate si tenés conexión. Los que ya escaneaste andan igual.'.tr,
        ),
      _Estado.deBalanza => (
          'Ese código es de la balanza del súper'.tr,
          'Cambia en cada paquete, así que no sirve para reconocerlo. Volvé y buscá el alimento por su nombre.'.tr,
        ),
      _Estado.sinPermiso => (
          'Cuchara no puede usar la cámara'.tr,
          'Si no aparece el pedido de permiso, activalo en los ajustes del teléfono. También podés escribir el número.'
              .tr,
        ),
      _Estado.sinCamara => (
          'No pudimos prender la cámara'.tr,
          'Probá de nuevo, o escribí el número que está debajo de las barras.'.tr,
        ),
    };
    final escribir = TextButton(onPressed: _escribir, child: Text('Escribir el número'.tr));
    Widget deNuevo(String texto) =>
        FilledButton(onPressed: () => _pasarA(_Estado.leyendo), child: Text(texto));

    return Scaffold(
      appBar: AppBar(title: Text('Escanear un producto'.tr)),
      body: Column(
        children: [
          Expanded(
            child: ColoredBox(
              color: Colors.black,
              child: SizedBox.expand(
                child: switch (_estado) {
                  _Estado.leyendo when _enPantalla && lector != null => Stack(
                      fit: StackFit.expand,
                      children: [
                        lector(
                          alLeer: _leido,
                          alFallar: (sinPermiso) => _pasarA(sinPermiso ? _Estado.sinPermiso : _Estado.sinCamara),
                        ),
                        const IgnorePointer(child: _Marco()),
                      ],
                    ),
                  _Estado.buscando => const Center(child: CircularProgressIndicator(color: Colors.white)),
                  _ => const SizedBox.shrink(),
                },
              ),
            ),
          ),
          BordeInferiorSeguro(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(titulo, style: tema.textTheme.titleLarge),
                        if (detalle != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            detalle,
                            style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...switch (_estado) {
                    _Estado.leyendo => [escribir],
                    _Estado.buscando => const [],
                    _Estado.sinRespuesta => [
                        FilledButton(onPressed: () => _buscar(_codigo), child: Text('Probar de nuevo'.tr)),
                        TextButton(
                          onPressed: () => _cargar(Producto(codigo: _codigo)),
                          child: Text('Cargarlo a mano'.tr),
                        ),
                      ],
                    _Estado.deBalanza => [deNuevo('Escanear otro'.tr)],
                    _Estado.sinPermiso || _Estado.sinCamara => [deNuevo('Probar de nuevo'.tr), escribir],
                  },
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dónde poner el código. Se lee en toda la imagen: es solo una guía.
class _Marco extends StatelessWidget {
  const _Marco();

  @override
  Widget build(BuildContext context) => Center(
        child: FractionallySizedBox(
          widthFactor: 0.78,
          child: AspectRatio(
            aspectRatio: 1.7,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
        ),
      );
}

/// Para cuando la cámara no lo lee. Devuelve el código ya revisado.
class _EscribirCodigo extends StatefulWidget {
  const _EscribirCodigo();

  @override
  State<_EscribirCodigo> createState() => _EscribirCodigoState();
}

class _EscribirCodigoState extends State<_EscribirCodigo> {
  final _control = TextEditingController();
  bool _mal = false;

  @override
  void dispose() {
    _control.dispose();
    super.dispose();
  }

  void _listo() {
    final codigo = leerCodigo(_control.text);
    if (codigo == null) return setState(() => _mal = true);
    Navigator.of(context).pop(codigo);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Escribir el número'.tr),
        content: TextField(
          controller: _control,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]'))],
          decoration: InputDecoration(
            helperText: 'El que está debajo de las barras'.tr,
            errorText: _mal ? 'Ese número no es de un producto. Revisá las cifras'.tr : null,
            errorMaxLines: 2,
          ),
          onChanged: (_) {
            if (_mal) setState(() => _mal = false);
          },
          onSubmitted: (_) => _listo(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text('Cancelar'.tr)),
          FilledButton(onPressed: _listo, child: Text('Buscar'.tr)),
        ],
      );
}
