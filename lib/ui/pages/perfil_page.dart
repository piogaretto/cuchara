import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/calculo_calorico.dart';
import '../../logic/presupuesto.dart';
import '../../models/pais.dart';
import '../../models/perfil.dart';
import '../../models/preferencias.dart';
import '../../models/receta.dart';
import '../../models/diario.dart';
import '../../state/entrenamientos.dart';
import '../../state/providers.dart';
import '../widgets/health_connect.dart';
import '../../logic/texto.dart';
import '../tema/tema.dart';
import 'logros_page.dart';
import '../widgets/hoja_alimento.dart';
import '../widgets/mi_precio.dart';
import 'comunidad/seccion_cuenta.dart';
import '../widgets/hoja.dart';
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
  Actividad _actividad = Actividad.sedentaria;

  /// Proteína por kilo elegida a mano; null: la sugerida para la actividad.
  double? _proteinaPorKg;
  Sexo? _sexo;
  bool _cargado = false;
  Timer? _guardarPresupuesto;

  @override
  void dispose() {
    _base.dispose();
    _extra.dispose();
    _edad.dispose();
    _peso.dispose();
    _altura.dispose();
    _presupuesto.dispose();
    _guardarPresupuesto?.cancel();
    super.dispose();
  }

  void _completarDesde(Perfil? p) {
    if (_cargado) return;
    _cargado = true;
    if (p == null) return;
    _base.text = p.gastoBase.round().toString();
    _extra.text = p.gastoExtra == 0 ? '' : p.gastoExtra.round().toString();
    _objetivo = p.objetivo;
    _actividad = p.actividad;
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

  /// Perfil sin el gasto, solo para estimarlo a partir del cuerpo.
  Perfil get _cuerpo => Perfil(
        gastoBase: 0,
        sexo: _sexo,
        edad: _numero(_edad)?.round(),
        pesoKg: _numero(_peso),
        alturaCm: _numero(_altura),
      );

  String? _validarBase(String? v) {
    final n = int.tryParse(v ?? '');
    if (n == null) return 'Poné cuántas kcal gastás en un día normal'.tr;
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
    final base = int.tryParse(_base.text);
    if (base == null || base < 800) return null;
    final extra = int.tryParse(_extra.text) ?? 0;
    final cuerpo = _cuerpo;
    return Perfil(
      gastoBase: base.toDouble(),
      gastoExtra: extra.toDouble(),
      objetivo: _objetivo,
      sexo: cuerpo.sexo,
      edad: cuerpo.edad,
      pesoKg: cuerpo.pesoKg,
      alturaCm: cuerpo.alturaCm,
      presupuestoMensual: _numero(_presupuesto),
      actividad: _actividad,
      proteinaPorKg: _proteinaPorKg,
    );
  }

  /// El presupuesto se aplica solo, sin tocar "Guardar": así Para vos cambia
  /// apenas se escribe un número válido (o se borra).
  void _presupuestoCambio(String texto) {
    _guardarPresupuesto?.cancel();
    _guardarPresupuesto = Timer(const Duration(milliseconds: 600), () {
      final guardado = ref.read(perfilProvider).value;
      if (guardado == null || !mounted) return;
      final valor = _numero(_presupuesto);
      if (valor != null && (valor < paisActual.presupuestoMinimo || valor > paisActual.presupuestoMaximo)) return;
      if (valor == guardado.presupuestoMensual) return;
      ref.read(perfilProvider.notifier).guardar(guardado.conPresupuesto(valor));
    });
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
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

    // Si el presupuesto cambia desde Para vos, el campo lo sigue.
    ref.listen(perfilProvider, (_, nuevo) {
      final p = nuevo.value?.presupuestoMensual;
      if (_cargado && p != _numero(_presupuesto)) {
        _presupuesto.text = p?.round().toString() ?? '';
      }
    });

    if (perfil.isLoading) return const Center(child: CircularProgressIndicator());
    _completarDesde(perfil.value);
    // Con Health Connect, el gasto extra de hoy es lo entrenado hoy.
    final conHealthConnect = ref.watch(entrenamientosProvider(claveFecha(ref.watch(hoyProvider)))).value;
    final vista = switch ((_perfilActual(), conHealthConnect)) {
      (final p?, final e?) => p.conGastoExtra(e.kcal),
      (final p, _) => p,
    };

    return Form(
      key: _form,
      onChanged: () => setState(() {}),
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
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            sliver: SliverList.list(
              children: [
                Text(
                  'Con esto calculamos cuánto te conviene comer en cada comida y '
                  'qué nutrientes necesita tu cuerpo por día.'.tr,
                  style: tema.textTheme.bodyLarge?.copyWith(color: esquema.onSurfaceVariant),
                ),
                const SizedBox(height: 24),
                Text('Tu cuerpo'.tr, style: tema.textTheme.titleMedium),
                const SizedBox(height: 12),
                SegmentedButton<Sexo>(
                  showSelectedIcon: false,
                  emptySelectionAllowed: true,
                  segments: [
                    for (final x in Sexo.values) ButtonSegment(value: x, label: Text(x.etiqueta)),
                  ],
                  selected: {?_sexo},
                  onSelectionChanged: (s) => setState(() => _sexo = s.isEmpty ? null : s.first),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _edad,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: InputDecoration(labelText: 'Edad'.tr, suffixText: 'años'.tr),
                        validator: _rango(14, 100, 'años'.tr),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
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
                        controller: _altura,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: InputDecoration(labelText: 'Altura'.tr, suffixText: 'cm'),
                        validator: _rango(120, 230, 'cm'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Las tablas de requerimientos son para mayores de 14 años, sin embarazo ni lactancia.'.tr,
                  style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                ),
                const SizedBox(height: 28),
                Text('Tu gasto'.tr, style: tema.textTheme.titleMedium),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _base,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'Gasto diario'.tr,
                    suffixText: 'kcal',
                    helperText: 'Lo que gastás en un día normal, sin entrenar.'.tr,
                  ),
                  validator: _validarBase,
                ),
                if (_cuerpo.metabolismoBasal case final basal?)
                  _Estimacion(
                    basal: basal,
                    onUsar: (v) => setState(() => _base.text = v.round().toString()),
                  ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _extra,
                  enabled: conHealthConnect == null,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: 'Gasto extra (opcional)'.tr,
                    suffixText: 'kcal',
                    helperText: conHealthConnect != null
                        ? 'Ahora sale de tus entrenamientos de cada día.'.tr
                        : 'Entrenamiento o deporte, en promedio por día.'.tr,
                  ),
                  validator: _validarExtra,
                ),
                const SizedBox(height: 8),
                const SeccionHealthConnect(),
                const SizedBox(height: 28),
                Text('Objetivo'.tr, style: tema.textTheme.titleMedium),
                const SizedBox(height: 12),
                SegmentedButton<Objetivo>(
                  showSelectedIcon: false,
                  segments: [
                    for (final o in Objetivo.values)
                      ButtonSegment(value: o, label: Text(_corto(o))),
                  ],
                  selected: {_objetivo},
                  onSelectionChanged: (s) => setState(() => _objetivo = s.first),
                ),
                const SizedBox(height: 28),
                Text('Actividad'.tr, style: tema.textTheme.titleMedium),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final a in Actividad.values)
                      ChoiceChip(
                        label: Text(a.etiqueta),
                        selected: _actividad == a,
                        onSelected: (_) => setState(() => _actividad = a),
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
                  porKg: _proteinaPorKg ?? _actividad.proteinaSugerida(_objetivo),
                  sugerida: _actividad.proteinaSugerida(_objetivo),
                  aMano: _proteinaPorKg != null,
                  pesoKg: _numero(_peso),
                  onCambio: (v) => setState(() => _proteinaPorKg = v),
                ),
                const SizedBox(height: 28),
                Text('Tu país'.tr, style: tema.textTheme.titleMedium),
                const SizedBox(height: 12),
                const _ElegirPais(),
                const SizedBox(height: 28),
                Text('Tu presupuesto'.tr, style: tema.textTheme.titleMedium),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _presupuesto,
                  onChanged: _presupuestoCambio,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: 'Para comida, por mes (opcional)'.tr,
                    prefixText: '${paisActual.simbolo} ',
                    helperText: 'Lo que querés gastar vos, en ${paisActual.nombreMoneda.tr}. Se aplica al instante: si es poco, '
                        'cambiamos lo caro por soja, gluten, arroz, avena o legumbres.'.tr,
                    helperMaxLines: 3,
                  ),
                  validator: _rango(paisActual.presupuestoMinimo, paisActual.presupuestoMaximo, paisActual.nombreMoneda.tr),
                ),
                const SizedBox(height: 28),
                if (vista != null) _Resumen(perfil: vista, hoy: conHealthConnect != null),
                const SizedBox(height: 24),
                FilledButton(onPressed: _guardar, child: Text('Guardar y ver mis recetas'.tr)),
                const SizedBox(height: 48),
                const _AlimentosEvitados(),
                const SizedBox(height: 40),
                const _MisPrecios(),
                const SeccionCuenta(),
              ],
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
    final ajuste = switch (perfil.objetivo) {
      Objetivo.bajar => ', menos 20 % para bajar de peso'.tr,
      Objetivo.mantener => '',
      Objetivo.subir => ', más 12 % para subir de peso'.tr,
    };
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
          '${hoy && perfil.gastoExtra >= 1 ? ' (${perfil.gastoExtra.round()} entrenando)'.tr : ''}$ajuste.'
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
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final catalogo = ref.watch(catalogoProvider).value;
    final preferencias = ref.watch(preferenciasProvider).value ?? const {};
    if (catalogo == null) return const SizedBox.shrink();

    final entradas = preferencias.entries
        .where((e) => catalogo.buscar(e.key) != null)
        .toList()
      ..sort((a, b) => catalogo.obtener(a.key).nombre.compareTo(catalogo.obtener(b.key).nombre));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Alimentos que no comés'.tr, style: tema.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          entradas.isEmpty
              ? 'Si algo no te gusta o te cae mal, lo cambiamos por algo parecido o lo sacamos de tus recetas.'.tr
              : 'Tocá uno para cambiar qué hacemos con él.'.tr,
          style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        for (final e in entradas)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(catalogo.obtener(e.key).nombre),
            subtitle: Text(_que(e.value, catalogo.buscar(e.value.reemplazoId ?? '')?.nombre)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => mostrarHojaAlimento(context, catalogo.obtener(e.key)),
          ),
        const SizedBox(height: 8),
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

