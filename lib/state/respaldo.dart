import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/respaldo.dart';
import 'providers.dart';

final repositorioRespaldoProvider = Provider<RepositorioRespaldo>((ref) => RepositorioRespaldo());

/// Cuándo se guardó la última copia y, si se recuperó una hace poco, cuándo.
final estadoRespaldoProvider = FutureProvider<({DateTime? ultima, DateTime? deshacer})>((ref) async {
  final repo = ref.watch(repositorioRespaldoProvider);
  return (ultima: await repo.ultimaCopia(), deshacer: await repo.paraDeshacer(ref.watch(relojProvider)()));
});
