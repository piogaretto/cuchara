import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/traducir.dart';
import '../../models/receta.dart';
import '../../state/providers.dart';

/// Avisa que una receta ya elegida no va con lo que la persona necesita: la
/// guardó o la planificó antes de marcar, por ejemplo, una alergia. No ocupa
/// lugar si va bien.
class AvisoNoVa extends ConsumerWidget {
  const AvisoNoVa(this.receta, {super.key});

  final Receta? receta;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final va = ref.watch(vaConmigoProvider).value;
    if (receta == null || va == null || va(receta!)) return const SizedBox.shrink();
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(Icons.no_food_outlined, size: 18, color: tema.colorScheme.error),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'No va con lo que necesitás'.tr,
              style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }
}
