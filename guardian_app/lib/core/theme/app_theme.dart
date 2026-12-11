import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Zentrales Erscheinungsbild der App (hell + dunkel).
///
/// Alle Komponenten-Stile (Buttons, Eingabefelder, Sheets, Dialoge …) werden
/// hier gesetzt. Screens sollen Farben aus `Theme.of(context).colorScheme`
/// und Schriftstile aus `textTheme` nehmen, statt eigene Werte festzulegen —
/// sonst passen sie im Dark Mode nicht und weichen vom Rest der App ab.
abstract final class AppTheme {
  /// Markenfarbe (Hintergrund des Android-Adaptive-Icons).
  static const brandColor = Color(0xFF1565C0);

  /// App-Schrift (assets/fonts, in pubspec.yaml eingetragen).
  static const fontFamily = 'Inter';

  /// Lizenz der gebündelten Schrift für `showLicensePage` registrieren.
  static void registerFontLicenses() {
    LicenseRegistry.addLicense(() async* {
      final text = await rootBundle.loadString('assets/fonts/Inter-LICENSE.txt');
      yield LicenseEntryWithLineBreaks(const ['Inter'], text);
    });
    LicenseRegistry.addLicense(() async* {
      final text = await rootBundle
          .loadString('assets/fonts/NotoSansSymbols2-LICENSE.txt');
      yield LicenseEntryWithLineBreaks(const ['Noto Sans Symbols 2'], text);
    });
  }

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
    final base = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      fontFamily: fontFamily,
      extensions: [AppColors.forBrightness(brightness)],
    );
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

      // Seitenwechsel: Android behält den Flutter-Standard (Predictive Back
      // mit Wischgeste, sonst „Fade Forwards“ wie Android 14), Windows/Linux
      // und die Web-App am PC bekommen denselben Übergang statt des älteren
      // Zooms. iPhone/iPad (auch im Browser): iOS-Wischen von links.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}

/// Zusätzliche Statusfarben, die das [ColorScheme] nicht kennt (Erfolg,
/// Warnung). Wie die Scheme-Farben aus einem Grundton abgeleitet, damit sie
/// in Hell und Dunkel lesbar sind — statt `Colors.green`/`Colors.orange`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color onWarningContainer;

  const AppColors({
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
  });

  static const _successSeed = Color(0xFF2E7D32);
  static const _warningSeed = Color(0xFFEF6C00);

  factory AppColors.forBrightness(Brightness brightness) {
    // Text/Icons kräftig (`fidelity`), Flächen ruhig (`tonalSpot`) —
    // `vibrant` macht Grün grell (Neon im Dunkelmodus).
    ColorScheme tones(Color seed, DynamicSchemeVariant variant) =>
        ColorScheme.fromSeed(
          seedColor: seed,
          brightness: brightness,
          dynamicSchemeVariant: variant,
        );
    final s = tones(_successSeed, DynamicSchemeVariant.fidelity);
    final sc = tones(_successSeed, DynamicSchemeVariant.tonalSpot);
    final w = tones(_warningSeed, DynamicSchemeVariant.fidelity);
    final wc = tones(_warningSeed, DynamicSchemeVariant.tonalSpot);
    return AppColors(
      success: s.primary,
      onSuccess: s.onPrimary,
      successContainer: sc.primaryContainer,
      onSuccessContainer: sc.onPrimaryContainer,
      warning: w.primary,
      onWarning: w.onPrimary,
      warningContainer: wc.primaryContainer,
      onWarningContainer: wc.onPrimaryContainer,
    );
  }

  @override
  AppColors copyWith({
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? onWarning,
    Color? warningContainer,
    Color? onWarningContainer,
  }) =>
      AppColors(
        success: success ?? this.success,
        onSuccess: onSuccess ?? this.onSuccess,
        successContainer: successContainer ?? this.successContainer,
        onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
        warning: warning ?? this.warning,
        onWarning: onWarning ?? this.onWarning,
        warningContainer: warningContainer ?? this.warningContainer,
        onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      );

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      success: l(success, other.success),
      onSuccess: l(onSuccess, other.onSuccess),
      successContainer: l(successContainer, other.successContainer),
      onSuccessContainer: l(onSuccessContainer, other.onSuccessContainer),
      warning: l(warning, other.warning),
      onWarning: l(onWarning, other.onWarning),
      warningContainer: l(warningContainer, other.warningContainer),
      onWarningContainer: l(onWarningContainer, other.onWarningContainer),
    );
  }
}

/// Kurzzugriff in Widgets: `context.colors.error`, `context.appColors.success`.
extension AppThemeContext on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  AppColors get appColors => Theme.of(this).extension<AppColors>()!;
}
