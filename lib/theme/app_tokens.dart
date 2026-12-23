// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/models/scam_models.dart';

/// Core default color tokens (Clean Light Sage default).
abstract final class AppColors {
  static const Color canvas = Color(0xFFF4F6F5);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color tint = Color(0xFFECEFED);
  static const Color tintStrong = Color(0xFFE0E6E3);
  static const Color line = Color(0xFFE6EBE8);
  static const Color lineStrong = Color(0xFFCFD8D3);

  static const Color ink = Color(0xFF111614);
  static const Color inkSoft = Color(0xFF2D3833);
  static const Color muted = Color(0xFF5F6C65);

  static const Color brand = Color(0xFF0C7762);
  static const Color brandDark = Color(0xFF085B4B);
  static const Color brandTint = Color(0xFFE4F4F0);
  static const Color brandBorder = Color(0xFFC1E4DB);

  static const Color disabledFill = Color(0xFFE2E6E4);
  static const Color disabledInk = Color(0xFF8C9791);

  static const Color riskHigh = Color(0xFFD12F2F);
  static const Color riskHighTint = Color(0xFFFEEEEE);
  static const Color riskHighBorder = Color(0xFFF7C9C9);

  static const Color riskMedium = Color(0xFFB45B09);
  static const Color riskMediumTint = Color(0xFFFEF5E6);
  static const Color riskMediumBorder = Color(0xFFF6DBAE);

  static const Color riskLow = Color(0xFF0C7762);
  static const Color riskLowTint = Color(0xFFE4F4F0);
  static const Color riskLowBorder = Color(0xFFC1E4DB);
}