/// Los precios que la persona cambió porque donde compra son otros.
class _MisPrecios extends ConsumerWidget {
  const _MisPrecios();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final catalogo = ref.watch(catalogoBaseProvider).value;
    final mios = ref.watch(misPreciosProvider).value ?? const {};
    if (catalogo == null) return const SizedBox.shrink();

    final entradas = mios.entries.where((e) => catalogo.buscar(e.key) != null).toList()
      ..sort((a, b) => catalogo.obtener(a.key).nombre.compareTo(catalogo.obtener(b.key).nombre));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Tus precios'.tr, style: tema.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          'Usamos precios de ${paisActual.dondePrecios.tr}. Si donde comprás algo sale distinto, '
          'cargá lo que pagás y las cuentas se hacen con eso.'.tr,
          style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        for (final e in entradas)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(catalogo.obtener(e.key).nombre),
            subtitle: Text(
              '${pesos(e.value)} el ${porUnidad(catalogo.obtener(e.key))}'
              '${catalogo.obtener(e.key).precioPorKg == null ? '' : ' · referencia ${pesos(catalogo.obtener(e.key).precioPorKg!)}'.tr}'.tr,
              style: TextStyle(fontFeatures: cifras),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => editarMiPrecio(context, ref, catalogo.obtener(e.key), e.value),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final elegido = await elegirAlimento(context);
            if (elegido != null && context.mounted) await editarMiPrecio(context, ref, elegido, mios[elegido.id]);
          },
          icon: const Icon(Icons.sell_outlined),
          label: Text('Cargar un precio'.tr),
        ),
      ],
    );
  }
}

