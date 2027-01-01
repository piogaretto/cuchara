import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/calculo_calorico.dart';
import '../../logic/peso.dart';
import '../../logic/presupuesto.dart';
import '../../models/necesidad.dart';
import '../../models/pais.dart';
import '../../models/perfil.dart';
import '../../models/preferencias.dart';
import '../../models/receta.dart';
import '../../models/diario.dart';
import '../../state/comunidad.dart';
import '../../state/entrenamientos.dart';
import '../../state/providers.dart';
import '../widgets/health_connect.dart';
import '../widgets/peso.dart';
import '../../logic/texto.dart';
import '../tema/tema.dart';
import 'logros_page.dart';
import '../widgets/hoja_alimento.dart';
import 'comunidad/seccion_cuenta.dart';
import 'ajustes_page.dart';
import '../widgets/animaciones.dart';
import '../widgets/comunes.dart';
import '../widgets/hoja.dart';
import '../widgets/necesidades.dart';
import '../../l10n/traducir.dart';

class PerfilPage extends ConsumerStatefulWidget {
  const PerfilPage({super.key, required this.alGuardar});

  final VoidCallback alGuardar;

  @override
  ConsumerState<PerfilPage> createState() => _PerfilPageState();
}

class _PerfilPageState extends ConsumerState<PerfilPage> {
  final _form = GlobalKey<FormState>();
  final _base = TextEditingController();
  final _extra = TextEditingController();
  final _edad = TextEditingController();
  final _peso = TextEditingController();
  final _altura = TextEditingController();
  final _presupuesto = TextEditingController();
  Objetivo _objetivo = Objetivo.mantener;
  Ritmo _ritmo = Ritmo.normal;
  Actividad _actividad = Actividad.sedentaria;
  Set<Necesidad> _necesidades = const {};

  /// Proteína por kilo elegida a mano; null: la sugerida para la actividad.
  double? _proteinaPorKg;
  Sexo? _sexo;
  bool _cargado = false;
  Timer? _guardarCambios;

  @override
  void dispose() {
    _base.dispose();
    _extra.dispose();
    _edad.dispose();
    _peso.dispose();
    _altura.dispose();
    _presupuesto.dispose();
    _guardarCambios?.cancel();
    super.dispose();
  }

  void _completarDesde(Perfil? p) {
    if (_cargado) return;
    _cargado = true;
    if (p == null) return;
    _base.text = p.gastoBase.round().toString();
    _extra.text = p.gastoExtraPuesto?.round().toString() ?? '';
    _objetivo = p.objetivo;
    _ritmo = p.ritmo;
    _actividad = p.actividad;
    _necesidades = p.necesidades;
    _proteinaPorKg = p.proteinaPorKg;
    _sexo = p.sexo;
    _edad.text = p.edad?.toString() ?? '';
    _peso.text = p.pesoKg == null ? '' : cantidadLegible(p.pesoKg!);
    _altura.text = p.alturaCm?.round().toString() ?? '';
    _presupuesto.text = p.presupuestoMensual?.round().toString() ?? '';
  }

  double? _numero(TextEditingController c) => double.tryParse(c.text.replaceAll(',', '.'));

  String? Function(String?) _rango(double min, double max, String unidad) => (v) {
        if (v == null || v.isEmpty) return null;
        final n = double.tryParse(v.replaceAll(',', '.'));
        if (n == null || n < min || n > max) {
          return 'Tiene que estar entre ${cantidadLegible(min)} y ${cantidadLegible(max)} $unidad'.tr;
        }
        return null;
      };

  /// El gasto de un día sin entrenar según el cuerpo, si están los datos.
  double? get _gastoEstimado => _cuerpo.gastoBaseEstimado;

  /// Perfil sin el gasto, solo para lo que sale del cuerpo y lo elegido.
  Perfil get _cuerpo => Perfil(
        gastoBase: 0,
        objetivo: _objetivo,
        actividad: _actividad,
        necesidades: _necesidades,
        sexo: _sexo,
        edad: _numero(_edad)?.round(),
        pesoKg: _numero(_peso),
        alturaCm: _numero(_altura),
      );

