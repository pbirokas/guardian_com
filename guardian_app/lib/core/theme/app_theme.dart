import 'package:flutter/material.dart';

/// Zentrales Erscheinungsbild der App (hell + dunkel).
///
/// Alle Komponenten-Stile (Buttons, Eingabefelder, Sheets, Dialoge …) werden
/// hier gesetzt. Screens sollen Farben aus `Theme.of(context).colorScheme`
/// und Schriftstile aus `textTheme` nehmen, statt eigene Werte festzulegen —
/// sonst passen sie im Dark Mode nicht und weichen vom Rest der App ab.
abstract final class AppTheme {
  /// Markenfarbe (Hintergrund des Android-Adaptive-Icons).
  static const brandColor = Color(0xFF1565C0);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static const _radiusSmall = 12.0;
  static const _radiusLarge = 28.0;

  static ThemeData _build(Brightness brightness) {
    // `vibrant` hält das Primärblau nah an der Markenfarbe; `tonalSpot`
    // (Flutter-Standard) entsättigt es zu einem Graublau.
    final scheme = ColorScheme.fromSeed(
      seedColor: brandColor,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
    );
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    final text = base.textTheme;

    final smallShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(_radiusSmall),
    );
    final buttonText = WidgetStatePropertyAll(
      text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    );

    return base.copyWith(
      appBarTheme: AppBarThemeData(
        centerTitle: false,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        scrolledUnderElevation: 2,
        titleTextStyle: text.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),

      // Eingabefelder: gefüllt, rundum abgerundet, ohne Linie im Ruhezustand;
      // beim Fokus erscheint eine Linie in der Primärfarbe. Felder mit
      // `border: InputBorder.none` bleiben randlos (setzen dann `filled: false`).
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        border: const UnderlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(_radiusSmall)),
        ),
        activeIndicatorBorder: WidgetStateBorderSide.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return BorderSide.none;
          if (states.contains(WidgetState.error)) {
            return BorderSide(
              color: scheme.error,
              width: states.contains(WidgetState.focused) ? 2 : 1,
            );
          }
          if (states.contains(WidgetState.focused)) {
            return BorderSide(color: scheme.primary, width: 2);
          }
          return BorderSide.none;
        }),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(textStyle: buttonText),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(textStyle: buttonText),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(textStyle: buttonText),
      ),

      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
        ),
      ),

      chipTheme: const ChipThemeData(shape: StadiumBorder()),

      // Griff zentral: Sheets zeichnen keinen eigenen mehr.
      bottomSheetTheme: BottomSheetThemeData(
        showDragHandle: true,
        dragHandleColor: scheme.onSurfaceVariant.withValues(alpha: 0.4),
        backgroundColor: scheme.surfaceContainerLow,
        modalBackgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(_radiusLarge)),
        ),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_radiusLarge),
        ),
        titleTextStyle: text.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),

      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        shape: smallShape,
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: smallShape,
      ),

      // Aktiver Tab als Pille in der Markenfarbe statt Unterstrich; das Band
      // dahinter zeichnet `AppTabBar` (core/widgets/app_tab_bar.dart).
      tabBarTheme: TabBarThemeData(
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        dividerColor: Colors.transparent,
        splashBorderRadius: BorderRadius.circular(16),
        labelColor: scheme.onPrimaryContainer,
        unselectedLabelColor: scheme.onSurfaceVariant,
        labelStyle: text.labelMedium?.copyWith(fontWeight: FontWeight.w700),
        unselectedLabelStyle:
            text.labelMedium?.copyWith(fontWeight: FontWeight.w500),
      ),

      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.6),
      ),
    );
  }
}
