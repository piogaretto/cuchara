import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/analisis_dia.dart';
import '../../logic/nutrientes.dart';
import '../../logic/texto.dart';
import '../../models/alimento.dart';
import '../../models/dia.dart';
import '../../models/perfil.dart';
import '../../models/receta.dart';
import '../../state/comunidad.dart';
import '../../state/providers.dart';
import '../tema/tema.dart';
import '../widgets/comunes.dart';
import '../widgets/hoja_alimento.dart';
import 'diario_page.dart';

/// Cómo se cambia la lista de un día: el plan de Mi día o un día del diario.
abstract interface class EditorDia {
  Future<void> agregar(EntradaDia e);
  Future<void> reemplazar(int i, EntradaDia e);
  Future<void> quitar(int i);
}

class _EditorPlan implements EditorDia {
  const _EditorPlan(this.n);

  final DiaNotifier n;

  @override
  Future<void> agregar(EntradaDia e) => n.agregar(e);

  @override
  Future<void> reemplazar(int i, EntradaDia e) => n.reemplazar(i, e);

  @override
  Future<void> quitar(int i) => n.quitar(i);
}

/// Lo que la persona come en el día y cuánto cubre de cada nutriente.
class MiDiaPage extends ConsumerWidget {
  const MiDiaPage({super.key, required this.alIrAPerfil});

  final VoidCallback alIrAPerfil;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dia = ref.watch(diaProvider).value ?? const <EntradaDia>[];
    return CustomScrollView(
      slivers: [
        SliverAppBar.large(
          title: const Text('Mi día'),
          actions: [
            if (dia.isNotEmpty)
              TextButton(
                onPressed: () => ref.read(diaProvider.notifier).vaciar(),
                child: const Text('Empezar de cero'),
              ),
            IconButton(
              tooltip: 'Diario',
              icon: const Icon(Icons.event_note_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => DiarioPage(alIrAPerfil: alIrAPerfil)),
              ),
            ),
          ],
        ),
        ...contenidoDelDia(
          context,
          ref,
          entradas: dia,
          consumos: ref.watch(consumosDelDiaProvider).value,
          analisis: ref.watch(analisisDiaProvider),
          editor: _EditorPlan(ref.read(diaProvider.notifier)),
          alIrAPerfil: alIrAPerfil,
          textoVacio: 'Armá un día con recetas o alimentos sueltos y mirá qué parte de lo que '
              'necesita tu cuerpo cubrís. Para anotar lo que comiste de verdad, día por día, '
              'abrí el diario.',
        ),
        const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
      ],
    );
  }
}

/// Las entradas de un día, los botones para sumar y las barras de cada
/// nutriente. Lo comparten Mi día y el diario.
List<Widget> contenidoDelDia(
  BuildContext context,
  WidgetRef ref, {
  required List<EntradaDia> entradas,
  required List<List<Consumo>>? consumos,
  required AsyncValue<List<ResultadoNutriente>?> analisis,
  required EditorDia editor,
  required VoidCallback alIrAPerfil,
  required String textoVacio,
}) {
  final tema = Theme.of(context);
  final recetas = {for (final r in ref.watch(recetasDisponiblesProvider).value ?? const <Receta>[]) r.id: r};
  final catalogo = ref.watch(catalogoProvider).value;
  final perfil = ref.watch(perfilProvider).value;
  final secundario = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant);

  return [
    SliverList.list(
      children: [
        if (entradas.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(textoVacio, style: secundario),
          ),
        for (var i = 0; i < entradas.length; i++)
          _FilaEntrada(
            entrada: entradas[i],
            nombre: _nombre(entradas[i], recetas, catalogo),
            unidad: switch (entradas[i]) {
              EntradaAlimento(:final alimentoId) => catalogo?.buscar(alimentoId)?.unidad ?? 'g',
              _ => '',
            },
            kcal: consumos == null || i >= consumos.length
                ? 0
                : consumos[i].fold<double>(0, (s, c) => s + c.alimento.kcalPor100 * c.cantidad / 100),
            onTap: () => _editar(context, editor, i, entradas[i], catalogo),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => _agregarReceta(context, editor),
                icon: const Icon(Icons.restaurant_menu),
                label: const Text('Agregar receta'),
              ),
              OutlinedButton.icon(
                onPressed: () => _agregarAlimento(context, editor),
                icon: const Icon(Icons.add),
                label: const Text('Agregar alimento'),
              ),
            ],
          ),
        ),
      ],
    ),
    ...switch (analisis) {
      AsyncData(value: final List<ResultadoNutriente> r) => seccionesDeNutrientes(context, r),
      AsyncData(value: null) => [
          SliverToBoxAdapter(child: FaltaPerfil(perfil: perfil, alIrAPerfil: alIrAPerfil)),
        ],
      AsyncError() => [
          const SliverToBoxAdapter(
            child: Padding(padding: EdgeInsets.all(20), child: Text('No pudimos calcular los nutrientes.')),
          ),
        ],
      _ => [const SliverToBoxAdapter(child: SizedBox.shrink())],
    },
  ];
}