  /// Bajar de peso depende de la edad: para elegirlo hace falta saberla. A
  /// quien ya lo tenía sin edad no se le traba el resto del perfil.
  String? _validarEdad(String? v) {
    final guardado = ref.read(perfilProvider).value;
    final yaEstaba = guardado?.objetivo == Objetivo.bajar && guardado?.edad == null;
    if ((v ?? '').isEmpty && _objetivo == Objetivo.bajar && !yaEstaba) return 'Poné tu edad'.tr;
    return _rango(14, 100, 'años'.tr)(v);
  }

  String? _validarBase(String? v) {
    // Vacío vale si se puede calcular con los datos del cuerpo.
    if ((v ?? '').isEmpty && _gastoEstimado != null) return null;
    final n = int.tryParse(v ?? '');
    if (n == null) return 'Completá tu cuerpo o poné cuántas kcal gastás en un día normal'.tr;
    if (n < 800 || n > 6000) return 'Tiene que estar entre 800 y 6000 kcal'.tr;
    return null;
  }

  String? _validarExtra(String? v) {
    if (v == null || v.isEmpty) return null;
    final n = int.tryParse(v);
    if (n == null || n > 4000) return 'Tiene que estar entre 0 y 4000 kcal'.tr;
    return null;
  }

  Perfil? _perfilActual() {
    final base = _base.text.isEmpty ? _gastoEstimado?.round() : int.tryParse(_base.text);
    if (base == null || base < 800) return null;
    final cuerpo = _cuerpo;
    return Perfil(
      gastoBase: base.toDouble(),
      gastoExtraPuesto: int.tryParse(_extra.text)?.toDouble(),
      objetivo: cuerpo.objetivo,
      sexo: cuerpo.sexo,
      edad: cuerpo.edad,
      pesoKg: cuerpo.pesoKg,
      alturaCm: cuerpo.alturaCm,
      presupuestoMensual: _numero(_presupuesto),
      actividad: _actividad,
      proteinaPorKg: _proteinaPorKg,
      ritmo: _ritmo,
      necesidades: _necesidades,
      // Lo pone la balanza (ver state/peso.dart), no el formulario.
      ajusteKcal: ref.read(perfilProvider).value?.ajusteKcal ?? 0,
    );
  }

  final _claveEdad = GlobalKey();
  final _clavePeso = GlobalKey();
  final _claveAltura = GlobalKey();
  final _claveBase = GlobalKey();
  final _claveExtra = GlobalKey();
  final _clavePresupuesto = GlobalKey();

  /// Los campos con problemas, de arriba a abajo. Se valida sin mostrar
  /// errores: el formulario los muestra recién al tocar el botón.
  List<GlobalKey> get _conError => [
        if (_validarEdad(_edad.text) != null) _claveEdad,
        if (_rango(30, 300, '')(_peso.text) != null) _clavePeso,
        if (_rango(120, 230, '')(_altura.text) != null) _claveAltura,
        if (_validarBase(_base.text) != null) _claveBase,
        if (_validarExtra(_extra.text) != null) _claveExtra,
        if (_rango(paisActual.presupuestoMinimo, paisActual.presupuestoMaximo, '')(_presupuesto.text) != null)
          _clavePresupuesto,
      ];

  bool get _valido => _conError.isEmpty;

  /// Ya se tocó el botón con algo mal: desde ahí los errores se actualizan
  /// solos, para que se borren al corregirlos.
  bool _intentado = false;

