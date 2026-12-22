import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/compartir.dart';
import '../../logic/ajustador_receta.dart';
import '../../logic/analisis_dia.dart';
import '../../logic/pasos.dart';
import '../../logic/personalizador.dart';
import '../../logic/presupuesto.dart';
import '../../logic/receta_como_texto.dart';
import '../../logic/texto.dart';
import '../../models/dia.dart';
import '../../models/pais.dart';
import '../../models/ingrediente.dart';
import '../../models/preferencias.dart';
import '../../models/receta.dart';
import '../../state/entrenamientos.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import '../widgets/hoja_alimento.dart';
import '../widgets/hoja_nutricion_receta.dart';
import '../widgets/estrellas.dart';
import 'comunidad/acciones_comunidad.dart';
import '../widgets/hoja.dart';
import '../../l10n/traducir.dart';

/// Una receta. Se recalcula sola cuando cambian el perfil o los alimentos
/// que la persona evita, así lo que se toca acá se ve al instante.
class DetalleRecetaPage extends ConsumerStatefulWidget {
  const DetalleRecetaPage({super.key, required this.receta, this.desdeParaVos = false});

  /// La receta original, tal cual la escribió el autor.
  final Receta receta;

  /// Si se abrió desde "Para vos", arranca mostrando la versión adaptada.
  final bool desdeParaVos;

  @override
  ConsumerState<DetalleRecetaPage> createState() => _DetalleRecetaPageState();
}

/// Una fila de la lista de ingredientes en la vista actual.
class _Fila {
  const _Fila({required this.original, required this.cantidad, this.mostrado, this.cambio, this.cambioCantidad = false});

  final Ingrediente original;

  /// Lo que efectivamente se usa (puede ser un reemplazo). null si se sacó.
  final Ingrediente? mostrado;
  final double cantidad;
  final CambioPorPreferencia? cambio;
  final bool cambioCantidad;

  double _por100(double Function(Ingrediente) f) => mostrado == null ? 0 : cantidad * f(mostrado!) / 100;
  double get kcal => _por100((i) => i.kcalPor100);
  double get proteina => _por100((i) => i.proteinaPor100);
  double get carbohidratos => _por100((i) => i.carbohidratosPor100);
  double get grasa => _por100((i) => i.grasaPor100);
  double get fibra => _por100((i) => i.alimento.nutrientes['fibra'] ?? 0);
  double get costo => mostrado == null ? 0 : mostrado!.alimento.costoPara(cantidad);
}

class _DetalleRecetaPageState extends ConsumerState<DetalleRecetaPage> {
  /// Arranca en lo que rinde la receta: lo que se cocina de una vez.
  late int _porciones = widget.receta.rinde;
  late bool _verParaVos = widget.desdeParaVos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final animar = !MediaQuery.disableAnimationsOf(context);

    final catalogo = ref.watch(catalogoProvider).value;
    // Con el catálogo de ahora: si la persona cambió un precio, se ve acá.
    final receta = catalogo == null ? widget.receta : widget.receta.segun(catalogo);
    final preferencias = ref.watch(preferenciasProvider).value ?? const <String, PreferenciaAlimento>{};
    // Con Health Connect, la meta de hoy suma lo entrenado.
    final perfil = ref.watch(perfilHoyProvider).value ?? ref.watch(perfilProvider).value;

    final pers = catalogo == null
        ? null
        : personalizar(receta, preferencias, catalogo,
            presupuesto: presupuestoPorComida(perfil, receta.tipoComida));
    final ajustada = (pers != null && pers.disponible && perfil != null)
        // La misma meta que en Para vos (lo que falta del día).
        ? adaptarParaPerfil(receta, perfil,
            preferencias: preferencias,
            catalogo: catalogo!,
            meta: ref.watch(metasHoyProvider).value?[receta.tipoComida])
        : null;
    final hayVersionParaVos =
        ajustada != null && (ajustada.fueAjustada || ajustada.personalizacion!.fuePersonalizada);
    final paraVos = _verParaVos && hayVersionParaVos;

