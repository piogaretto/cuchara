import 'package:material_ui/material_ui.dart';

/// Cuchara: azul cobalto de olla enlozada y amarillo yema. Se aleja del
/// verde "saludable" y del terracota de siempre. El azul manda (botones,
/// enlaces); la yema marca lo elegido (pestaña activa, segmentos, tonales).
const _cobalto = Color(0xFF2346A8);

const _yemaClaro = Color(0xFFFFE08A);
const _sobreYemaClaro = Color(0xFF3A2C00);
const _yemaOscuro = Color(0xFF5A4500);
const _sobreYemaOscuro = Color(0xFFFFE08A);

/// Cifras tabulares: las cantidades y las kcal se alinean en columna.
const cifras = [FontFeature.tabularFigures()];

ThemeData construirTema(Brightness brillo) {
  final oscuro = brillo == Brightness.dark;
  final esquema = ColorScheme.fromSeed(
    seedColor: _cobalto,
    brightness: brillo,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  ).copyWith(
    secondaryContainer: oscuro ? _yemaOscuro : _yemaClaro,
    onSecondaryContainer: oscuro ? _sobreYemaOscuro : _sobreYemaClaro,
  );
  final base = ThemeData(
    colorScheme: esquema,
    useMaterial3: true,
    fontFamily: 'Figtree',
    // Figtree no trae el signo del colón (₡): sale con la letra del teléfono.
    fontFamilyFallback: const ['sans-serif'],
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
