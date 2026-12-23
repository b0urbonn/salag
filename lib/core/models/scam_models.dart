import 'package:flutter/foundation.dart';

enum RiskLevel {
  low,
  medium,
  high;

  String get labelTaglish {
    switch (this) {
      case RiskLevel.high:
        return 'Mataas ang red flags';
      case RiskLevel.medium:
        return 'May kahina-hinala';
      case RiskLevel.low:
        return 'Walang obvious na red flag';
    }
  }

  String get shortLabel {
    switch (this) {
      case RiskLevel.high:
        return 'MATAAS';
      case RiskLevel.medium:
        return 'KAHINA-HINALA';
      case RiskLevel.low:
        return 'MABABA';
    }
  }

  String get secondOpinionSummary {
    switch (this) {
      case RiskLevel.high:
        return 'Maraming senyales ng scam ang nakita. Huwag mag-click ng link, huwag magbigay ng OTP, at huwag magpadala ng pera.';
      case RiskLevel.medium:
        return 'May mga senyales na madalas gamitin sa scam. I-verify muna sa opisyal na app o tawagan ang kausap bago kumilos.';
      case RiskLevel.low:
        return 'Walang nakitang obvious na red flag sa mga rules natin ngayon, pero second opinion lang ito at hindi 100% garantiya. Mag-ingat pa rin.';
    }
  }

  static RiskLevel fromScore(int score) {
    if (score >= 50) return RiskLevel.high;
    if (score >= 20) return RiskLevel.medium;
    return RiskLevel.low;
  }

  static RiskLevel fromName(String? value) {
    return RiskLevel.values.firstWhere(
      (level) => level.name == value,
      orElse: () => RiskLevel.low,
    );
  }
}

@immutable
class TriggeredFlag {
  const TriggeredFlag({
    required this.ruleId,
    required this.title,
    required this.explanation,
    required this.weight,
    required this.iconName,
    required this.safeCardLabel,
    this.matchedSnippet,
  });

  final String ruleId;
  final String title;
  final String explanation;
  final int weight;
  final String iconName;

  /// Sanitized static label safe to render on the shared Warning Card PNG.
  /// Must never include raw user-pasted text or personal information.
  final String safeCardLabel;

  /// Local-only excerpt shown on the Result screen so the user sees what tripped.
  /// Never included on exported Warning Card images.
  final String? matchedSnippet;

  Map<String, dynamic> toJson() => {
        'ruleId': ruleId,
        'title': title,
        'explanation': explanation,
        'weight': weight,
        'iconName': iconName,
        'safeCardLabel': safeCardLabel,
        'matchedSnippet': matchedSnippet,
      };

  factory TriggeredFlag.fromJson(Map<String, dynamic> json) {
    return TriggeredFlag(
      ruleId: json['ruleId'] as String? ?? 'unknown',
      title: json['title'] as String? ?? '',
      explanation: json['explanation'] as String? ?? '',
      weight: (json['weight'] as num?)?.toInt() ?? 0,
      iconName: json['iconName'] as String? ?? 'alert-triangle',
      safeCardLabel: json['safeCardLabel'] as String? ??
          (json['title'] as String? ?? 'May kahina-hinalang senyales'),
      matchedSnippet: json['matchedSnippet'] as String?,
    );
  }
}

@immutable
class AnalysisResult {
  const AnalysisResult({
    required this.id,
    required this.originalText,
    required this.senderImpersonationConfirmed,
    required this.score,
    required this.rawScore,
    required this.riskLevel,
    required this.flags,
    required this.actionSteps,
    required this.detectedUrls,
    required this.rulesVersion,
    required this.analyzedAt,
    required this.source,
    this.detectedBrand,
  });

  final String id;
  final String originalText;
  final bool senderImpersonationConfirmed;

  /// Normalized score from 0 to 100 for the segmented risk gauge.
  final int score;

  /// Unclamped sum of triggered rule weights.
  final int rawScore;

  final RiskLevel riskLevel;
  final List<TriggeredFlag> flags;
  final List<String> actionSteps;
  final List<String> detectedUrls;
  final String? detectedBrand;
  final String rulesVersion;
  final DateTime analyzedAt;
  final String source;

  String get previewSnippet {
    final compact = originalText.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (compact.length <= 120) return compact;
    return '${compact.substring(0, 117)}...';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'originalText': originalText,
        'senderImpersonationConfirmed': senderImpersonationConfirmed,
        'score': score,
        'rawScore': rawScore,
        'riskLevel': riskLevel.name,
        'flags': flags.map((f) => f.toJson()).toList(),
        'actionSteps': actionSteps,
        'detectedUrls': detectedUrls,
        'detectedBrand': detectedBrand,
        'rulesVersion': rulesVersion,
        'analyzedAt': analyzedAt.toIso8601String(),
        'source': source,
      };

