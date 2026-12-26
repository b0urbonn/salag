// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/models/scam_models.dart';
import 'app_tokens.dart';

abstract final class AppTheme {
  static ThemeData light() => forId(AppThemeId.sage);

  static ThemeData forId(AppThemeId id) {
    final palette = AppPalette.ofId(id);
    final brightness = palette.isDark ? Brightness.dark : Brightness.light;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.brand,
      onPrimary: palette.onBrand,
      primaryContainer: palette.brandTint,
      onPrimaryContainer: palette.brandDark,
      secondary: palette.ink,
      onSecondary: palette.ctaInk,
      secondaryContainer: palette.tint,
      onSecondaryContainer: palette.ink,
      surface: palette.surface,
      onSurface: palette.ink,
      onSurfaceVariant: palette.muted,
      error: palette.riskHigh,
      onError: palette.isDark ? palette.canvas : palette.surface,
      outline: palette.lineStrong,
      outlineVariant: palette.line,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.canvas,
      fontFamily: AppTypography.bodyFamily,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      extensions: [palette],
      textTheme: TextTheme(
        displayLarge: AppTypography.display.copyWith(color: palette.ink),
        headlineLarge: AppTypography.h1.copyWith(color: palette.ink),
        headlineMedium: AppTypography.h2.copyWith(color: palette.ink),
        titleMedium: AppTypography.title.copyWith(color: palette.ink),
        bodyLarge: AppTypography.body.copyWith(color: palette.ink),
        bodyMedium: AppTypography.bodySoft.copyWith(color: palette.inkSoft),
        bodySmall: AppTypography.meta.copyWith(color: palette.muted),
        labelLarge: AppTypography.label.copyWith(color: palette.ink),
        labelSmall: AppTypography.eyebrow.copyWith(color: palette.muted),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.borderLg,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.borderXl,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.xl),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          backgroundColor: palette.ctaFill,
          foregroundColor: palette.ctaInk,
          disabledBackgroundColor: palette.disabledFill,
          disabledForegroundColor: palette.disabledInk,
          elevation: 0,
          textStyle: AppTypography.button,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadius.borderMd,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          foregroundColor: palette.ink,
          side: BorderSide(
            color: palette.lineStrong,
            width: palette.cardBorderWidth,
          ),
          textStyle: AppTypography.label,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadius.borderMd,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.tint,
        selectedColor: palette.brandTint,
        disabledColor: palette.disabledFill,
        elevation: 0,
        pressElevation: 0,
        side: BorderSide.none,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.borderPill,
        ),
        labelStyle: AppTypography.label.copyWith(
          fontSize: 13,
          color: palette.inkSoft,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.line,
        thickness: 1,
        space: 1,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.onBrand;
          }
          return palette.isDark ? palette.muted : palette.surface;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.brand;
          }
          return palette.lineStrong;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.ctaFill,
        contentTextStyle: AppTypography.bodySoft.copyWith(
          color: palette.ctaInk,
          fontSize: 14.5,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.borderMd,
        ),
        elevation: 6,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.canvas,
        hintStyle: AppTypography.bodyMuted.copyWith(
          fontSize: 15.5,
          color: palette.muted,
        ),
        contentPadding: const EdgeInsets.all(16),
        border: OutlineInputBorder(
          borderRadius: AppRadius.borderMd,
          borderSide: BorderSide(
            color: palette.line,
            width: palette.cardBorderWidth,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.borderMd,
          borderSide: BorderSide(
            color: palette.line,
            width: palette.cardBorderWidth,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.borderMd,
          borderSide: BorderSide(color: palette.brand, width: 2),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: palette.brand,
        selectionColor: palette.brandTint,
        selectionHandleColor: palette.brand,
      ),
    );
  }
}