  /// Los cambios se aplican solos, sin tocar "Guardar": así Para vos (las
  /// kcal, la proteína, el presupuesto) cambia apenas se escribe un número
  /// válido. Solo si ya hay perfil: la primera vez se guarda con el botón.
  void _cambio([VoidCallback? f]) {
    setState(f ?? () {});
    _guardarCambios?.cancel();
    _guardarCambios = Timer(const Duration(milliseconds: 500), () {
      final guardado = ref.read(perfilProvider).value;
      if (guardado == null || !mounted || !_valido) return;
      final nuevo = _perfilActual();
      if (nuevo == null || _iguales(nuevo, guardado)) return;
      ref.read(perfilProvider.notifier).guardar(nuevo);
    });
  }

  static bool _iguales(Perfil a, Perfil b) => a.toJson().toString() == b.toJson().toString();

  Future<void> _guardar() async {
    if (_conError.firstOrNull case final campo?) {
      setState(() => _intentado = true);
      _form.currentState!.validate();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Falta completar o corregir un dato.'.tr)));
      if (campo.currentContext case final c?) {
        await Scrollable.ensureVisible(c, alignment: 0.3, duration: duracion(c, 350), curve: Curves.easeOut);
      }
      return;
    }
    _guardarCambios?.cancel();
    await ref.read(perfilProvider.notifier).guardar(_perfilActual()!);
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Listo, las recetas ya están ajustadas'.tr)));
    widget.alGuardar();
  }