    // El primer paso de una receta con refuerzo de proteína explica cómo
    // se suma: solo se muestra si esta versión lo lleva.
    final usaRefuerzo = paraVos && ajustada.ingredientes.any((i) => esRefuerzo(i.ingrediente) && i.cantidad > 0);
    final pasos = receta.ingredientes.any(esRefuerzo) && !usaRefuerzo ? receta.pasos.skip(1).toList() : receta.pasos;

    final filas = paraVos ? _filasParaVos(ajustada, ajustada.personalizacion!) : _filasOriginales(receta);
    double suma(double Function(_Fila) f) => filas.fold<double>(0, (s, i) => s + f(i)) * _porciones;

    final contexto = [
      receta.tipoComida.etiqueta,
      if (receta.tiempoMinutos != null) '${receta.tiempoMinutos} min',
      ...receta.etiquetas,
    ].join(' · ');

    final secundario = tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: Text(receta.titulo),
            actions: [
              IconButton(
                tooltip: 'Compartir receta'.tr,
                icon: const Icon(Icons.share_outlined),
                onPressed: () => ref.read(compartirProvider)(
                  recetaComoTexto(
                    titulo: receta.titulo,
                    porciones: _porciones,
                    kcal: suma((i) => i.kcal),
                    proteina: suma((i) => i.proteina),
                    ingredientes: [
                      for (final f in filas)
                        if (f.mostrado != null && f.cantidad > 0)
                          (
                            nombre: f.mostrado!.nombre,
                            cantidad: f.cantidad * _porciones,
                            unidad: f.mostrado!.unidad,
                          ),
                    ],
                    pasos: [
                      for (final paso in _pasos(paraVos ? filas : null, receta, pasos))
                        [for (final t in paso) if (t.estado != EstadoTramo.quitado) t.texto].join(),
                    ],
                  ),
                  asunto: receta.titulo,
                ),
              ),
              IconButton(
                tooltip: 'Guardar en Mi día'.tr,
                icon: const Icon(Icons.bookmark_add_outlined),
                onPressed: () async {
                  await ref.read(diaProvider.notifier).agregar(EntradaReceta(
                        recetaId: receta.id,
                        porciones: _porciones.toDouble(),
                        paraVos: paraVos,
                      ));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(
                      '${_porciones == 1 ? 'Una porción guardada'.tr : '$_porciones porciones guardadas'.tr} en Mi día. '
                      'Marcala ahí cuando la comas.'.tr,
                    ),
                  ));
                },
              ),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            sliver: SliverList.list(
              children: [
                Text(contexto, style: tema.textTheme.labelLarge?.copyWith(color: esquema.onSurfaceVariant)),
                if (receta.descripcion.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(receta.descripcion, style: tema.textTheme.bodyLarge),
                ],
                if (receta.esDeComunidad) AccionesComunidad(receta: receta),
                CalificarReceta(receta: receta),
                if (pers != null && !pers.disponible) ...[
                  const SizedBox(height: 20),
                  _Aviso(
                    'Lleva ${enumerar([for (final i in pers.bloqueantes) minuscula(i.nombre)])}, '
                    'que no comés. Por eso no aparece en Para vos. Si elegís un reemplazo, vuelve.'.tr,
                  ),
                ],
                if (hayVersionParaVos) ...[
                  const SizedBox(height: 20),
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(value: true, label: Text('Para vos'.tr)),
                      ButtonSegment(value: false, label: Text('Original'.tr)),
                    ],
                    selected: {paraVos},
                    onSelectionChanged: (s) => setState(() => _verParaVos = s.first),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    paraVos
                        ? 'Para tu meta de ${ajustada.meta.round()} kcal: ${_resumen(ajustada)}.'.tr
                        : 'La receta como fue escrita, ${receta.kcal.round()} kcal.'.tr,
                    style: secundario,
                  ),
                ],
                const SizedBox(height: 20),
                _Nutrientes(
                  animar: animar,
                  onTap: () => mostrarNutricionReceta(
                    context,
                    titulo: receta.titulo,
                    porcion: [
                      for (final f in filas)
                        if (f.mostrado != null && f.cantidad > 0) Consumo(f.mostrado!.alimento, f.cantidad),
                    ],
                    perfil: perfil,
                    paraVos: paraVos,
                  ),
                  valores: [
                    ('kcal', suma((i) => i.kcal), ''),
                    ('proteína'.tr, suma((i) => i.proteina), ' g'),
                    ('carbohidratos'.tr, suma((i) => i.carbohidratos), ' g'),
                    ('grasa'.tr, suma((i) => i.grasa), ' g'),
                    ('fibra'.tr, suma((i) => i.fibra), ' g'),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${_porciones == 1 ? 'Por porción'.tr : _porciones == receta.rinde ? 'La receta entera: $_porciones porciones'.tr : 'Para $_porciones porciones'.tr}'
                  ', unos ${pesos(suma((i) => i.costo))} en el súper.'
                  '${paraVos && ajustada.excedePresupuesto ? ' Se pasa de lo que querés gastar en ${receta.tipoComida.etiqueta.toLowerCase()} (${pesos(ajustada.personalizacion!.presupuesto! * _porciones)}).'.tr : ''}'.tr,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                ),
                const SizedBox(height: 32),
                Row(
                  children: [
                    Expanded(child: Text('Ingredientes'.tr, style: tema.textTheme.titleLarge)),
                    IconButton.outlined(
                      tooltip: 'Una porción menos'.tr,
                      onPressed: _porciones > 1 ? () => setState(() => _porciones--) : null,
                      icon: const Icon(Icons.remove),
                    ),
                    SizedBox(
                      width: 92,
                      child: Text(
                        '$_porciones ${_porciones == 1 ? 'porción'.tr : 'porciones'.tr}',
                        textAlign: TextAlign.center,
                        style: tema.textTheme.labelLarge?.copyWith(fontFeatures: cifras),
                      ),
                    ),
                    IconButton.outlined(
                      tooltip: 'Una porción más'.tr,
                      onPressed: _porciones < 12 ? () => setState(() => _porciones++) : null,
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                Text('Tocá un ingrediente si no te gusta o te cae mal.'.tr, style: secundario),
                const SizedBox(height: 8),
                for (final f in filas)
                  _FilaIngrediente(
                    fila: f,
                    porciones: _porciones,
                    paraVos: paraVos,
                    preferencia: preferencias[f.original.alimento.id],
                    animar: animar,
                    onTap: () => mostrarHojaAlimento(context, f.original.alimento),
                  ),
                const Divider(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Total, ${_porciones == 1 ? 'por porción'.tr : 'para $_porciones porciones'.tr}'.tr,
                        style: tema.textTheme.titleMedium,
                      ),
                    ),
                    _NumeroAnimado(
                      valor: suma((i) => i.costo),
                      animar: animar,
                      formato: pesosDetalle,
                      estilo: tema.textTheme.titleMedium?.copyWith(fontFeatures: cifras),
                    ),
                  ],
                ),
                Text('Precios de ${paisActual.dondePrecios.tr}. Tocá un ingrediente para ver de dónde sale el suyo.'.tr,
                    style: secundario),
                const SizedBox(height: 32),
                Text('Preparación'.tr, style: tema.textTheme.titleLarge),
                if (paraVos && ajustada.personalizacion!.fuePersonalizada) ...[
                  const SizedBox(height: 8),
                  Text(_notaPasos(ajustada.personalizacion!), style: secundario),
                ],
                const SizedBox(height: 12),
                for (final (k, paso) in _pasos(paraVos ? filas : null, receta, pasos).indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 32,
                          child: Text(
                            '${k + 1}',
                            style: tema.textTheme.titleMedium?.copyWith(color: esquema.primary, fontFeatures: cifras),
                          ),
                        ),
                        Expanded(
                          child: Text.rich(
                            TextSpan(children: [
                              for (final t in paso)
                                TextSpan(
                                  text: t.texto,
                                  style: switch (t.estado) {
                                    EstadoTramo.texto => null,
                                    EstadoTramo.reemplazado =>
                                      TextStyle(color: esquema.primary, fontWeight: FontWeight.w600),
                                    EstadoTramo.quitado => TextStyle(
                                        color: esquema.onSurfaceVariant,
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                  },
                                ),
                            ]),
                            style: tema.textTheme.bodyLarge,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const FinSeguro(),
        ],
      ),
    );
  }

  List<_Fila> _filasOriginales(Receta r) => [
        // Un refuerzo de proteína en 0 no se muestra.
        for (final i in r.ingredientes)
          if (!esRefuerzo(i)) _Fila(original: i, mostrado: i, cantidad: i.cantidad),
      ];

  /// Recorre la receta original para que el orden no cambie: los quitados
  /// quedan en su lugar, marcados.
  List<_Fila> _filasParaVos(RecetaAjustada a, RecetaPersonalizada p) {
    final filas = <_Fila>[];
    var k = 0;
    for (final original in p.original.ingredientes) {
      final cambio = p.cambioDe(original);
      if (cambio != null && cambio.quitado) {
        filas.add(_Fila(original: original, cantidad: 0, cambio: cambio));
        continue;
      }
      final aj = a.ingredientes[k++];
      // El refuerzo de proteína aparece solo si se sumó.
      if (esRefuerzo(original) && aj.cantidad == 0) continue;
      filas.add(_Fila(
        original: original,
        mostrado: aj.ingrediente,
        cantidad: aj.cantidad,
        cambio: cambio,
        cambioCantidad: aj.cambio,
      ));
    }
    return filas;
  }

  String _resumen(RecetaAjustada a) {
    final partes = [
      if (a.personalizacion?.fuePersonalizada ?? false) a.personalizacion!.resumen,
      if (a.fueAjustada) a.resumenCambios,
    ];
    return partes.isEmpty ? 'queda tal cual'.tr : partes.join('; ');
  }

  /// Los pasos con los ingredientes que se van a usar: con [filas] (la
  /// versión para vos), los reemplazos ya escritos y lo que se sacó, tachado.
  List<List<TramoPaso>> _pasos(List<_Fila>? filas, Receta receta, List<String> pasos) {
    if (filas == null) return resolverPasos(pasos, receta.ingredientes);
    return resolverPasos(
      pasos,
      [for (final f in filas) if (f.mostrado != null && f.cantidad > 0) f.mostrado!],
      quitados: [for (final f in filas) if (f.mostrado == null || f.cantidad <= 0) f.mostrado ?? f.original],
    );
  }

  String _notaPasos(RecetaPersonalizada p) {
    final reemplazos = [for (final c in p.cambios) if (!c.quitado) c.nuevo!];
    final frases = [
      if (reemplazos.isNotEmpty) 'Los pasos ya dicen tus reemplazos, resaltados.'.tr,
      if (p.cambios.any((c) => c.quitado)) 'Lo tachado no va.'.tr,
      for (final r in reemplazos) ?_comoUsar[r.alimento.id],
    ];
    return frases.join(' ');
  }
}

