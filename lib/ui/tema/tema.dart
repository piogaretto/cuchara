import 'package:material_ui/material_ui.dart';

/// Remolacha: el acento sale de la verdulería, no del verde "saludable"
/// de siempre. Las superficies quedan apenas teñidas de ese tono.
const _remolacha = Color(0xFF8C2155);

/// Cifras tabulares: las cantidades y las kcal se alinean en columna.
const cifras = [FontFeature.tabularFigures()];

ThemeData construirTema(Brightness brillo) {
  final esquema = ColorScheme.fromSeed(
    seedColor: _remolacha,
    brightness: brillo,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  );
  final base = ThemeData(
    colorScheme: esquema,
    useMaterial3: true,
    fontFamily: 'Figtree',
  );
  final t = base.textTheme;
  return base.copyWith(
    textTheme: t.copyWith(
      headlineLarge: t.headlineLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.6),
      headlineMedium: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.5),
      headlineSmall: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3),
      titleLarge: t.titleLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.2),
      titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      titleSmall: t.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: esquema.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
    ),
    chipTheme: base.chipTheme.copyWith(
      side: BorderSide(color: esquema.outlineVariant),
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 20),
      minVerticalPadding: 12,
    ),
    dividerTheme: DividerThemeData(color: esquema.outlineVariant, space: 1),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
