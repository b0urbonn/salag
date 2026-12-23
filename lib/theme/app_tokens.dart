import 'package:flutter/widgets.dart';

import '../core/models/scam_models.dart';

/// Core color tokens for Hinto Muna.
/// Cool Sage tinted canvas, Deep Safety Teal brand hue, and near-black dominant CTA.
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

  static RiskPalette of(RiskLevel level) {
    return switch (level) {
      RiskLevel.high => const RiskPalette(
          accent: AppColors.riskHigh,
          tint: AppColors.riskHighTint,
          border: AppColors.riskHighBorder,
          iconName: 'shield-ban',
          eyebrowTaglish: 'MATAAS ANG PANGANIB',
        ),
      RiskLevel.medium => const RiskPalette(
          accent: AppColors.riskMedium,
          tint: AppColors.riskMediumTint,
          border: AppColors.riskMediumBorder,
          iconName: 'shield-alert',
          eyebrowTaglish: 'MAG-INGAT',
        ),
      RiskLevel.low => const RiskPalette(
          accent: AppColors.riskLow,
          tint: AppColors.riskLowTint,
          border: AppColors.riskLowBorder,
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
  static const Duration nav = Duration(milliseconds: 200);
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