/// Cómo preparar los reemplazos que no se usan tal cual, si la receta no
/// los traía: sus pasos no lo explican.
Map<String, String> get _comoUsar => {
  'soja-texturizada': 'Hidratá la soja texturizada 10 minutos en caldo o agua caliente y escurrila bien antes de usarla.'.tr,
  'gluten-trigo': 'Para el seitán, mezclá el gluten con el mismo peso de caldo, amasá y hervilo 30 minutos antes de usarlo.'.tr,
};

class _Aviso extends StatelessWidget {
  const _Aviso(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: esquema.secondaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.no_food_outlined, color: esquema.onSecondaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(texto, style: TextStyle(color: esquema.onSecondaryContainer)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Las cifras de la porción en una sola franja, de mayor a menor importancia.
/// Al tocarla se abre qué parte de lo que la persona necesita le da.
class _Nutrientes extends StatelessWidget {
  const _Nutrientes({required this.valores, required this.animar, required this.onTap});

  final List<(String, double, String)> valores;
  final bool animar;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Material(
      color: esquema.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 10),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (etiqueta, valor, unidad) in valores)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Column(
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: _NumeroAnimado(
                                valor: valor,
                                animar: animar,
                                formato: (v) => '${v.round()}$unidad',
                                estilo: tema.textTheme.titleLarge?.copyWith(fontFeatures: cifras),
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                etiqueta,
                                maxLines: 1,
                                style: tema.textTheme.labelSmall?.copyWith(color: esquema.onSurfaceVariant),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Cuánto de tu día cubre'.tr,
                    style: tema.textTheme.labelMedium?.copyWith(color: esquema.primary),
                  ),
                  Icon(Icons.chevron_right, size: 18, color: esquema.primary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilaIngrediente extends StatelessWidget {
  const _FilaIngrediente({
    required this.fila,
    required this.porciones,
    required this.paraVos,
    required this.preferencia,
    required this.animar,
    required this.onTap,
  });

  final _Fila fila;
  final int porciones;
  final bool paraVos;
  final PreferenciaAlimento? preferencia;
  final bool animar;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final ing = fila.mostrado ?? fila.original;
    final unidad = ing.unidad;
    final cambio = fila.cambio;
    final destacado = paraVos && (cambio != null || fila.cambioCantidad);
    final notaEstilo = tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant, fontFeatures: cifras);

    final notas = <String>[
      if (paraVos && cambio != null && cambio.quitado)
        'La sacamos: ${cambio.motivo!.etiqueta.toLowerCase()}'.tr,
      if (paraVos && cambio != null && !cambio.quitado && !cambio.porPrecio)
        'En vez de ${minuscula(cambio.original.nombre)}'.tr,
      if (paraVos && cambio != null && cambio.porPrecio)
        'En vez de ${minuscula(cambio.original.nombre)}, para tu presupuesto'.tr,
      // Un refuerzo de proteína no estaba en la receta: se sumó.
      if (paraVos && fila.cambioCantidad && esRefuerzo(fila.original)) 'Sumada para llegar a tu proteína'.tr,
      if (paraVos && fila.cambioCantidad && !esRefuerzo(fila.original))
        'Original: ${cantidadLegible(fila.original.cantidad * porciones)} $unidad'.tr,
      if (!paraVos && preferencia != null) preferencia!.motivo.etiqueta,
    ];

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 84,
              child: _NumeroAnimado(
                valor: fila.cantidad * porciones,
                animar: animar,
                formato: (v) => v < 0.05 ? 'sin' : '${cantidadLegible(v)} $unidad',
                estilo: tema.textTheme.titleMedium?.copyWith(
                  fontFeatures: cifras,
                  color: destacado ? esquema.primary : null,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ing.nombre,
                    style: tema.textTheme.bodyLarge?.copyWith(
                      decoration: fila.mostrado == null ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  for (final n in notas) Text(n, style: notaEstilo),
                ],
              ),
            ),
            if (fila.mostrado?.alimento.precioPorKg case final porKg?) ...[
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _NumeroAnimado(
                    valor: fila.costo * porciones,
                    animar: animar,
                    formato: pesosDetalle,
                    estilo: tema.textTheme.bodyLarge?.copyWith(fontFeatures: cifras),
                  ),
                  Text('${pesos(porKg)} el ${unidad == 'ml' ? 'litro'.tr : 'kilo'.tr}'.tr, style: notaEstilo),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// El único movimiento de la app: al pasar de la receta original a la tuya
/// (o cambiar porciones) las cantidades corren hasta su nuevo valor.
class _NumeroAnimado extends StatelessWidget {
  const _NumeroAnimado({required this.valor, required this.formato, required this.animar, this.estilo});

  final double valor;
  final String Function(double) formato;
  final bool animar;
  final TextStyle? estilo;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: valor),
      duration: animar ? const Duration(milliseconds: 450) : Duration.zero,
      curve: Curves.easeOutExpo,
      builder: (context, v, _) => Text(formato(v), style: estilo),
    );
  }
}
