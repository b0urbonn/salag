// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/models/scam_models.dart';

/// Core default color tokens (Guardia Carbon Minimal Black & White).
abstract final class AppColors {
  static const Color canvas = Color(0xFFF6F5F2);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color tint = Color(0xFFECEBE6);
  static const Color tintStrong = Color(0xFFE0DFD9);
  static const Color line = Color(0xFFE5E4DE);
  static const Color lineStrong = Color(0xFFCECCC5);

  static const Color ink = Color(0xFF121316);
  static const Color inkSoft = Color(0xFF2E3036);
  static const Color muted = Color(0xFF666870);

  static const Color brand = Color(0xFF121316);
  static const Color brandDark = Color(0xFF08090B);
  static const Color brandTint = Color(0xFFECEBE7);
  static const Color brandBorder = Color(0xFFD4D2CB);

  static const Color disabledFill = Color(0xFFE5E4DF);
  static const Color disabledInk = Color(0xFF8C8E96);

  static const Color riskHigh = Color(0xFFDC2626);
  static const Color riskHighTint = Color(0xFFFEF2F2);
  static const Color riskHighBorder = Color(0xFFFECACA);

  static const Color riskMedium = Color(0xFFC2610A);
  static const Color riskMediumTint = Color(0xFFFEF5E6);
  static const Color riskMediumBorder = Color(0xFFF6DBAE);

  static const Color riskLow = Color(0xFF0F8A5F);
  static const Color riskLowTint = Color(0xFFE6F6F0);
  static const Color riskLowBorder = Color(0xFFBBE5D5);
}