/// Pide los datos del cuerpo que hacen falta para calcular los nutrientes.
class FaltaPerfil extends StatelessWidget {
  const FaltaPerfil({super.key, required this.perfil, required this.alIrAPerfil});

  final Perfil? perfil;
  final VoidCallback alIrAPerfil;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 40, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('¿Cuánto necesita tu cuerpo?', style: tema.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            perfil == null
                ? 'Completá tu perfil con sexo, edad y peso para ver qué parte de cada nutriente cubrís.'
                : 'Falta tu sexo, edad o peso en el perfil. Con eso calculamos lo que necesitás de cada nutriente.',
            style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              Navigator.of(context).popUntil((r) => r.isFirst);
              alIrAPerfil();
            },
            child: const Text('Completar perfil'),
          ),
        ],
      ),
    );
  }
}

/// Las barras de todos los nutrientes, por sección, con las fuentes al pie.
List<Widget> seccionesDeNutrientes(BuildContext context, List<ResultadoNutriente> resultados, {String? notaExtra}) {
  final tema = Theme.of(context);
  final incompletos = resultados.where((r) => r.sinDato.isNotEmpty && r.total > 0).length;
  return [
    for (final seccion in Seccion.values) ...[
      SliverToBoxAdapter(child: EncabezadoSeccion(seccion.etiqueta)),
      SliverList.list(
        children: [
          for (final r in resultados.where((r) => r.nutriente.seccion == seccion)) BarraNutriente(r),
        ],
      ),
    ],
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
        child: Text(
          [
            ?notaExtra,
            'Requerimientos: Ingestas Dietéticas de Referencia (DRI) de las Academias '
                'Nacionales de EE. UU. Proteína y aminoácidos según tu peso; carbohidratos '
                'y grasas según tu meta de calorías (50 % y 30 %).',
            'Composición de los alimentos: USDA SR28.',
            if (incompletos > 0)
              'El asterisco marca nutrientes sin dato para algún alimento: el total real puede ser algo mayor.',
          ].join(' '),
          style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ),
    ),
  ];
}

String _nombre(EntradaDia e, Map<String, Receta> recetas, Catalogo? catalogo) => switch (e) {
      EntradaReceta(:final recetaId) => recetas[recetaId]?.titulo ?? 'Receta que ya no existe',
      EntradaAlimento(:final alimentoId) => catalogo?.buscar(alimentoId)?.nombre ?? 'Alimento que ya no existe',
    };

Future<void> _agregarReceta(BuildContext context, EditorDia editor) async {
  final receta = await showModalBottomSheet<Receta>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => const _ElegirReceta(),
  );
  if (receta != null) await editor.agregar(EntradaReceta(recetaId: receta.id));
}

Future<void> _agregarAlimento(BuildContext context, EditorDia editor) async {
  final alimento = await elegirAlimento(context);
  if (alimento == null || !context.mounted) return;
  final cantidad = await _pedirCantidad(context, alimento, 100);
  if (cantidad != null) await editor.agregar(EntradaAlimento(alimentoId: alimento.id, cantidad: cantidad));
}

Future<void> _editar(BuildContext context, EditorDia editor, int i, EntradaDia e, Catalogo? catalogo) async {
  switch (e) {
    case EntradaAlimento(:final alimentoId, :final cantidad):
      final alimento = catalogo?.buscar(alimentoId);
      if (alimento == null) return editor.quitar(i);
      final nueva = await _pedirCantidad(context, alimento, cantidad, permitirQuitar: true);
      if (nueva == null) return;
      return nueva == 0
          ? editor.quitar(i)
          : editor.reemplazar(i, EntradaAlimento(alimentoId: alimentoId, cantidad: nueva));
    case EntradaReceta():
      final nueva = await showModalBottomSheet<EntradaReceta?>(
        context: context,
        showDragHandle: true,
        builder: (_) => _EditarReceta(entrada: e),
      );
      if (nueva == null) return;
      return nueva.porciones == 0 ? editor.quitar(i) : editor.reemplazar(i, nueva);
  }
}

