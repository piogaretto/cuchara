import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../logic/calculo_calorico.dart';
import '../../models/necesidad.dart';
import '../../models/perfil.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import '../widgets/animaciones.dart';
import '../widgets/necesidades.dart';

void abrirBienvenida(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BienvenidaPage()));

/// Las cuatro preguntas de quien abre la app por primera vez: qué busca, cómo
/// es su cuerpo, cuánto se mueve y qué no come. Las kcal las calcula la app;
/// lo demás (presupuesto, proteína a mano…) queda para Perfil.
class BienvenidaPage extends ConsumerStatefulWidget {
  const BienvenidaPage({super.key});

  @override
  ConsumerState<BienvenidaPage> createState() => _BienvenidaPageState();
}

class _BienvenidaPageState extends ConsumerState<BienvenidaPage> {
  static const _pasos = 4;

  final _form = GlobalKey<FormState>();
  final _edad = TextEditingController();
  final _peso = TextEditingController();
  final _altura = TextEditingController();
  int _paso = 0;
  Objetivo? _objetivo;
  Sexo? _sexo;
  Actividad? _actividad;
  Set<Necesidad> _necesidades = const {};
  bool _intentado = false;
  bool _guardando = false;

  @override
  void dispose() {
    _edad.dispose();
    _peso.dispose();
    _altura.dispose();
    super.dispose();
  }

  double? _numero(TextEditingController c) => double.tryParse(c.text.replaceAll(',', '.'));

  Perfil get _perfil {
    final cuerpo = Perfil(
      gastoBase: 0,
      objetivo: _objetivo ?? Objetivo.mantener,
      sexo: _sexo,
      edad: _numero(_edad)?.round(),
      pesoKg: _numero(_peso),
      alturaCm: _numero(_altura),
    );
    return Perfil(
      gastoBase: (cuerpo.gastoBaseEstimado ?? 0).roundToDouble().clamp(800, 6000),
      // Un menor no baja de peso: se le explica al poner la edad.
      objetivo: cuerpo.objetivo,
      actividad: _actividad ?? Actividad.sedentaria,
      sexo: cuerpo.sexo,
      edad: cuerpo.edad,
      pesoKg: cuerpo.pesoKg,
      alturaCm: cuerpo.alturaCm,
      necesidades: _necesidades,
    );
  }

  bool get _puedeSeguir => switch (_paso) {
        0 => _objetivo != null,
        2 => _actividad != null,
        _ => true,
      };

  Future<void> _seguir() async {
    if (_paso == 1) {
      final bien = _form.currentState!.validate();
      if (!bien || _sexo == null) {
        setState(() => _intentado = true);
        return;
      }
    }
    FocusScope.of(context).unfocus();
    if (_paso < _pasos - 1) {
      setState(() => _paso++);
      return;
    }
    setState(() => _guardando = true);
    final navegador = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(perfilProvider.notifier).guardar(_perfil);
    navegador.pop();
    messenger.showSnackBar(SnackBar(content: Text('Listo, las recetas ya están ajustadas'.tr)));
  }