  @override
  Widget build(BuildContext context) {
    final perfil = ref.watch(perfilProvider);
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;

    final conCuenta = ref.watch(cuentaProvider).value != null;

    // Si el presupuesto cambia desde Para vos, el campo lo sigue.
    ref.listen(perfilProvider, (antes, nuevo) {
      // Se armó en la bienvenida con esta pantalla ya abierta y vacía.
      if (nuevo.value case final p? when _cargado && antes?.value == null) {
        _cargado = false;
        _completarDesde(p);
      }
      final p = nuevo.value?.presupuestoMensual;
      if (_cargado && p != _numero(_presupuesto)) {
        _presupuesto.text = p?.round().toString() ?? '';
      }
      // Y el peso, cuando lo trae la balanza.
      final kg = nuevo.value?.pesoKg;
      if (_cargado && kg != null && kg != _numero(_peso)) {
        _peso.text = cantidadLegible(kg);
      }
    });

    if (perfil.isLoading) return const Center(child: CircularProgressIndicator());
    _completarDesde(perfil.value);
    // Con Health Connect, el gasto extra de hoy es lo que se quemó de más hoy.
    final conHealthConnect = ref.watch(entrenamientosProvider(claveFecha(ref.watch(hoyProvider)))).value;
    final vista = switch ((_perfilActual(), conHealthConnect)) {
      (final p?, final e?) => p.conGastoExtra(e.extra),
      (final p, _) => p,
    };

    return Form(
      key: _form,
      onChanged: _cambio,
      autovalidateMode: _intentado ? AutovalidateMode.always : AutovalidateMode.disabled,
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverAppBar.large(
            title: Text('Tu perfil'.tr),
            actions: [
              IconButton(
                tooltip: 'Logros'.tr,
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LogrosPage())),
                icon: const Icon(Icons.emoji_events_outlined),
              ),
              IconButton(
                tooltip: 'Ajustes'.tr,
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AjustesPage())),
                icon: const Icon(Icons.settings_outlined),
              ),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            // En una columna y no en una lista perezosa: así todos los campos
            // existen y se puede ir al que falta.
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (conCuenta) const TarjetaCuenta(),
                  Bloque(
                    titulo: 'Tu cuerpo'.tr,
                    icono: Icons.accessibility_new,
                    bajada: 'Con esto calculamos cuánto te conviene comer en cada comida y '
                        'qué nutrientes necesita tu cuerpo por día.'.tr,
                    children: [
                      SegmentedButton<Sexo>(
                        showSelectedIcon: false,
                        emptySelectionAllowed: true,
                        segments: [
                          for (final x in Sexo.values) ButtonSegment(value: x, label: Text(x.etiqueta)),
                        ],
                        selected: {?_sexo},
                        onSelectionChanged: (s) => _cambio(() => _sexo = s.isEmpty ? null : s.first),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextFormField(
                              key: _claveEdad,
                              textInputAction: TextInputAction.next,
                              controller: _edad,
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              decoration: InputDecoration(labelText: 'Edad'.tr, suffixText: 'años'.tr),
                              validator: _validarEdad,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              key: _clavePeso,
                              textInputAction: TextInputAction.next,
                              controller: _peso,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                              decoration: InputDecoration(labelText: 'Peso'.tr, suffixText: 'kg'),
                              validator: _rango(30, 300, 'kg'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              key: _claveAltura,
                              controller: _altura,
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              decoration: InputDecoration(labelText: 'Altura'.tr, suffixText: 'cm'),
                              validator: _rango(120, 230, 'cm'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Las tablas de requerimientos son para mayores de 14 años.'.tr,
                        style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                      ),
                    ],
                  ),
                  if (perfil.value != null) const BloquePeso(),
                  Bloque(
                    titulo: 'Tu gasto'.tr,
                    icono: Icons.local_fire_department_outlined,
                    children: [
                      TextFormField(
                        key: _claveBase,
                        controller: _base,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Gasto diario'.tr,
                          suffixText: 'kcal',
                          helperText: _base.text.isEmpty && _gastoEstimado != null
                              ? 'Si lo dejás vacío usamos ${_gastoEstimado!.round()} kcal, según tu cuerpo.'.tr
                              : 'Lo que gastás en un día normal, sin entrenar.'.tr,
                          helperMaxLines: 2,
                        ),
                        validator: _validarBase,
                      ),
                      if (_gastoEstimado case final diario? when _base.text.isNotEmpty)
                        _Estimacion(
                          diario: diario,
                          onUsar: (v) => _cambio(() => _base.text = v.round().toString()),
                        ),
                      const SizedBox(height: 16),
                      TextFormField(
                        key: _claveExtra,
                        controller: _extra,
                        enabled: conHealthConnect == null,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: InputDecoration(
                          labelText: 'Gasto extra (opcional)'.tr,
                          suffixText: 'kcal',
                          helperText: conHealthConnect != null
                              ? 'Ahora sale de lo que quemás cada día.'.tr
                              : _extra.text.isEmpty && (_perfilActual()?.gastoPorActividad ?? 0) > 0
                                  ? 'Si lo dejás vacío sumamos ${_perfilActual()!.gastoPorActividad.round()} kcal por tu actividad.'.tr
                                  : 'Entrenamiento o deporte, en promedio por día.'.tr,
                          helperMaxLines: 2,
                        ),
                        validator: _validarExtra,
                      ),
                      const SizedBox(height: 4),
                      const SeccionHealthConnect(compacto: true),
                    ],
                  ),
                  Bloque(
                    titulo: 'Objetivo y actividad'.tr,
                    icono: Icons.flag_outlined,
                    children: [
                      SegmentedButton<Objetivo>(
                        showSelectedIcon: false,
                        segments: [
                          for (final o in Objetivo.values)
                            ButtonSegment(
                              value: o,
                              label: Text(_corto(o)),
                              enabled: o != Objetivo.bajar || !_cuerpo.menor,
                            ),
                        ],
                        selected: {_cuerpo.objetivo},
                        onSelectionChanged: (s) => _cambio(() => _objetivo = s.first),
                      ),
                      if (_cuerpo.menor && !_cuerpo.gestante) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Hasta los 18 no buscamos bajar de peso: todavía estás creciendo. Si te preocupa tu peso, hablalo con un médico o nutricionista.'.tr,
                          style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                        ),
                      ],
                      if (_objetivo == Objetivo.bajar && _edad.text.isEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Para bajar de peso necesitamos tu edad: completala en Tu cuerpo.'.tr,
                          style: tema.textTheme.bodyMedium?.copyWith(color: esquema.error),
                        ),
                      ],
                      if (_cuerpo.gestante && _cuerpo.objetivo != Objetivo.mantener) ...[
                        const SizedBox(height: 8),
                        Text(
                          'En el embarazo y dando el pecho no buscamos bajar ni subir: tu meta es lo que gastás más lo que pide esta etapa.'.tr,
                          style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                        ),
                      ] else if (_cuerpo.objetivo != Objetivo.mantener) ...[
                        const SizedBox(height: 16),
                        Text('Ritmo'.tr, style: tema.textTheme.titleSmall),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final r in Ritmo.values)
                              ChoiceChip(
                                label: Text(r.etiqueta),
                                selected: _ritmo == r,
                                onSelected: (_) => _cambio(() => _ritmo = r),
                              ),
                          ],
                        ),
                        if (_perfilActual() case final p? when p.objetivo == Objetivo.bajar && metaEnElMinimo(p)) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Tu meta no baja de ${metaMinima(p).round()} kcal en un día sin entrenar: con menos es difícil cubrir lo que tu cuerpo necesita. Vas a bajar más despacio.'.tr,
                            style: tema.textTheme.bodyMedium,
                          ),
                        ] else if (_numero(_peso) case final kg? when kg > 0) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Unos ${cambioLegible(ritmoBuscado(_objetivo, kg, _ritmo))} por semana.'.tr,
                            style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                          ),
                        ],
                        if (_cuerpo.noConvieneBajar) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Para tu altura, tu peso ya está por debajo de lo saludable. Te conviene mantener o subir, y hablarlo con un médico.'.tr,
                            style: tema.textTheme.bodyMedium?.copyWith(color: esquema.error),
                          ),
                        ],
                      ],
                      const SizedBox(height: 20),
                      Text('Actividad'.tr, style: tema.textTheme.titleSmall),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final a in Actividad.values)
                            ChoiceChip(
                              label: Text(a.etiqueta),
                              selected: _actividad == a,
                              onSelected: (_) => _cambio(() => _actividad = a),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _actividad.descripcion,
                        style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                      ),
                      const SizedBox(height: 16),
                      _Proteina(
                        porKg: _proteinaPorKg ?? _cuerpo.proteinaSugerida,
                        sugerida: _cuerpo.proteinaSugerida,
                        aMano: _proteinaPorKg != null,
                        pesoKg: _numero(_peso),
                        onCambio: (v) => _cambio(() => _proteinaPorKg = v),
                      ),
                    ],
                  ),
                  BloqueNecesidades(
                    elegidas: _necesidades,
                    onCambio: (n) => _cambio(() => _necesidades = n),
                  ),
                  Bloque(
                    titulo: 'Tu presupuesto'.tr,
                    icono: Icons.savings_outlined,
                    children: [
                      TextFormField(
                        key: _clavePresupuesto,
                        controller: _presupuesto,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: InputDecoration(
                          labelText: 'Para comida, por mes (opcional)'.tr,
                          prefixText: paisActual.simboloDespues ? null : '${paisActual.simbolo} ',
                          suffixText: paisActual.simboloDespues ? paisActual.simbolo : null,
                          helperText: 'Lo que querés gastar vos, en ${paisActual.nombreMoneda.tr}. Se aplica al instante: si es poco, '
                              'cambiamos lo caro por soja, gluten, arroz, avena o legumbres.'.tr,
                          helperMaxLines: 3,
                        ),
                        validator: _rango(paisActual.presupuestoMinimo, paisActual.presupuestoMaximo, paisActual.nombreMoneda.tr),
                      ),
                    ],
                  ),
                  Bloque(
                    titulo: 'Tu meta'.tr,
                    icono: Icons.restaurant_outlined,
                    destacado: true,
                    children: [
                      if (vista != null) ...[
                        _Resumen(perfil: vista, hoy: conHealthConnect != null),
                        const SizedBox(height: 20),
                      ],
                      FilledButton(
                        onPressed: _guardar,
                        child: Text(perfil.value == null ? 'Guardar y ver mis recetas'.tr : 'Ver mis recetas'.tr),
                      ),
                      if (perfil.value != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Los cambios se aplican solos, al instante.'.tr,
                          style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ],
                  ),
                  const _AlimentosEvitados(),
                  // La cuenta no hace falta para usar la app: sin entrar, abajo.
                  if (!conCuenta) const TarjetaCuenta(),
                ],
              ),
            ),
          ),
          const FinSeguro(),
        ],
      ),
    );
  }

  String _corto(Objetivo o) => switch (o) {
        Objetivo.bajar => 'Bajar'.tr,
        Objetivo.mantener => 'Mantener'.tr,
        Objetivo.subir => 'Subir'.tr,
      };
}

