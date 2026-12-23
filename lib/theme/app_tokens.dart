// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/models/scam_models.dart';

/// Core default color tokens for Hinto Muna (Sage Guard default).
abstract final class AppColors {
  static const Color canvas = Color(0xFFF3F5F3);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color tint = Color(0xFFEBF0ED);
  static const Color tintStrong = Color(0xFFDFE7E2);
  static const Color line = Color(0xFFE3E8E3);
  static const Color lineStrong = Color(0xFFCBD4CE);

  static const Color ink = Color(0xFF101613);
  static const Color inkSoft = Color(0xFF2B3530);
  static const Color muted = Color(0xFF55615A);

  static const Color brand = Color(0xFF0B6E5C);
  static const Color brandDark = Color(0xFF085446);
  static const Color brandTint = Color(0xFFE2F3EF);
  static const Color brandBorder = Color(0xFFBBE2D9);

  // Solid disabled state (never opacity-faded).
  static const Color disabledFill = Color(0xFFDCE2DE);
  static const Color disabledInk = Color(0xFF7E8A83);

  // Semantic risk colors (used strictly on risk banners, badges, and gauges).
  static const Color riskHigh = Color(0xFFC62828);
  static const Color riskHighTint = Color(0xFFFDECEC);
  static const Color riskHighBorder = Color(0xFFF6C5C5);

  static const Color riskMedium = Color(0xFFA15206);
  static const Color riskMediumTint = Color(0xFFFEF4E4);
  static const Color riskMediumBorder = Color(0xFFF5D8A8);

  static const Color riskLow = Color(0xFF0B6E5C);
  static const Color riskLowTint = Color(0xFFE2F3EF);
  static const Color riskLowBorder = Color(0xFFBBE2D9);
}