  void _volver() {
    FocusScope.of(context).unfocus();
    setState(() => _paso--);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final (titulo, bajada, contenido) = switch (_paso) {
      0 => ('¿Qué buscás?'.tr, 'Podés cambiarlo cuando quieras.'.tr, _objetivos()),
      1 => (
          'Contanos cómo sos'.tr,
          'Con esto calculamos cuánto gastás por día. No lo compartimos con nadie.'.tr,
          _cuerpo(),
        ),
      2 => ('¿Cuánto te movés?'.tr, 'Lo sumamos a lo que gastás por día.'.tr, _actividades()),
      _ => (
          '¿Hay algo que no comas?'.tr,
          'Marcá lo que vaya con vos, o seguí si comés de todo.'.tr,
          _comida(),
        ),
    };
    return PopScope(
      canPop: _paso == 0,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) _volver();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: () => Navigator.of(context).maybePop()),
          title: Text('Paso ${_paso + 1} de $_pasos'.tr, style: tema.textTheme.titleMedium),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: (_paso + 1) / _pasos),
              duration: duracion(context, 300),
              builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 4),
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  // Otro paso, otra lista: arranca desde arriba.
                  key: ValueKey(_paso),
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
                  children: [
                    Text(titulo, style: tema.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Text(
                      bajada,
                      style: tema.textTheme.bodyLarge?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 24),
                    ...contenido,
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _puedeSeguir && !_guardando ? _seguir : null,
                    child: Text(_paso == _pasos - 1 ? 'Ver mis recetas'.tr : 'Seguir'.tr),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _objetivos() => [
        for (final (o, icono, detalle) in [
          (Objetivo.bajar, Icons.trending_down, 'Comés un poco menos de lo que gastás.'.tr),
          (Objetivo.mantener, Icons.balance, 'Comés lo mismo que gastás.'.tr),
          (Objetivo.subir, Icons.trending_up, 'Comés un poco más de lo que gastás.'.tr),
        ])
          _Opcion(
            icono: icono,
            titulo: o.etiqueta,
            detalle: detalle,
            elegida: _objetivo == o,
            onTap: () => setState(() => _objetivo = o),
          ),
      ];

  List<Widget> _cuerpo() {
    final tema = Theme.of(context);
    String? Function(String?) rango(num min, num max, String unidad) => (v) {
          final n = double.tryParse((v ?? '').replaceAll(',', '.'));
          return n == null || n < min || n > max ? 'Entre $min y $max $unidad'.tr : null;
        };
    Widget campo(String etiqueta, String unidad, TextEditingController c, num min, num max, {bool ultimo = false}) =>
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: TextFormField(
            controller: c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            textInputAction: ultimo ? TextInputAction.done : TextInputAction.next,
            decoration: InputDecoration(labelText: etiqueta, suffixText: unidad),
            validator: rango(min, max, unidad),
            onChanged: (_) => setState(() {}),
          ),
        );
    return [
      SegmentedButton<Sexo>(
        showSelectedIcon: false,
        emptySelectionAllowed: true,
        segments: [for (final x in Sexo.values) ButtonSegment(value: x, label: Text(x.etiqueta))],
        selected: {?_sexo},
        onSelectionChanged: (s) => setState(() => _sexo = s.firstOrNull),
      ),
      if (_intentado && _sexo == null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Elegí una opción: las cuentas cambian según el sexo.'.tr,
            style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.error),
          ),
        ),
      Form(
        key: _form,
        autovalidateMode: _intentado ? AutovalidateMode.always : AutovalidateMode.disabled,
        child: Column(
          children: [
            campo('Edad'.tr, 'años'.tr, _edad, 14, 100),
            campo('Peso'.tr, 'kg', _peso, 30, 300),
            campo('Altura'.tr, 'cm', _altura, 120, 230, ultimo: true),
          ],
        ),
      ),
      if (_objetivo == Objetivo.bajar && _perfil.menor && (_numero(_edad) ?? 0) >= 14) ...[
        const SizedBox(height: 16),
        Text(
          'Hasta los 18 no buscamos bajar de peso: todavía estás creciendo. Si te preocupa tu peso, hablalo con un médico o nutricionista.'.tr,
          style: tema.textTheme.bodyMedium,
        ),
        const SizedBox(height: 4),
        Text('Armamos tus recetas para mantenerte.'.tr, style: tema.textTheme.bodyMedium),
      ],
      if (_perfil.noConvieneBajar && (_numero(_altura) ?? 0) >= 120 && (_numero(_peso) ?? 0) >= 30) ...[
        const SizedBox(height: 16),
        Text(
          'Para tu altura, tu peso ya está por debajo de lo saludable. Te conviene mantener o subir, y hablarlo con un médico.'.tr,
          style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.error),
        ),
      ],
    ];
  }

  List<Widget> _actividades() => [
        for (final (a, icono) in const [
          (Actividad.sedentaria, Icons.weekend_outlined),
          (Actividad.moderada, Icons.directions_walk),
          (Actividad.fuerza, Icons.fitness_center),
          (Actividad.resistencia, Icons.directions_run),
        ])
          _Opcion(
            icono: icono,
            titulo: a.etiqueta,
            detalle: a.descripcion,
            elegida: _actividad == a,
            onTap: () => setState(() => _actividad = a),
          ),
      ];

  List<Widget> _comida() {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final perfil = _perfil;
    final suave = tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant);
    return [
      for (final g in const [GrupoNecesidad.alimentacion, GrupoNecesidad.alergia]) ...[
        Text(g.etiqueta, style: tema.textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final n in Necesidad.values)
              if (n.grupo == g)
                FilterChip(
                  label: Text(n.etiqueta),
                  selected: _necesidades.contains(n),
                  onSelected: (_) => setState(() => _necesidades = alternarNecesidad(_necesidades, n)),
                ),
          ],
        ),
        const SizedBox(height: 20),
      ],
      if (_necesidades.any((n) => n.grupo == GrupoNecesidad.alergia)) ...[
        Text(
          'Revisamos los ingredientes, no las trazas ni las marcas: si tenés una alergia o sos celíaco, '
                  'leé siempre la etiqueta. Cuchara te orienta, pero no reemplaza a tu médico o nutricionista.'
              .tr,
          style: suave,
        ),
        const SizedBox(height: 12),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => NecesidadesPage(
              elegidas: _necesidades,
              onCambio: (n) => setState(() => _necesidades = n),
            ),
          )),
          icon: const Icon(Icons.add),
          label: Text('Salud, embarazo y más'.tr),
        ),
      ),
      const SizedBox(height: 16),
      Material(
        color: esquema.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tu meta: ${metaDiaria(perfil).round()} kcal por día'.tr,
                style: tema.textTheme.titleLarge?.copyWith(color: esquema.onSecondaryContainer, fontFeatures: cifras),
              ),
              if (perfil.objetivo == Objetivo.bajar && metaEnElMinimo(perfil)) ...[
                const SizedBox(height: 4),
                Text(
                  'Tu meta no baja de ${metaMinima(perfil).round()} kcal en un día sin entrenar: con menos es difícil cubrir lo que tu cuerpo necesita. Vas a bajar más despacio.'.tr,
                  style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSecondaryContainer),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                'La calculamos con tus datos. Si sabés la tuya, la cambiás en Perfil.'.tr,
                style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSecondaryContainer),
              ),
            ],
          ),
        ),
      ),
    ];
  }
}

/// Una respuesta para elegir de a una, grande para tocarla fácil.
class _Opcion extends StatelessWidget {
  const _Opcion({
    required this.icono,
    required this.titulo,
    required this.detalle,
    required this.elegida,
    required this.onTap,
  });

  final IconData icono;
  final String titulo;
  final String detalle;
  final bool elegida;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        selected: elegida,
        button: true,
        child: Material(
          color: esquema.surfaceContainerLow,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: elegida ? esquema.primary : Colors.transparent, width: 2),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(icono, color: esquema.primary),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(titulo, style: tema.textTheme.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          detalle,
                          style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Icon(
                    elegida ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: elegida ? esquema.primary : esquema.outline,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