/// Live 4-theme palette (Light, Warm, Dark, High-Contrast).
/// Uses clean borderless elevation (canvas vs surface contrast) on normal themes
/// and stronger structural hairlines on High Contrast.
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

  List<BoxShadow> get cardShadows => isDark
      ? const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ]
      : AppShadows.card;

  List<BoxShadow> get floatingShadows => isDark
      ? const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ]
      : AppShadows.floating;

  /// 1. Light (Clean Alabaster Sage + Deep Safety Teal — borderless whisper cards)
  static const AppPalette sage = AppPalette(
    id: AppThemeId.sage,
    isDark: false,
    canvas: Color(0xFFF4F6F5),
    surface: Color(0xFFFFFFFF),
    tint: Color(0xFFECEFED),
    tintStrong: Color(0xFFE0E6E3),
    line: Color(0xFFE6EBE8),
    lineStrong: Color(0xFFCFD8D3),
    ink: Color(0xFF111614),
    inkSoft: Color(0xFF2D3833),
    muted: Color(0xFF5F6C65),
    brand: Color(0xFF0C7762),
    brandDark: Color(0xFF085B4B),
    brandLight: Color(0xFF209E85),
    brandTint: Color(0xFFE4F4F0),
    brandBorder: Color(0xFFC1E4DB),
    ctaFill: Color(0xFF111614),
    ctaInk: Color(0xFFFFFFFF),
    disabledFill: Color(0xFFE2E6E4),
    disabledInk: Color(0xFF8C9791),
    riskHigh: Color(0xFFD12F2F),
    riskHighTint: Color(0xFFFEEEEE),
    riskHighBorder: Color(0xFFF7C9C9),
    riskMedium: Color(0xFFB45B09),
    riskMediumTint: Color(0xFFFEF5E6),
    riskMediumBorder: Color(0xFFF6DBAE),
    riskLow: Color(0xFF0C7762),
    riskLowTint: Color(0xFFE4F4F0),
    riskLowBorder: Color(0xFFC1E4DB),
    cardBorderWidth: 1.0,
    showDefaultCardBorder: false,
  );

  /// 2. Warm (Editorial Cream Paper + Terracotta)
  static const AppPalette manila = AppPalette(
    id: AppThemeId.manila,
    isDark: false,
    canvas: Color(0xFFFAF7F2),
    surface: Color(0xFFFFFFFF),
    tint: Color(0xFFF2ECE3),
    tintStrong: Color(0xFFE7DFD3),
    line: Color(0xFFEBE4D9),
    lineStrong: Color(0xFFD8CEBF),
    ink: Color(0xFF181411),
    inkSoft: Color(0xFF39312B),
    muted: Color(0xFF6E6359),
    brand: Color(0xFFCA5329),
    brandDark: Color(0xFFA03D1B),
    brandLight: Color(0xFFE4774F),
    brandTint: Color(0xFFFDF0E9),
    brandBorder: Color(0xFFF6D0BF),
    ctaFill: Color(0xFF181411),
    ctaInk: Color(0xFFFFFFFF),
    disabledFill: Color(0xFFE7DFD4),
    disabledInk: Color(0xFF8F8378),
    riskHigh: Color(0xFFC82A2A),
    riskHighTint: Color(0xFFFEEEEE),
    riskHighBorder: Color(0xFFF6C6C6),
    riskMedium: Color(0xFFAC5E00),
    riskMediumTint: Color(0xFFFEF5E4),
    riskMediumBorder: Color(0xFFF4DAA2),
    riskLow: Color(0xFF167C54),
    riskLowTint: Color(0xFFE6F6EE),
    riskLowBorder: Color(0xFFBBE5D0),
    cardBorderWidth: 1.0,
    showDefaultCardBorder: false,
  );

  /// 3. Dark (Obsidian Pine OLED Dark + Crisp Emerald-Teal)
  static const AppPalette gabi = AppPalette(
    id: AppThemeId.gabi,
    isDark: true,
    canvas: Color(0xFF0B0F0E),
    surface: Color(0xFF141B19),
    tint: Color(0xFF1C2623),
    tintStrong: Color(0xFF25322E),
    line: Color(0xFF23302C),
    lineStrong: Color(0xFF33453F),
    ink: Color(0xFFF3F6F5),
    inkSoft: Color(0xFFD2DDD8),
    muted: Color(0xFF8FA29A),
    brand: Color(0xFF2CC89E),
    brandDark: Color(0xFF63E3C0),
    brandLight: Color(0xFF7BEBD0),
    brandTint: Color(0xFF132E27),
    brandBorder: Color(0xFF215245),
    ctaFill: Color(0xFFF3F6F5),
    ctaInk: Color(0xFF0B0F0E),
    disabledFill: Color(0xFF1F2A27),
    disabledInk: Color(0xFF657770),
    riskHigh: Color(0xFFF87171),
    riskHighTint: Color(0xFF2F1719),
    riskHighBorder: Color(0xFF65292E),
    riskMedium: Color(0xFFFBBF24),
    riskMediumTint: Color(0xFF2E2312),
    riskMediumBorder: Color(0xFF634A1C),
    riskLow: Color(0xFF34D399),
    riskLowTint: Color(0xFF112C24),
    riskLowBorder: Color(0xFF215445),
    cardBorderWidth: 1.0,
    showDefaultCardBorder: true,
  );

  /// 4. High Contrast (Daylight Senior Accessibility — crisp dark borders)
  static const AppPalette araw = AppPalette(
    id: AppThemeId.araw,
    isDark: false,
    canvas: Color(0xFFF7F9F8),
    surface: Color(0xFFFFFFFF),
    tint: Color(0xFFE7EFEA),
    tintStrong: Color(0xFFD3DFD8),
    line: Color(0xFF8FA398),
    lineStrong: Color(0xFF3D5046),
    ink: Color(0xFF000000),
    inkSoft: Color(0xFF121815),
    muted: Color(0xFF314038),
    brand: Color(0xFF055645),
    brandDark: Color(0xFF033C30),
    brandLight: Color(0xFF0E8068),
    brandTint: Color(0xFFD6F0EA),
    brandBorder: Color(0xFF5FAD9C),
    ctaFill: Color(0xFF000000),
    ctaInk: Color(0xFFFFFFFF),
    disabledFill: Color(0xFFD4DCD7),
    disabledInk: Color(0xFF4B5851),
    riskHigh: Color(0xFFA81515),
    riskHighTint: Color(0xFFFEE5E5),
    riskHighBorder: Color(0xFFDE7878),
    riskMedium: Color(0xFF8B4300),
    riskMediumTint: Color(0xFFFEF0D6),
    riskMediumBorder: Color(0xFFD8984C),
    riskLow: Color(0xFF055645),
    riskLowTint: Color(0xFFD6F0EA),
    riskLowBorder: Color(0xFF5FAD9C),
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
      color: Color(0x09111614),
      blurRadius: 14,
      offset: Offset(0, 3),
    ),
    BoxShadow(
      color: Color(0x05111614),
      blurRadius: 2,
      offset: Offset(0, 1),
    ),
  ];

  static const List<BoxShadow> floating = [
    BoxShadow(
      color: Color(0x16111614),
      blurRadius: 24,
      offset: Offset(0, 8),
    ),
    BoxShadow(
      color: Color(0x08111614),
      blurRadius: 6,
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
    letterSpacing: -0.9,
    height: 1.06,
    color: AppColors.ink,
  );

  static const TextStyle h1 = TextStyle(
    fontFamily: displayFamily,
    fontSize: 26,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.65,
    height: 1.12,
    color: AppColors.ink,
  );

  static const TextStyle h2 = TextStyle(
    fontFamily: displayFamily,
    fontSize: 19,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.45,
    height: 1.22,
    color: AppColors.ink,
  );

  static const TextStyle title = TextStyle(
    fontFamily: displayFamily,
    fontSize: 16.5,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.35,
    height: 1.28,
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
    letterSpacing: -0.1,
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
    letterSpacing: 1.0,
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
    letterSpacing: 0.5,
    height: 1.3,
    color: AppColors.muted,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle monoScore = TextStyle(
    fontFamily: monoFamily,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    height: 1.15,
    color: AppColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