/// País de la app: de él salen la moneda, los precios de referencia y el
/// idioma. Por defecto se toma del teléfono (idioma y región, sin pedir la
/// ubicación); acá se puede fijar otro.
class _ElegirPais extends ConsumerWidget {
  const _ElegirPais();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final elegido = ref.watch(paisElegidoProvider).value;
    final detectado = ref.watch(paisDetectadoProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownMenu<Pais?>(
          key: const ValueKey('elegir-pais'),
          expandedInsets: EdgeInsets.zero,
          initialSelection: elegido,
          leadingIcon: const Icon(Icons.public),
          dropdownMenuEntries: [
            DropdownMenuEntry(value: null, label: 'Automático (${detectado.nombre.tr})'.tr),
            for (final p in Pais.values) DropdownMenuEntry(value: p, label: p.nombre.tr),
          ],
          onSelected: (p) => _cambiar(ref, p),
        ),
        const SizedBox(height: 6),
        Text(
          'Cambia la moneda, los precios de referencia y el idioma de la app.'.tr,
          style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  /// Guarda el país y pasa el presupuesto a la nueva moneda, para que no
  /// queden 6.000 pesos convertidos en 6.000 reales.
  Future<void> _cambiar(WidgetRef ref, Pais? elegido) async {
    final antes = paisActual;
    final Pais despues = elegido ?? ref.read<Pais>(paisDetectadoProvider);
    final perfil = ref.read(perfilProvider).value;
    final mensual = perfil?.presupuestoMensual;
    if (perfil != null && mensual != null && antes != despues) {
      await ref.read(perfilProvider.notifier).guardar(perfil.conPresupuesto(despues.convertir(mensual, antes)));
    }
    await ref.read(paisElegidoProvider.notifier).elegir(elegido);
  }
}

/// Sugiere un gasto diario a partir del cuerpo, para quien no lo sabe.
class _Estimacion extends StatelessWidget {
  const _Estimacion({required this.basal, required this.onUsar});

  final double basal;
  final ValueChanged<double> onUsar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    // Mifflin-St Jeor × 1,2: actividad baja, sin contar el entrenamiento,
    // que va aparte en "gasto extra".
    final diario = basal * 1.2;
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

  String _g(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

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