/// Cómo se llega a la meta, con la cuenta a la vista.
class _Resumen extends StatelessWidget {
  const _Resumen({required this.perfil, this.hoy = false});

  final Perfil perfil;

  /// La meta es la de hoy (con lo entrenado según Health Connect).
  final bool hoy;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final total = perfil.gastoBase + perfil.gastoExtra;
    // Lo que se resta de verdad: menos que lo del ritmo si frena el mínimo.
    final parte = ((metaSinAjuste(perfil) / perfil.gastoBase - 1).abs() * 100).round();
    final ajuste = switch (perfil.objetivo) {
      _ when perfil.gestante =>
        perfil.kcalEtapa == 0 ? '' : ', más ${perfil.kcalEtapa.round()} kcal por esta etapa'.tr,
      Objetivo.bajar when metaEnElMinimo(perfil) => '',
      Objetivo.bajar => ', menos $parte % para bajar de peso'.tr,
      Objetivo.mantener => '',
      Objetivo.subir => ', más $parte % para subir de peso'.tr,
    };
    final enElMinimo = metaEnElMinimo(perfil);
    final porPeso = perfil.sinBalanza || enElMinimo ? 0 : perfil.ajusteKcal.round();
    final ajustePeso = porPeso == 0 ? '' : ' ${porPeso > 0 ? '+' : '−'}${porPeso.abs()} kcal por cómo viene tu peso.'.tr;
    final numeros = tema.textTheme.bodyMedium?.copyWith(fontFeatures: cifras);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(children: [
            TextSpan(text: 'Tu meta: '.tr),
            TextSpan(
              text: hoy ? '${metaDiaria(perfil).round()} kcal hoy'.tr : '${metaDiaria(perfil).round()} kcal por día'.tr,
              style: TextStyle(color: esquema.primary, fontFeatures: cifras),
            ),
          ]),
          style: tema.textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          '${hoy ? 'Hoy gastás'.tr : 'Gastás'.tr} ${total.round()} kcal'
          '${hoy && perfil.gastoExtra >= 1 ? ' (${perfil.gastoExtra.round()} de más por moverte)'.tr : ''}$ajuste.'
          '$ajustePeso'
          '${enElMinimo ? ' Tu meta está en el mínimo.'.tr : ''}'
          '${presupuestoDiario(perfil) == null ? '' : ' Para comer, ${pesos(presupuestoDiario(perfil)!)} por día.'.tr}'.tr,
          style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant, fontFeatures: cifras),
        ),
        const SizedBox(height: 16),
        for (final t in TipoComida.values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(child: Text(t.etiqueta, style: tema.textTheme.bodyMedium)),
                Text(
                  [
                    '${metaPorComida(perfil, t).round()} kcal',
                    if (presupuestoPorComida(perfil, t) case final p?) pesos(p),
                  ].join(' · '),
                  style: numeros,
                ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Text(
          'El snack va en lugar de la merienda, no además.'.tr,
          style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// Lo que la persona no come, con lo que hacemos en cada caso.
class _AlimentosEvitados extends ConsumerWidget {
  const _AlimentosEvitados();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogo = ref.watch(catalogoProvider).value;
    final preferencias = ref.watch(preferenciasProvider).value ?? const {};
    if (catalogo == null) return const SizedBox.shrink();

    final entradas = preferencias.entries
        .where((e) => catalogo.buscar(e.key) != null)
        .toList()
      ..sort((a, b) => catalogo.obtener(a.key).nombre.compareTo(catalogo.obtener(b.key).nombre));

    return Bloque(
      titulo: 'Alimentos que no comés'.tr,
      icono: Icons.no_food_outlined,
      bajada: entradas.isEmpty
          ? 'Si algo no te gusta o te cae mal, lo cambiamos por algo parecido o lo sacamos de tus recetas.'.tr
          : 'Tocá uno para cambiar qué hacemos con él.'.tr,
      children: [
        for (final e in entradas)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(catalogo.obtener(e.key).nombre),
            subtitle: Text(_que(e.value, catalogo.buscar(e.value.reemplazoId ?? '')?.nombre)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => mostrarHojaAlimento(context, catalogo.obtener(e.key)),
          ),
        if (entradas.isNotEmpty) const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => mostrarBuscadorAlimentos(context),
          icon: const Icon(Icons.add),
          label: Text('Agregar alimento'.tr),
        ),
      ],
    );
  }

  String _que(PreferenciaAlimento p, String? reemplazo) => '${p.motivo.etiqueta} · ${switch (p) {
        _ when reemplazo != null => 'cambiado por ${minuscula(reemplazo)}'.tr,
        PreferenciaAlimento(sinReemplazo: true) => 'sin reemplazo'.tr,
        _ => 'lo reemplaza la app'.tr,
      }}';
}