/// Pide una cantidad en la unidad del alimento. Devuelve 0 si se pidió quitar.
Future<double?> _pedirCantidad(BuildContext context, Alimento a, double inicial, {bool permitirQuitar = false}) {
  final control = TextEditingController(text: cantidadLegible(inicial));
  return showModalBottomSheet<double>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      void listo() {
        final v = double.tryParse(control.text.replaceAll(',', '.'));
        if (v != null && v > 0) Navigator.of(context).pop(v);
      }

      return Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(a.nombre, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            TextField(
              controller: control,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              decoration: InputDecoration(labelText: 'Cantidad', suffixText: a.unidad),
              onSubmitted: (_) => listo(),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (permitirQuitar)
                  TextButton(onPressed: () => Navigator.of(context).pop(0.0), child: const Text('Quitar del día')),
                const Spacer(),
                FilledButton(onPressed: listo, child: const Text('Listo')),
              ],
            ),
          ],
        ),
      );
    },
  );
}

class _FilaEntrada extends StatelessWidget {
  const _FilaEntrada({
    required this.entrada,
    required this.nombre,
    required this.unidad,
    required this.kcal,
    required this.onTap,
  });

  final EntradaDia entrada;
  final String nombre;
  final String unidad;
  final double kcal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final detalle = switch (entrada) {
      EntradaReceta(:final porciones, :final paraVos) =>
        '${cantidadLegible(porciones)} ${porciones == 1 ? 'porción' : 'porciones'} · ${paraVos ? 'versión para vos' : 'receta original'}',
      EntradaAlimento(:final cantidad) => '${cantidadLegible(cantidad)} $unidad',
    };
    return FilaReceta(titulo: nombre, detalle: detalle, kcal: kcal, onTap: onTap);
  }

}

class _EditarReceta extends StatefulWidget {
  const _EditarReceta({required this.entrada});

  final EntradaReceta entrada;

  @override
  State<_EditarReceta> createState() => _EditarRecetaState();
}

class _EditarRecetaState extends State<_EditarReceta> {
  late EntradaReceta _e = widget.entrada;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Porciones', style: tema.textTheme.titleMedium)),
              IconButton.outlined(
                tooltip: 'Media porción menos',
                onPressed: _e.porciones > 0.5 ? () => setState(() => _e = _e.copyWith(porciones: _e.porciones - 0.5)) : null,
                icon: const Icon(Icons.remove),
              ),
              SizedBox(
                width: 56,
                child: Text(
                  cantidadLegible(_e.porciones),
                  textAlign: TextAlign.center,
                  style: tema.textTheme.titleMedium?.copyWith(fontFeatures: cifras),
                ),
              ),
              IconButton.outlined(
                tooltip: 'Media porción más',
                onPressed: _e.porciones < 10 ? () => setState(() => _e = _e.copyWith(porciones: _e.porciones + 0.5)) : null,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Para vos')),
              ButtonSegment(value: false, label: Text('Original')),
            ],
            selected: {_e.paraVos},
            onSelectionChanged: (s) => setState(() => _e = _e.copyWith(paraVos: s.first)),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(_e.copyWith(porciones: 0)),
                child: const Text('Quitar del día'),
              ),
              const Spacer(),
              FilledButton(onPressed: () => Navigator.of(context).pop(_e), child: const Text('Listo')),
            ],
          ),
        ],
      ),
    );
  }
}

class _ElegirReceta extends ConsumerWidget {
  const _ElegirReceta();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recetas = ref.watch(recetasDisponiblesProvider).value ?? const <Receta>[];
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: ListView(
        children: [
          for (final t in TipoComida.values)
            if (recetas.any((r) => r.tipoComida == t)) ...[
              EncabezadoSeccion(t.etiqueta),
              for (final r in recetas.where((r) => r.tipoComida == t))
                FilaReceta(
                  titulo: r.titulo,
                  detalle: r.descripcion,
                  kcal: r.kcal,
                  onTap: () => Navigator.of(context).pop(r),
                ),
            ],
        ],
      ),
    );
  }
}

/// Una barra por nutriente: cuánto hay, contra cuánto se necesita.
class BarraNutriente extends StatelessWidget {
  const BarraNutriente(this.r, {super.key});