/// Live 4-theme palette (Sage Light, Manila Warm, Gabi OLED Dark, Araw High-Contrast).
/// Uses clean borderless tonal separation (tinted canvas vs crisp surface + whisper shadow)
/// on Light/Warm themes, and crisp structural hairlines on Dark and High-Contrast themes.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.id,
    required this.isDark,
    required this.canvas,
    required this.surface,
    required this.tint,
    required this.tintStrong,
    required this.line,
    required this.lineStrong,
    required this.ink,
    required this.inkSoft,
    required this.muted,
    required this.brand,
    required this.brandDark,
    required this.brandLight,
    required this.brandTint,
    required this.brandBorder,
    required this.ctaFill,
    required this.ctaInk,
    required this.disabledFill,
    required this.disabledInk,
    required this.riskHigh,
    required this.riskHighTint,
    required this.riskHighBorder,
    required this.riskMedium,
    required this.riskMediumTint,
    required this.riskMediumBorder,
    required this.riskLow,
    required this.riskLowTint,
    required this.riskLowBorder,
    required this.cardBorderWidth,
    required this.showDefaultCardBorder,
  });

  final AppThemeId id;
  final bool isDark;
  final Color canvas;
  final Color surface;
  final Color tint;
  final Color tintStrong;
  final Color line;
  final Color lineStrong;
  final Color ink;
  final Color inkSoft;
  final Color muted;
  final Color brand;
  final Color brandDark;
  final Color brandLight;
  final Color brandTint;
  final Color brandBorder;
  final Color ctaFill;
  final Color ctaInk;
  final Color disabledFill;
  final Color disabledInk;
  final Color riskHigh;
  final Color riskHighTint;
  final Color riskHighBorder;
  final Color riskMedium;
  final Color riskMediumTint;
  final Color riskMediumBorder;
  final Color riskLow;
  final Color riskLowTint;
  final Color riskLowBorder;
  final double cardBorderWidth;
  final bool showDefaultCardBorder;

  /// High-contrast foreground color intended for text/icons on [brand] fills
  /// (white on Light Carbon/Warm/Contrast, pitch black on Dark OLED silver-white).
  Color get onBrand => isDark ? const Color(0xFF09090B) : Colors.white;

  /// Subtle recessed/muted surface tint for inset containers and pills.
  Color get surfaceMuted => tint;

  /// Delicate top-edge specular sheen for elevated surfaces and floating docks.
  Color get specularTop => isDark
      ? Colors.white.withValues(alpha: 0.06)
      : Colors.white.withValues(alpha: 0.72);

  /// Refined editorial monochrome gradient within the active brand hue.
  /// Guarantees WCAG AA+ contrast for [onBrand] foreground ink across all 4 themes.
  LinearGradient get brandHeroGradient => isDark
      ? LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.52, 1.0],
          colors: [
            Color.lerp(brand, brandLight, 0.22)!,
            brand,
            Color.lerp(brand, canvas, 0.14)!,
          ],
        )
      : LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.56, 1.0],
          colors: [
            brand,
            Color.lerp(brand, brandDark, 0.44)!,
            brandDark,
          ],
        );

  List<BoxShadow> get cardShadows => isDark
      ? const [
          BoxShadow(
            color: Color(0x29000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ]
      : AppShadows.card;

  /// Soft crisp elevation shadow for focal cards, sheets, and modals.
  List<BoxShadow> get elevatedShadows => isDark
      ? const [
          BoxShadow(
            color: Color(0x3D000000),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ]
      : AppShadows.elevated;

  List<BoxShadow> get floatingShadows => isDark
      ? const [
          BoxShadow(
            color: Color(0x59000000),
            blurRadius: 20,
            offset: Offset(0, 6),
          ),
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ]
      : AppShadows.floating;

  /// 1. Light (Carbon Minimal: Matte Carbon #121316 + Warm Paper White cards;
  ///    color reserved strictly for Green Safe / Amber Caution / Red Scam)
  static const AppPalette sage = AppPalette(
    id: AppThemeId.sage,
    isDark: false,
    canvas: Color(0xFFF6F5F2),
    surface: Color(0xFFFFFFFF),
    tint: Color(0xFFECEBE6),
    tintStrong: Color(0xFFE0DFD9),
    line: Color(0xFFE5E4DE),
    lineStrong: Color(0xFFCECCC5),
    ink: Color(0xFF121316),
    inkSoft: Color(0xFF2E3036),
    muted: Color(0xFF666870),
    brand: Color(0xFF121316),
    brandDark: Color(0xFF08090B),
    brandLight: Color(0xFF34363E),
    brandTint: Color(0xFFECEBE7),
    brandBorder: Color(0xFFD4D2CB),
    ctaFill: Color(0xFF121316),
    ctaInk: Color(0xFFFFFFFF),
    disabledFill: Color(0xFFE5E4DF),
    disabledInk: Color(0xFF8C8E96),
    riskHigh: Color(0xFFDC2626),
    riskHighTint: Color(0xFFFEF2F2),
    riskHighBorder: Color(0xFFFECACA),
    riskMedium: Color(0xFFC2610A),
    riskMediumTint: Color(0xFFFEF5E6),
    riskMediumBorder: Color(0xFFF6DBAE),
    riskLow: Color(0xFF0F8A5F),
    riskLowTint: Color(0xFFE6F6F0),
    riskLowBorder: Color(0xFFBBE5D5),
    cardBorderWidth: 1.0,
    showDefaultCardBorder: false,
  );

  /// 2. Warm (Editorial Ivory Paper + Espresso Charcoal #231F1D)
  static const AppPalette manila = AppPalette(
    id: AppThemeId.manila,
    isDark: false,
    canvas: Color(0xFFFAF7F2),
    surface: Color(0xFFFFFFFF),
    tint: Color(0xFFF1ECE4),
    tintStrong: Color(0xFFE5DDD1),
    line: Color(0xFFEAE3D8),
    lineStrong: Color(0xFFD4C9BA),
    ink: Color(0xFF1C1917),
    inkSoft: Color(0xFF3A3430),
    muted: Color(0xFF6D655E),
    brand: Color(0xFF231F1D),
    brandDark: Color(0xFF14110F),
    brandLight: Color(0xFF47403C),
    brandTint: Color(0xFFF0EAE2),
    brandBorder: Color(0xFFD7CCC0),
    ctaFill: Color(0xFF1C1917),
    ctaInk: Color(0xFFFFFFFF),
    disabledFill: Color(0xFFE8E1D7),
    disabledInk: Color(0xFF8E857C),
    riskHigh: Color(0xFFDC2626),
    riskHighTint: Color(0xFFFEF2F2),
    riskHighBorder: Color(0xFFFECACA),
    riskMedium: Color(0xFFA85800),
    riskMediumTint: Color(0xFFFEF5E4),
    riskMediumBorder: Color(0xFFF3D79E),
    riskLow: Color(0xFF147A52),
    riskLowTint: Color(0xFFE5F6ED),
    riskLowBorder: Color(0xFFB9E4CE),
    cardBorderWidth: 1.0,
    showDefaultCardBorder: false,
  );

  /// 3. Dark (Stealth Pitch-Black OLED + Smoked Graphite + Pure Monochrome Ink)
  static const AppPalette gabi = AppPalette(
    id: AppThemeId.gabi,
    isDark: true,
    canvas: Color(0xFF09090B),
    surface: Color(0xFF131316),
    tint: Color(0xFF1C1C21),
    tintStrong: Color(0xFF27272E),
    line: Color(0xFF24242B),
    lineStrong: Color(0xFF3A3A44),
    ink: Color(0xFFFAFAFA),
    inkSoft: Color(0xFFD8D8DF),
    muted: Color(0xFF94949F),
    brand: Color(0xFFF4F4F6),
    brandDark: Color(0xFFFFFFFF),
    brandLight: Color(0xFFFFFFFF),
    brandTint: Color(0xFF1F1F26),
    brandBorder: Color(0xFF3B3B47),
    ctaFill: Color(0xFFFAFAFA),
    ctaInk: Color(0xFF09090B),
    disabledFill: Color(0xFF1E1E24),
    disabledInk: Color(0xFF6B6B76),
    riskHigh: Color(0xFFFF5C67),
    riskHighTint: Color(0xFF301418),
    riskHighBorder: Color(0xFF6E2630),
    riskMedium: Color(0xFFFBBF24),
    riskMediumTint: Color(0xFF2D2211),
    riskMediumBorder: Color(0xFF664B1C),
    riskLow: Color(0xFF34D399),
    riskLowTint: Color(0xFF102B23),
    riskLowBorder: Color(0xFF225647),
    cardBorderWidth: 1.0,
    showDefaultCardBorder: true,
  );

  /// 4. High Contrast (Stark White + Pure Jet Black + 1.5px Structural Borders)
  static const AppPalette araw = AppPalette(
    id: AppThemeId.araw,
    isDark: false,
    canvas: Color(0xFFF7F7F6),
    surface: Color(0xFFFFFFFF),
    tint: Color(0xFFECECEB),
    tintStrong: Color(0xFFDADAD8),
    line: Color(0xFF7D7D85),
    lineStrong: Color(0xFF16161A),
    ink: Color(0xFF000000),
    inkSoft: Color(0xFF121215),
    muted: Color(0xFF33333A),
    brand: Color(0xFF000000),
    brandDark: Color(0xFF000000),
    brandLight: Color(0xFF222228),
    brandTint: Color(0xFFE9E9EC),
    brandBorder: Color(0xFF55555E),
    ctaFill: Color(0xFF000000),
    ctaInk: Color(0xFFFFFFFF),
    disabledFill: Color(0xFFD6D6DC),
    disabledInk: Color(0xFF4B4B54),
    riskHigh: Color(0xFFB3121E),
    riskHighTint: Color(0xFFFCE6E8),
    riskHighBorder: Color(0xFFD97C84),
    riskMedium: Color(0xFF874000),
    riskMediumTint: Color(0xFFFEF0D6),
    riskMediumBorder: Color(0xFFD59344),
    riskLow: Color(0xFF066343),
    riskLowTint: Color(0xFFD8F3E9),
    riskLowBorder: Color(0xFF4CA385),
    cardBorderWidth: 1.5,
    showDefaultCardBorder: true,
  );

  static AppPalette ofId(AppThemeId id) {
    return switch (id) {
      AppThemeId.sage => sage,
      AppThemeId.manila => manila,
      AppThemeId.gabi => gabi,
      AppThemeId.araw => araw,
    };
  }

  @override
  AppPalette copyWith({
    AppThemeId? id,
    bool? isDark,
    Color? canvas,
    Color? surface,
    Color? tint,
    Color? tintStrong,
    Color? line,
    Color? lineStrong,
    Color? ink,
    Color? inkSoft,
    Color? muted,
    Color? brand,
    Color? brandDark,
    Color? brandLight,
    Color? brandTint,
    Color? brandBorder,
    Color? ctaFill,
    Color? ctaInk,
    Color? disabledFill,
    Color? disabledInk,
    Color? riskHigh,
    Color? riskHighTint,
    Color? riskHighBorder,
    Color? riskMedium,
    Color? riskMediumTint,
    Color? riskMediumBorder,
    Color? riskLow,
    Color? riskLowTint,
    Color? riskLowBorder,
    double? cardBorderWidth,
    bool? showDefaultCardBorder,
  }) {
    return AppPalette(
      id: id ?? this.id,
      isDark: isDark ?? this.isDark,
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      tint: tint ?? this.tint,
      tintStrong: tintStrong ?? this.tintStrong,
      line: line ?? this.line,
      lineStrong: lineStrong ?? this.lineStrong,
      ink: ink ?? this.ink,
      inkSoft: inkSoft ?? this.inkSoft,
      muted: muted ?? this.muted,
      brand: brand ?? this.brand,
      brandDark: brandDark ?? this.brandDark,
      brandLight: brandLight ?? this.brandLight,
      brandTint: brandTint ?? this.brandTint,
      brandBorder: brandBorder ?? this.brandBorder,
      ctaFill: ctaFill ?? this.ctaFill,
      ctaInk: ctaInk ?? this.ctaInk,
      disabledFill: disabledFill ?? this.disabledFill,
      disabledInk: disabledInk ?? this.disabledInk,
      riskHigh: riskHigh ?? this.riskHigh,
      riskHighTint: riskHighTint ?? this.riskHighTint,
      riskHighBorder: riskHighBorder ?? this.riskHighBorder,
      riskMedium: riskMedium ?? this.riskMedium,
      riskMediumTint: riskMediumTint ?? this.riskMediumTint,
      riskMediumBorder: riskMediumBorder ?? this.riskMediumBorder,
      riskLow: riskLow ?? this.riskLow,
      riskLowTint: riskLowTint ?? this.riskLowTint,
      riskLowBorder: riskLowBorder ?? this.riskLowBorder,
      cardBorderWidth: cardBorderWidth ?? this.cardBorderWidth,
      showDefaultCardBorder:
          showDefaultCardBorder ?? this.showDefaultCardBorder,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      id: t < 0.5 ? id : other.id,
      isDark: t < 0.5 ? isDark : other.isDark,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      tint: Color.lerp(tint, other.tint, t)!,
      tintStrong: Color.lerp(tintStrong, other.tintStrong, t)!,
      line: Color.lerp(line, other.line, t)!,
      lineStrong: Color.lerp(lineStrong, other.lineStrong, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkSoft: Color.lerp(inkSoft, other.inkSoft, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      brandDark: Color.lerp(brandDark, other.brandDark, t)!,
      brandLight: Color.lerp(brandLight, other.brandLight, t)!,
      brandTint: Color.lerp(brandTint, other.brandTint, t)!,
      brandBorder: Color.lerp(brandBorder, other.brandBorder, t)!,
      ctaFill: Color.lerp(ctaFill, other.ctaFill, t)!,
      ctaInk: Color.lerp(ctaInk, other.ctaInk, t)!,
      disabledFill: Color.lerp(disabledFill, other.disabledFill, t)!,
      disabledInk: Color.lerp(disabledInk, other.disabledInk, t)!,
      riskHigh: Color.lerp(riskHigh, other.riskHigh, t)!,
      riskHighTint: Color.lerp(riskHighTint, other.riskHighTint, t)!,
      riskHighBorder: Color.lerp(riskHighBorder, other.riskHighBorder, t)!,
      riskMedium: Color.lerp(riskMedium, other.riskMedium, t)!,
      riskMediumTint: Color.lerp(riskMediumTint, other.riskMediumTint, t)!,
      riskMediumBorder:
          Color.lerp(riskMediumBorder, other.riskMediumBorder, t)!,
      riskLow: Color.lerp(riskLow, other.riskLow, t)!,
      riskLowTint: Color.lerp(riskLowTint, other.riskLowTint, t)!,
      riskLowBorder: Color.lerp(riskLowBorder, other.riskLowBorder, t)!,
      cardBorderWidth:
          cardBorderWidth + (other.cardBorderWidth - cardBorderWidth) * t,
      showDefaultCardBorder:
          t < 0.5 ? showDefaultCardBorder : other.showDefaultCardBorder,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.sage;
}

@immutable
class RiskPalette {
  const RiskPalette({
    required this.accent,
    required this.tint,
    required this.border,
    required this.iconName,
    required this.eyebrowTaglish,
  });

  final Color accent;
  final Color tint;
  final Color border;
  final String iconName;
  final String eyebrowTaglish;

  static RiskPalette of(RiskLevel level,
      [AppPalette palette = AppPalette.sage]) {
    return switch (level) {
      RiskLevel.high => RiskPalette(
          accent: palette.riskHigh,
          tint: palette.riskHighTint,
          border: palette.riskHighBorder,
          iconName: 'shield-ban',
          eyebrowTaglish: 'HIGH RISK',
        ),
      RiskLevel.medium => RiskPalette(
          accent: palette.riskMedium,
          tint: palette.riskMediumTint,
          border: palette.riskMediumBorder,
          iconName: 'shield-alert',
          eyebrowTaglish: 'SUSPICIOUS',
        ),
      RiskLevel.low => RiskPalette(
          accent: palette.riskLow,
          tint: palette.riskLowTint,
          border: palette.riskLowBorder,
          iconName: 'shield-check',
          eyebrowTaglish: 'LOW SIGNAL',
        ),
    };
  }
}

abstract final class AppRadius {
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double pill = 999;

  static const BorderRadius borderSm = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius borderMd = BorderRadius.all(Radius.circular(md));
  static const BorderRadius borderLg = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius borderXl = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius borderPill =
      BorderRadius.all(Radius.circular(pill));
}

abstract final class AppShadows {
  static const List<BoxShadow> card = [
    BoxShadow(
      color: Color(0x07111614),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
    BoxShadow(
      color: Color(0x04111614),
      blurRadius: 2,
      offset: Offset(0, 1),
    ),
  ];

  static const List<BoxShadow> elevated = [
    BoxShadow(
      color: Color(0x0E111614),
      blurRadius: 16,
      offset: Offset(0, 4),
    ),
    BoxShadow(
      color: Color(0x06111614),
      blurRadius: 3,
      offset: Offset(0, 1),
    ),
  ];

  static const List<BoxShadow> floating = [
    BoxShadow(
      color: Color(0x12111614),
      blurRadius: 20,
      offset: Offset(0, 6),
    ),
    BoxShadow(
      color: Color(0x06111614),
      blurRadius: 4,
      offset: Offset(0, 2),
    ),
  ];
}

abstract final class AppDurations {
  static const Duration press = Duration(milliseconds: 110);
  static const Duration selection = Duration(milliseconds: 180);
  static const Duration nav = Duration(milliseconds: 220);
  static const Duration pageTransition = Duration(milliseconds: 260);
  static const Duration reveal = Duration(milliseconds: 420);
  static const Duration stagger = Duration(milliseconds: 60);
  static const Duration countUp = Duration(milliseconds: 560);
}

abstract final class AppTypography {
  static const String displayFamily = 'InterTight';
  static const String bodyFamily = 'Inter';
  static const String monoFamily = 'JetBrainsMono';

  static const TextStyle display = TextStyle(
    fontFamily: displayFamily,
    fontSize: 32,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.0,
    height: 1.05,
    color: AppColors.ink,
  );

  static const TextStyle h1 = TextStyle(
    fontFamily: displayFamily,
    fontSize: 26,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.75,
    height: 1.1,
    color: AppColors.ink,
  );

  static const TextStyle h2 = TextStyle(
    fontFamily: displayFamily,
    fontSize: 19,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.45,
    height: 1.2,
    color: AppColors.ink,
  );

  static const TextStyle title = TextStyle(
    fontFamily: displayFamily,
    fontSize: 16.5,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.35,
    height: 1.26,
    color: AppColors.ink,
  );

  static const TextStyle body = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 15.5,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: AppColors.ink,
  );

  static const TextStyle bodySoft = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: AppColors.inkSoft,
  );

  static const TextStyle bodyMuted = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: AppColors.muted,
  );

  static const TextStyle button = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 15.5,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.15,
    height: 1.2,
    color: AppColors.surface,
  );

  static const TextStyle label = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 14.5,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: AppColors.ink,
  );

  static const TextStyle meta = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 1.4,
    color: AppColors.muted,
  );

  static const TextStyle eyebrow = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.1,
    height: 1.25,
    color: AppColors.muted,
  );

  static const TextStyle mono = TextStyle(
    fontFamily: monoFamily,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 1.35,
    color: AppColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle monoSmall = TextStyle(
    fontFamily: monoFamily,
    fontSize: 11.5,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.45,
    height: 1.3,
    color: AppColors.muted,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle monoScore = TextStyle(
    fontFamily: monoFamily,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    height: 1.15,
    color: AppColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