/// Sugiere un gasto diario a partir del cuerpo, para quien no lo sabe.
class _Estimacion extends StatelessWidget {
  const _Estimacion({required this.diario, required this.onUsar});

  final double diario;
  final ValueChanged<double> onUsar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '¿No lo sabés? Con tus datos, unas ${diario.round()} kcal '
              '(fórmula de Mifflin-St Jeor, día sin entrenar).'.tr,
              style: tema.textTheme.bodySmall?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
                fontFeatures: cifras,
              ),
            ),
          ),
          TextButton(onPressed: () => onUsar(diario), child: Text('Usar'.tr)),
        ],
      ),
    );
  }
}

/// La proteína por kilo: sugerida según la actividad o elegida a mano.
class _Proteina extends StatelessWidget {
  const _Proteina({
    required this.porKg,
    required this.sugerida,
    required this.aMano,
    required this.pesoKg,
    required this.onCambio,
  });

  final double porKg;
  final double sugerida;
  final bool aMano;
  final double? pesoKg;

  /// null vuelve a la sugerida.
  final ValueChanged<double?> onCambio;

  String _g(double v) => v.toStringAsFixed(1).replaceAll('.', paisActual.decimal);

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(child: Text('Proteína'.tr, style: tema.textTheme.bodyLarge)),
            Text(
              [
                '${_g(porKg)} g por kg'.tr,
                if (pesoKg != null && pesoKg! > 0) '${(porKg * pesoKg!).round()} g por día'.tr,
              ].join(' · '),
              style: tema.textTheme.titleSmall?.copyWith(fontFeatures: cifras, color: esquema.primary),
            ),
          ],
        ),
        Slider(
          value: porKg.clamp(0.8, 2.4),
          min: 0.8,
          max: 2.4,
          divisions: 16,
          label: '${_g(porKg)} g/kg'.tr,
          onChanged: (v) => onCambio((v * 10).round() / 10),
        ),
        Text(
          aMano
              ? 'Elegida por vos. Para tu actividad sugerimos ${_g(sugerida)} g por kg.'.tr
              : 'Sugerida para tu actividad. Los carbohidratos y las grasas se reparten lo que queda.'.tr,
          style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
        ),
        if (aMano)
          TextButton(onPressed: () => onCambio(null), child: Text('Usar la sugerida'.tr)),
      ],
    );
  }
}