/// Live theme palette supporting 4 handcrafted Philippine-inspired editorial themes.
/// Smoothly lerps via Flutter's [ThemeExtension] when switching themes live.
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

  List<BoxShadow> get cardShadows => isDark
      ? const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ]
      : AppShadows.card;

  List<BoxShadow> get floatingShadows => isDark
      ? const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 28,
            offset: Offset(0, 10),
          ),
        ]
      : AppShadows.floating;

  /// 1. Sage Guard — Cool Sage canvas + Deep Safety Teal.
  static const AppPalette sage = AppPalette(
    id: AppThemeId.sage,
    isDark: false,
    canvas: Color(0xFFF3F5F3),
    surface: Color(0xFFFFFFFF),
    tint: Color(0xFFEBF0ED),
    tintStrong: Color(0xFFDFE7E2),
    line: Color(0xFFE3E8E3),
    lineStrong: Color(0xFFCBD4CE),
    ink: Color(0xFF101613),
    inkSoft: Color(0xFF2B3530),
    muted: Color(0xFF55615A),
    brand: Color(0xFF0B6E5C),
    brandDark: Color(0xFF085446),
    brandLight: Color(0xFF1C967F),
    brandTint: Color(0xFFE2F3EF),
    brandBorder: Color(0xFFBBE2D9),
    ctaFill: Color(0xFF101613),
    ctaInk: Color(0xFFFFFFFF),
    disabledFill: Color(0xFFDCE2DE),
    disabledInk: Color(0xFF7E8A83),
    riskHigh: Color(0xFFC62828),
    riskHighTint: Color(0xFFFDECEC),
    riskHighBorder: Color(0xFFF6C5C5),
    riskMedium: Color(0xFFA15206),
    riskMediumTint: Color(0xFFFEF4E4),
    riskMediumBorder: Color(0xFFF5D8A8),
    riskLow: Color(0xFF0B6E5C),
    riskLowTint: Color(0xFFE2F3EF),
    riskLowBorder: Color(0xFFBBE2D9),
    cardBorderWidth: 1.0,
  );

  /// 2. Manila Paper — Warm editorial cream canvas + Narra Terracotta hue.
  static const AppPalette manila = AppPalette(
    id: AppThemeId.manila,
    isDark: false,
    canvas: Color(0xFFFBF8F2),
    surface: Color(0xFFFFFFFF),
    tint: Color(0xFFF3EDE3),
    tintStrong: Color(0xFFE9E0D1),
    line: Color(0xFFE8E1D5),
    lineStrong: Color(0xFFD6CBB9),
    ink: Color(0xFF171310),
    inkSoft: Color(0xFF362E28),
    muted: Color(0xFF6A5F55),
    brand: Color(0xFFC85228),
    brandDark: Color(0xFF9F3D1A),
    brandLight: Color(0xFFE5754C),
    brandTint: Color(0xFFFEEFE8),
    brandBorder: Color(0xFFF7CEBC),
    ctaFill: Color(0xFF171310),
    ctaInk: Color(0xFFFFFFFF),
    disabledFill: Color(0xFFE6DED2),
    disabledInk: Color(0xFF8C8175),
    riskHigh: Color(0xFFC22727),
    riskHighTint: Color(0xFFFDECEC),
    riskHighBorder: Color(0xFFF5C4C4),
    riskMedium: Color(0xFFA65B00),
    riskMediumTint: Color(0xFFFEF5E2),
    riskMediumBorder: Color(0xFFF4D9A0),
    riskLow: Color(0xFF177A52),
    riskLowTint: Color(0xFFE5F6EE),
    riskLowBorder: Color(0xFFB8E4CE),
    cardBorderWidth: 1.0,
  );

  /// 3. Gabi Watch — Calibrated Midnight Pine OLED dark mode + Luminous Mint-Teal.
  static const AppPalette gabi = AppPalette(
    id: AppThemeId.gabi,
    isDark: true,
    canvas: Color(0xFF0D1412),
    surface: Color(0xFF151F1C),
    tint: Color(0xFF1C2925),
    tintStrong: Color(0xFF243530),
    line: Color(0xFF263631),
    lineStrong: Color(0xFF354A43),
    ink: Color(0xFFF1F5F3),
    inkSoft: Color(0xFFD2DDD8),
    muted: Color(0xFF96ABA2),
    brand: Color(0xFF2EC49A),
    brandDark: Color(0xFF5EE0BA),
    brandLight: Color(0xFF7BEBD0),
    brandTint: Color(0xFF13332A),
    brandBorder: Color(0xFF235748),
    ctaFill: Color(0xFFF1F5F3),
    ctaInk: Color(0xFF0D1412),
    disabledFill: Color(0xFF212E2A),
    disabledInk: Color(0xFF677A72),
    riskHigh: Color(0xFFF87171),
    riskHighTint: Color(0xFF311719),
    riskHighBorder: Color(0xFF6B2A2E),
    riskMedium: Color(0xFFFBBF24),
    riskMediumTint: Color(0xFF312512),
    riskMediumBorder: Color(0xFF694E1E),
    riskLow: Color(0xFF34D399),
    riskLowTint: Color(0xFF123027),
    riskLowBorder: Color(0xFF235A49),
    cardBorderWidth: 1.0,
  );

  /// 4. Araw Contrast — Ultra-high-contrast senior daylight mode with bolder hairlines.
  static const AppPalette araw = AppPalette(
    id: AppThemeId.araw,
    isDark: false,
    canvas: Color(0xFFF8FAF8),
    surface: Color(0xFFFFFFFF),
    tint: Color(0xFFE6EEE9),
    tintStrong: Color(0xFFD2DFD7),
    line: Color(0xFF9FB2A7),
    lineStrong: Color(0xFF475B51),
    ink: Color(0xFF000000),
    inkSoft: Color(0xFF141B17),
    muted: Color(0xFF33423A),
    brand: Color(0xFF055444),
    brandDark: Color(0xFF033B30),
    brandLight: Color(0xFF0D7D66),
    brandTint: Color(0xFFD5EFE9),
    brandBorder: Color(0xFF67B3A2),
    ctaFill: Color(0xFF000000),
    ctaInk: Color(0xFFFFFFFF),
    disabledFill: Color(0xFFD3DBD6),
    disabledInk: Color(0xFF4E5B54),
    riskHigh: Color(0xFFA61414),
    riskHighTint: Color(0xFFFDE4E4),
    riskHighBorder: Color(0xFFE07A7A),
    riskMedium: Color(0xFF8A4200),
    riskMediumTint: Color(0xFFFEF0D5),
    riskMediumBorder: Color(0xFFD99A4E),
    riskLow: Color(0xFF055444),
    riskLowTint: Color(0xFFD5EFE9),
    riskLowBorder: Color(0xFF67B3A2),
    cardBorderWidth: 1.5,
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

  static RiskPalette of(RiskLevel level, [AppPalette palette = AppPalette.sage]) {
    return switch (level) {
      RiskLevel.high => RiskPalette(
          accent: palette.riskHigh,
          tint: palette.riskHighTint,
          border: palette.riskHighBorder,
          iconName: 'shield-ban',
          eyebrowTaglish: 'MATAAS ANG PANGANIB',
        ),
      RiskLevel.medium => RiskPalette(
          accent: palette.riskMedium,
          tint: palette.riskMediumTint,
          border: palette.riskMediumBorder,
          iconName: 'shield-alert',
          eyebrowTaglish: 'MAG-INGAT',
        ),
      RiskLevel.low => RiskPalette(
          accent: palette.riskLow,
          tint: palette.riskLowTint,
          border: palette.riskLowBorder,
          iconName: 'shield-check',
          eyebrowTaglish: 'MABABA ANG SENYALES',
        ),
    };
  }
}

