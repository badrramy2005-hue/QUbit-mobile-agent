import 'package:flutter/material.dart';

/// Qubit-agent visual tokens per v2 spec §2:
/// Pure Black base + white type in dark, Pure White base + deep black type in
/// light, with translucent hairline glass surfaces.
abstract final class AppTheme {
  static const Color pureBlack = Color(0xFF000000);
  static const Color nearBlack = Color(0xFF0A0A0C);
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color offWhite = Color(0xFFF8F9FA);
  static const Color ink = Color(0xFF0A0A0C);
  static const Color inkSoft = Color(0xFF1F2937);
  static const Color mist = Color(0xFFE5E7EB);

  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: ink,
      onPrimary: pureWhite,
      primaryContainer: Color(0xFFEDEFF2),
      onPrimaryContainer: ink,
      secondary: inkSoft,
      onSecondary: pureWhite,
      secondaryContainer: Color(0xFFF1F3F5),
      onSecondaryContainer: ink,
      tertiary: Color(0xFF374151),
      onTertiary: pureWhite,
      tertiaryContainer: Color(0xFFEEF0F3),
      onTertiaryContainer: ink,
      error: Color(0xFFB3261E),
      onError: pureWhite,
      surface: pureWhite,
      onSurface: ink,
      surfaceContainerHighest: offWhite,
      onSurfaceVariant: Color(0xFF4B5563),
      outline: Color(0xFF9CA3AF),
      outlineVariant: Color(0xFFE5E7EB),
      shadow: Color(0x14000000),
      scrim: Color(0x66000000),
      inverseSurface: nearBlack,
      onInverseSurface: pureWhite,
      inversePrimary: mist,
    );
    return _build(scheme);
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: pureWhite,
      onPrimary: pureBlack,
      primaryContainer: Color(0xFF1B1C20),
      onPrimaryContainer: pureWhite,
      secondary: mist,
      onSecondary: pureBlack,
      secondaryContainer: Color(0xFF16171A),
      onSecondaryContainer: pureWhite,
      tertiary: mist,
      onTertiary: pureBlack,
      tertiaryContainer: Color(0xFF141518),
      onTertiaryContainer: pureWhite,
      error: Color(0xFFFF8A80),
      onError: Color(0xFF3B0906),
      surface: pureBlack,
      onSurface: pureWhite,
      surfaceContainerHighest: nearBlack,
      onSurfaceVariant: mist,
      outline: Color(0xFF6B7280),
      outlineVariant: Color(0xFF1F2024),
      shadow: Color(0x66000000),
      scrim: Color(0x99000000),
      inverseSurface: pureWhite,
      onInverseSurface: ink,
      inversePrimary: inkSoft,
    );
    return _build(scheme);
  }

  /// Soft charcoal glass dark preset: elevated charcoal surfaces with slightly
  /// softer contrast than pure obsidian black.
  static ThemeData charcoalDark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: pureWhite,
      onPrimary: Color(0xFF111214),
      primaryContainer: Color(0xFF24262B),
      onPrimaryContainer: pureWhite,
      secondary: Color(0xFFD6D8DD),
      onSecondary: Color(0xFF111214),
      secondaryContainer: Color(0xFF1E2024),
      onSecondaryContainer: pureWhite,
      tertiary: Color(0xFFD6D8DD),
      onTertiary: Color(0xFF111214),
      tertiaryContainer: Color(0xFF1A1C20),
      onTertiaryContainer: pureWhite,
      error: Color(0xFFFF8A80),
      onError: Color(0xFF3B0906),
      surface: Color(0xFF151619),
      onSurface: Color(0xFFF4F5F7),
      surfaceContainerHighest: Color(0xFF23252A),
      onSurfaceVariant: Color(0xFFB8BCC5),
      outline: Color(0xFF7C8290),
      outlineVariant: Color(0xFF2C2F35),
      shadow: Color(0x88000000),
      scrim: Color(0x99000000),
      inverseSurface: pureWhite,
      onInverseSurface: ink,
      inversePrimary: inkSoft,
    );
    return _build(scheme);
  }

  static ThemeData _build(ColorScheme scheme) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      canvasColor: scheme.surface,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
    );
    final textTheme = base.textTheme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    final radius = BorderRadius.circular(20);
    return base.copyWith(
      textTheme: textTheme,
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerHighest.withValues(
          alpha: scheme.brightness == Brightness.dark ? 0.72 : 0.72,
        ),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: scheme.onSurface.withValues(alpha: 0.08),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.brightness == Brightness.dark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.black.withValues(alpha: 0.035),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: scheme.onSurface.withValues(alpha: 0.10),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: scheme.onSurface.withValues(alpha: 0.10),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: scheme.onSurface.withValues(alpha: 0.35),
          ),
        ),
        contentPadding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.brightness == Brightness.dark
            ? nearBlack
            : pureWhite,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(
            color: scheme.onSurface.withValues(alpha: 0.08),
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.brightness == Brightness.dark
            ? nearBlack
            : pureWhite,
        modalBackgroundColor: scheme.brightness == Brightness.dark
            ? nearBlack
            : pureWhite,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        width: 320,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.brightness == Brightness.dark
            ? const Color(0xFF1B1C20)
            : ink,
        contentTextStyle: TextStyle(color: scheme.brightness == Brightness.dark ? pureWhite : pureWhite),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.brightness == Brightness.dark ? nearBlack : pureWhite,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: scheme.onSurface.withValues(alpha: 0.10),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          side: BorderSide(color: scheme.onSurface.withValues(alpha: 0.16)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.onSurface,
        linearTrackColor: scheme.onSurface.withValues(alpha: 0.10),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.onSurface.withValues(alpha: 0.5),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : scheme.onSurface.withValues(alpha: 0.7),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.onSurface.withValues(alpha: 0.14),
        ),
      ),
    );
  }
}