  factory AnalysisResult.fromJson(Map<String, dynamic> json) {
    final rawFlags = (json['flags'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(TriggeredFlag.fromJson)
        .toList();
    return AnalysisResult(
      id: json['id'] as String? ?? '',
      originalText: json['originalText'] as String? ?? '',
      senderImpersonationConfirmed:
          json['senderImpersonationConfirmed'] as bool? ?? false,
      score: (json['score'] as num?)?.toInt() ?? 0,
      rawScore: (json['rawScore'] as num?)?.toInt() ?? 0,
      riskLevel: RiskLevel.fromName(json['riskLevel'] as String?),
      flags: rawFlags,
      actionSteps: (json['actionSteps'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      detectedUrls: (json['detectedUrls'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      detectedBrand: json['detectedBrand'] as String?,
      rulesVersion: json['rulesVersion'] as String? ?? '1.0.0',
      analyzedAt: DateTime.tryParse(json['analyzedAt'] as String? ?? '') ??
          DateTime.now(),
      source: json['source'] as String? ?? 'paste',
    );
  }
}

/// Strictly sanitized payload for generating the shareable Family GC Warning Card.
/// By design, this class cannot hold raw pasted text, matched snippets, phone numbers,
/// or any personal data from the checked message.
@immutable
class WarningCardPayload {
  const WarningCardPayload({
    required this.riskLevel,
    required this.score,
    required this.headline,
    required this.riskBadgeLabel,
    required this.redFlagBullets,
    required this.primaryWarning,
    required this.secondaryAction,
    required this.footerNotice,
  });

  final RiskLevel riskLevel;
  final int score;
  final String headline;
  final String riskBadgeLabel;
  final List<String> redFlagBullets;
  final String primaryWarning;
  final String secondaryAction;
  final String footerNotice;

  factory WarningCardPayload.fromResult(AnalysisResult result) {
    final topLabels = result.flags
        .take(4)
        .map((f) => f.safeCardLabel.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final hasOtp = result.flags.any((f) => f.ruleId == 'otp_request');
    final hasLink = result.flags.any(
      (f) =>
          f.ruleId == 'fake_domain' ||
          f.ruleId == 'shortened_link' ||
          f.ruleId == 'parcel_fee_link' ||
          f.ruleId == 'financial_link_context',
    );
    final hasFamily = result.flags.any((f) => f.ruleId == 'new_number_money');

    String primaryWarning;
    if (hasOtp) {
      primaryWarning =
          'Huwag ibigay ang OTP, PIN, o password. Huwag i-click ang link.';
    } else if (hasFamily) {
      primaryWarning =
          'Huwag magpadala ng pera. Tawagan muna ang kamag-anak sa lumang number.';
    } else if (hasLink) {
      primaryWarning = 'Huwag i-click ang link. Buksan mismo ang official app.';
    } else if (result.riskLevel == RiskLevel.low) {
      primaryWarning =
          'Mag-ingat pa rin. I-verify muna sa opisyal na channel bago kumilos.';
    } else {
      primaryWarning =
          'Huwag mag-click ng link at huwag magpadala ng pera nang walang beripikasyon.';
    }

    final headline = switch (result.riskLevel) {
      RiskLevel.high => 'Hinto Muna: May red flags ang text na ito',
      RiskLevel.medium => 'Hinto Muna: May kahina-hinala sa text na ito',
      RiskLevel.low => 'Hinto Muna: Paalala bago mag-click o magbayad',
    };

    final bullets = topLabels.isNotEmpty
        ? topLabels
        : const [
            'Walang obvious na red flag sa offline rules',
            'Second opinion lang ito — mag-ingat pa rin sa links at bayad',
          ];

    return WarningCardPayload(
      riskLevel: result.riskLevel,
      score: result.score,
      headline: headline,
      riskBadgeLabel: result.riskLevel.labelTaglish,
      redFlagBullets: bullets,
      primaryWarning: primaryWarning,
      secondaryAction:
          'I-verify muna sa opisyal na app o hotline bago mag-reply o magbayad.',
      footerNotice:
          'Walang personal data sa card na ito · Checked offline gamit ang Hinto Muna',
    );
  }
}

@immutable
class SampleScamItem {
  const SampleScamItem({
    required this.id,
    required this.chipLabel,
    required this.title,
    required this.category,
    required this.message,
    required this.lessonTaglish,
    required this.iconName,
    this.isQuickChip = false,
  });

  final String id;
  final String chipLabel;
  final String title;
  final String category;
  final String message;
  final String lessonTaglish;
  final String iconName;
  final bool isQuickChip;
}

@immutable
class OfficialHotline {
  const OfficialHotline({
    required this.id,
    required this.agency,
    required this.role,
    required this.contactDisplay,
    this.dialNumber,
    this.officialWebsite,
  });

  final String id;
  final String agency;
  final String role;
  final String contactDisplay;
  final String? dialNumber;
  final String? officialWebsite;
}

enum AppLanguage {
  english,
  taglish;

  String get label {
    switch (this) {
      case AppLanguage.english:
        return 'English';
      case AppLanguage.taglish:
        return 'Taglish';
    }
  }

  static AppLanguage fromName(String? value) {
    return AppLanguage.values.firstWhere(
      (l) => l.name == value,
      orElse: () => AppLanguage.english,
    );
  }
}

enum AppThemeId {
  sage,
  manila,
  gabi,
  araw;

  String get title {
    switch (this) {
      case AppThemeId.sage:
        return 'Light';
      case AppThemeId.manila:
        return 'Warm';
      case AppThemeId.gabi:
        return 'Dark';
      case AppThemeId.araw:
        return 'Contrast';
    }
  }

  String get subtitleTaglish {
    switch (this) {
      case AppThemeId.sage:
        return 'Clean sage & safety teal';
      case AppThemeId.manila:
        return 'Warm paper & terracotta';
      case AppThemeId.gabi:
        return 'Sleek midnight dark mode';
      case AppThemeId.araw:
        return 'Extra crisp for seniors';
    }
  }

  static AppThemeId fromName(String? value) {
    return AppThemeId.values.firstWhere(
      (id) => id.name == value,
      orElse: () => AppThemeId.sage,
    );
  }
}

@immutable
class AppSettings {
  const AppSettings({
    this.bigTextMode = false,
    this.themeId = AppThemeId.sage,
    this.language = AppLanguage.english,
    this.onboardingCompleted = false,
    this.hapticsEnabled = true,
    this.scanAnimationEnabled = true,
    this.showMascot = true,
    this.quizBestStreak = 0,
    this.quizTotalAnswered = 0,
    this.quizTotalCorrect = 0,
  });

  final bool bigTextMode;
  final AppThemeId themeId;
  final AppLanguage language;
  final bool onboardingCompleted;
  final bool hapticsEnabled;
  final bool scanAnimationEnabled;
  final bool showMascot;
  final int quizBestStreak;
  final int quizTotalAnswered;
  final int quizTotalCorrect;

  AppSettings copyWith({
    bool? bigTextMode,
    AppThemeId? themeId,
    AppLanguage? language,
    bool? onboardingCompleted,
    bool? hapticsEnabled,
    bool? scanAnimationEnabled,
    bool? showMascot,
    int? quizBestStreak,
    int? quizTotalAnswered,
    int? quizTotalCorrect,
  }) {
    return AppSettings(
      bigTextMode: bigTextMode ?? this.bigTextMode,
      themeId: themeId ?? this.themeId,
      language: language ?? this.language,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      scanAnimationEnabled: scanAnimationEnabled ?? this.scanAnimationEnabled,
      showMascot: showMascot ?? this.showMascot,
      quizBestStreak: quizBestStreak ?? this.quizBestStreak,
      quizTotalAnswered: quizTotalAnswered ?? this.quizTotalAnswered,
      quizTotalCorrect: quizTotalCorrect ?? this.quizTotalCorrect,
    );
  }

  Map<String, dynamic> toJson() => {
        'bigTextMode': bigTextMode,
        'themeId': themeId.name,
        'language': language.name,
        'onboardingCompleted': onboardingCompleted,
        'hapticsEnabled': hapticsEnabled,
        'scanAnimationEnabled': scanAnimationEnabled,
        'showMascot': showMascot,
        'quizBestStreak': quizBestStreak,
        'quizTotalAnswered': quizTotalAnswered,
        'quizTotalCorrect': quizTotalCorrect,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      bigTextMode: json['bigTextMode'] as bool? ?? false,
      themeId: AppThemeId.fromName(json['themeId'] as String?),
      language: AppLanguage.fromName(json['language'] as String?),
      onboardingCompleted: json['onboardingCompleted'] as bool? ?? false,
      hapticsEnabled: json['hapticsEnabled'] as bool? ?? true,
      scanAnimationEnabled: json['scanAnimationEnabled'] as bool? ?? true,
      showMascot: json['showMascot'] as bool? ?? true,
      quizBestStreak: (json['quizBestStreak'] as num?)?.toInt() ?? 0,
      quizTotalAnswered: (json['quizTotalAnswered'] as num?)?.toInt() ?? 0,
      quizTotalCorrect: (json['quizTotalCorrect'] as num?)?.toInt() ?? 0,
    );
  }
}
