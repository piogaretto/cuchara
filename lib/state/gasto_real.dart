import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/gasto_real.dart';
import 'comunidad.dart';
import 'peso.dart';
import 'providers.dart';

/// Lo que la persona respondió a "¿Anotaste todo?", por día (`aaaa-mm-dd`).
class DiasCompletosNotifier extends AsyncNotifier<Map<String, bool>> {
  @override
  Future<Map<String, bool>> build() => ref.read(repositorioPerfilProvider).cargarDiasCompletos();

  Future<void> responder(String fecha, bool todo) async => _guardar({...await future, fecha: todo});

  /// Si cambia lo anotado de un día, la respuesta ya no vale.
  Future<void> olvidar(String fecha) async {
    final actual = await future;
    if (actual.containsKey(fecha)) await _guardar({...actual}..remove(fecha));
  }

  Future<void> _guardar(Map<String, bool> nuevo) async {
    state = AsyncData(nuevo);
    await ref.read(repositorioPerfilProvider).guardarDiasCompletos(nuevo);
  }
}

final diasCompletosProvider =
    AsyncNotifierProvider<DiasCompletosNotifier, Map<String, bool>>(DiasCompletosNotifier.new);

/// El gasto según el diario y el peso. null sin perfil, en el embarazo, la
/// lactancia y antes de los 18, cuando el peso cambia por otras razones.
final gastoRealProvider = FutureProvider<GastoReal?>((ref) async {
  final perfil = await ref.watch(perfilProvider.future);
  if (perfil == null || perfil.sinBalanza) return null;
  final recetas = await ref.watch(recetasDisponiblesProvider.future);
  return calcularGastoReal(
    diario: await ref.watch(diarioProvider.future),
    respuestas: await ref.watch(diasCompletosProvider.future),
    tipos: {for (final r in recetas) r.id: r.tipoComida},
    pesadas: await ref.watch(pesosProvider.future),
    perfil: perfil,
    hoy: ref.watch(hoyProvider),
  );
});