  final ResultadoNutriente r;

  String _cifra(double v) {
    if (v >= 100) return v.round().toString();
    if (v >= 10) return cantidadLegible(v);
    final r2 = (v * 100).round() / 100;
    return r2.toStringAsFixed(2).replaceAll('.', ',').replaceAll(RegExp(r',?0+$'), '');
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final n = r.nutriente;
    final fraccion = r.fraccion;
    final incompleto = r.sinDato.isNotEmpty && r.total > 0;
    final alerta = r.pasaMaximo || r.pasaLimite;
    final color = alerta ? esquema.error : colorDeNutriente(n, tema.brightness);
    final numeros = tema.textTheme.bodyMedium?.copyWith(fontFeatures: cifras);

    final cantidad = r.meta.valor == null
        ? '${_cifra(r.total)} ${n.unidad}'
        : '${_cifra(r.total)} / ${_cifra(r.meta.valor!)} ${n.unidad}';

    String? nota;
    if (r.pasaMaximo) {
      nota = 'Pasa el máximo tolerable (${_cifra(r.meta.maximo!)} ${n.unidad}).';
    } else if (r.pasaLimite) {
      nota = r.meta.valor == 0 ? 'Conviene evitarlas.' : 'Pasa el límite recomendado.';
    } else if (r.meta.tipo == TipoMeta.limitar) {
      nota = 'Límite, no meta.';
    }

    return Semantics(
      label: '${n.nombre}: $cantidad${fraccion == null ? '' : ', ${(fraccion * 100).round()} por ciento'}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text('${n.nombre}${incompleto ? ' *' : ''}', style: tema.textTheme.bodyLarge)),
                Text(cantidad, style: numeros?.copyWith(color: esquema.onSurfaceVariant)),
                if (fraccion != null)
                  SizedBox(
                    width: 56,
                    child: Text(
                      '${(fraccion * 100).round()} %',
                      textAlign: TextAlign.end,
                      style: tema.textTheme.titleSmall?.copyWith(fontFeatures: cifras, color: color),
                    ),
                  ),
              ],
            ),
            if (fraccion != null) ...[
              const SizedBox(height: 6),
              _Barra(fraccion: fraccion, color: color, fondo: color.withValues(alpha: 0.16)),
            ],
            if (nota != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(nota, style: tema.textTheme.bodySmall?.copyWith(color: alerta ? esquema.error : esquema.onSurfaceVariant)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Un color por familia de nutrientes, y uno propio para cada macro, así
/// se reconocen de un vistazo. Tonos más claros en modo oscuro.
Color colorDeNutriente(Nutriente n, Brightness brillo) {
  final oscuro = brillo == Brightness.dark;
  Color par(int claro, int enOscuro) => Color(oscuro ? enOscuro : claro);
  return switch (n.clave) {
    'energia' => par(0xFFD9822B, 0xFFF4A261),
    'proteina' => par(0xFF1F8A70, 0xFF5CC8A8),
    'carbohidratos' => par(0xFF2F6FD0, 0xFF7FAEF0),
    'fibra' => par(0xFF5B8C3A, 0xFF98C27E),
    'grasa' => par(0xFFD9573B, 0xFFF2967E),
    _ => switch (n.seccion) {
        Seccion.general => par(0xFF7A7A85, 0xFFB0B0BA),
        Seccion.grasas => par(0xFFD9573B, 0xFFF2967E),
        Seccion.vitaminas => par(0xFF8350C2, 0xFFB993E6),
        Seccion.minerales => par(0xFF0F8B8D, 0xFF4FC7C9),
        Seccion.aminoacidos => par(0xFFC2457A, 0xFFEC8AB2),
      },
  };
}

class _Barra extends StatelessWidget {
  const _Barra({required this.fraccion, required this.color, required this.fondo});

  final double fraccion;
  final Color color;
  final Color fondo;

  @override
  Widget build(BuildContext context) {
    final animar = !MediaQuery.disableAnimationsOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 8,
        child: DecoratedBox(
          decoration: BoxDecoration(color: fondo),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: fraccion.clamp(0.0, 1.0)),
              duration: animar ? const Duration(milliseconds: 450) : Duration.zero,
              curve: Curves.easeOutExpo,
              builder: (context, v, _) => FractionallySizedBox(
                widthFactor: v,
                heightFactor: 1,
                child: DecoratedBox(decoration: BoxDecoration(color: color)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