/// Strict radius scale: 12, 16, 20, 24, 999.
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
      color: Color(0x0A101613),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
  ];

  static const List<BoxShadow> floating = [
    BoxShadow(
      color: Color(0x1C101613),
      blurRadius: 24,
      offset: Offset(0, 8),
    ),
    BoxShadow(
      color: Color(0x0A101613),
      blurRadius: 6,
      offset: Offset(0, 2),
    ),
  ];
}

abstract final class AppDurations {
  static const Duration press = Duration(milliseconds: 120);
  static const Duration selection = Duration(milliseconds: 180);
  static const Duration nav = Duration(milliseconds: 220);
  static const Duration pageTransition = Duration(milliseconds: 280);
  static const Duration reveal = Duration(milliseconds: 500);
  static const Duration stagger = Duration(milliseconds: 70);
  static const Duration countUp = Duration(milliseconds: 600);
}

/// Bundled offline typography tokens (InterTight, Inter, JetBrainsMono).
abstract final class AppTypography {
  static const String displayFamily = 'InterTight';
  static const String bodyFamily = 'Inter';
  static const String monoFamily = 'JetBrainsMono';

  static const TextStyle display = TextStyle(
    fontFamily: displayFamily,
    fontSize: 34,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.8,
    height: 1.08,
    color: AppColors.ink,
  );

  static const TextStyle h1 = TextStyle(
    fontFamily: displayFamily,
    fontSize: 26,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
    height: 1.15,
    color: AppColors.ink,
  );

  static const TextStyle h2 = TextStyle(
    fontFamily: displayFamily,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.45,
    height: 1.24,
    color: AppColors.ink,
  );

  static const TextStyle title = TextStyle(
    fontFamily: displayFamily,
    fontSize: 17,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    height: 1.3,
    color: AppColors.ink,
  );

  static const TextStyle body = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.55,
    color: AppColors.ink,
  );

  static const TextStyle bodySoft = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 15.5,
    fontWeight: FontWeight.w400,
    height: 1.55,
    color: AppColors.inkSoft,
  );

  static const TextStyle bodyMuted = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 15.5,
    fontWeight: FontWeight.w400,
    height: 1.55,
    color: AppColors.muted,
  );

  static const TextStyle button = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    height: 1.25,
    color: AppColors.surface,
  );

  static const TextStyle label = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 14.5,
    fontWeight: FontWeight.w600,
    height: 1.35,
    color: AppColors.ink,
  );

  static const TextStyle meta = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 13.5,
    fontWeight: FontWeight.w500,
    height: 1.45,
    color: AppColors.muted,
  );

  static const TextStyle eyebrow = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 11,
    fontWeight: FontWeight.w600,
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
    letterSpacing: 0.6,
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
