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
      RiskLevel.high => 'Guardia: May red flags ang text na ito',
      RiskLevel.medium => 'Guardia: May kahina-hinala sa text na ito',
      RiskLevel.low => 'Guardia: Paalala bago mag-click o magbayad',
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
          'Walang personal data sa card na ito · Checked offline gamit ang Guardia',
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
  });

  final String id;
  final String chipLabel;
  final String title;
  final String category;
  final String message;
  final String lessonTaglish;
  final String iconName;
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
        return 'Matte carbon & warm paper';
      case AppThemeId.manila:
        return 'Warm ivory & espresso ink';
      case AppThemeId.gabi:
        return 'Stealth pitch-black OLED';
      case AppThemeId.araw:
        return 'High-contrast pure black & white';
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
    this.nickname = '',
    this.quizBestStreak = 0,
    this.quizTotalAnswered = 0,
    this.quizTotalCorrect = 0,
    this.streakDays = 0,
    this.lastOpenDate = '',
    this.openDates = const [],
  });

  final bool bigTextMode;
  final AppThemeId themeId;
  final AppLanguage language;
  final bool onboardingCompleted;
  final bool hapticsEnabled;
  final bool scanAnimationEnabled;
  final bool showMascot;
  final String nickname;
  final int quizBestStreak;
  final int quizTotalAnswered;
  final int quizTotalCorrect;
  final int streakDays;
  final String lastOpenDate;
  final List<String> openDates;

  AppSettings copyWith({
    bool? bigTextMode,
    AppThemeId? themeId,
    AppLanguage? language,
    bool? onboardingCompleted,
    bool? hapticsEnabled,
    bool? scanAnimationEnabled,
    bool? showMascot,
    String? nickname,
    int? quizBestStreak,
    int? quizTotalAnswered,
    int? quizTotalCorrect,
    int? streakDays,
    String? lastOpenDate,
    List<String>? openDates,
  }) {
    return AppSettings(
      bigTextMode: bigTextMode ?? this.bigTextMode,
      themeId: themeId ?? this.themeId,
      language: language ?? this.language,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      scanAnimationEnabled: scanAnimationEnabled ?? this.scanAnimationEnabled,
      showMascot: showMascot ?? this.showMascot,
      nickname: nickname ?? this.nickname,
      quizBestStreak: quizBestStreak ?? this.quizBestStreak,
      quizTotalAnswered: quizTotalAnswered ?? this.quizTotalAnswered,
      quizTotalCorrect: quizTotalCorrect ?? this.quizTotalCorrect,
      streakDays: streakDays ?? this.streakDays,
      lastOpenDate: lastOpenDate ?? this.lastOpenDate,
      openDates: openDates ?? this.openDates,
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
        'nickname': nickname,
        'quizBestStreak': quizBestStreak,
        'quizTotalAnswered': quizTotalAnswered,
        'quizTotalCorrect': quizTotalCorrect,
        'streakDays': streakDays,
        'lastOpenDate': lastOpenDate,
        'openDates': openDates,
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
      nickname: (json['nickname'] as String?) ?? '',
      quizBestStreak: (json['quizBestStreak'] as num?)?.toInt() ?? 0,
      quizTotalAnswered: (json['quizTotalAnswered'] as num?)?.toInt() ?? 0,
      quizTotalCorrect: (json['quizTotalCorrect'] as num?)?.toInt() ?? 0,
      streakDays: (json['streakDays'] as num?)?.toInt() ?? 0,
      lastOpenDate: (json['lastOpenDate'] as String?) ?? '',
      openDates:
          (json['openDates'] as List?)?.whereType<String>().toList() ??
              const [],
    );
  }
}

/// Immutable normalized rectangle (`0.0..1.0` relative to source image dimensions)
/// used for annotated face bounding boxes (`faceBox`) and 1.55x analysis ROIs (`cropBox`).
@immutable
class NormalizedRectBox {
  const NormalizedRectBox({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => (right - left).clamp(0.0, 1.0);
  double get height => (bottom - top).clamp(0.0, 1.0);
  double get centerX => ((left + right) / 2).clamp(0.0, 1.0);
  double get centerY => ((top + bottom) / 2).clamp(0.0, 1.0);
  double get areaRatio => (width * height).clamp(0.0, 1.0);
  bool get isValid => width > 0.001 && height > 0.001;

  Map<String, dynamic> toJson() => {
        'left': left,
        'top': top,
        'right': right,
        'bottom': bottom,
      };

  factory NormalizedRectBox.fromJson(Map<String, dynamic> json) {
    return fromMap(json) ??
        const NormalizedRectBox(left: 0, top: 0, right: 0, bottom: 0);
  }

  static NormalizedRectBox? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final left = (raw['left'] as num?)?.toDouble();
    final top = (raw['top'] as num?)?.toDouble();
    final right = (raw['right'] as num?)?.toDouble();
    final bottom = (raw['bottom'] as num?)?.toDouble();
    if (left == null || top == null || right == null || bottom == null) {
      return null;
    }
    if (!left.isFinite || !top.isFinite || !right.isFinite || !bottom.isFinite) {
      return null;
    }
    final cl = left.clamp(0.0, 1.0);
    final ct = top.clamp(0.0, 1.0);
    final cr = right.clamp(0.0, 1.0);
    final cb = bottom.clamp(0.0, 1.0);
    if (cr <= cl || cb <= ct) return null;
    return NormalizedRectBox(left: cl, top: ct, right: cr, bottom: cb);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NormalizedRectBox &&
          other.left == left &&
          other.top == top &&
          other.right == right &&
          other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);
}

/// Persisted on-device history entry for a Video Call Guard live session or
/// one-shot Photo / Screenshot deepfake scan.
@immutable
class CallGuardHistoryEntry {
  const CallGuardHistoryEntry({
    required this.id,
    required this.source,
    required this.verdict,
    required this.syntheticPercent,
    required this.faceDeepfakePercent,
    required this.aiVideoPercent,
    required this.realPercent,
    required this.faceDetected,
    required this.framesAnalyzed,
    this.durationSeconds = 0,
    required this.latencyMs,
    required this.timestamp,
    this.faceBox,
    this.cropBox,
    this.imageWidth = 0,
    this.imageHeight = 0,
    this.regionLabel = '',
    this.captureScope = '',
    this.previewImagePath,
  });

  final String id;

  /// Either `'live_call'` or `'photo_scan'`.
  final String source;

  /// One of: `idle`, `no_face`, `natural`, `caution`, `deepfake_alert`.
  final String verdict;
  final int syntheticPercent;
  final int faceDeepfakePercent;
  final int aiVideoPercent;
  final int realPercent;
  final bool faceDetected;
  final int framesAnalyzed;
  final int durationSeconds;
  final int latencyMs;
  final DateTime timestamp;
  final NormalizedRectBox? faceBox;
  final NormalizedRectBox? cropBox;
  final int imageWidth;
  final int imageHeight;
  final String regionLabel;
  final String captureScope;
  final String? previewImagePath;

  bool get isLiveCall => source == 'live_call';
  bool get isPhotoScan => source == 'photo_scan';

  Map<String, dynamic> toJson() => {
        'id': id,
        'source': source,
        'verdict': verdict,
        'syntheticPercent': syntheticPercent,
        'faceDeepfakePercent': faceDeepfakePercent,
        'aiVideoPercent': aiVideoPercent,
        'realPercent': realPercent,
        'faceDetected': faceDetected,
        'framesAnalyzed': framesAnalyzed,
        'durationSeconds': durationSeconds,
        'latencyMs': latencyMs,
        'timestamp': timestamp.toIso8601String(),
        'faceBox': faceBox?.toJson(),
        'cropBox': cropBox?.toJson(),
        'imageWidth': imageWidth,
        'imageHeight': imageHeight,
        'regionLabel': regionLabel,
        'captureScope': captureScope,
        'previewImagePath': previewImagePath,
      };

  factory CallGuardHistoryEntry.fromJson(Map<String, dynamic> json) {
    final rawPreview = (json['previewImagePath'] as String?)?.trim();
    final rawSource = (json['source'] as String?)?.trim();
    final source =
        (rawSource == 'live_call' || rawSource == 'photo_scan')
            ? rawSource!
            : 'photo_scan';
    return CallGuardHistoryEntry(
      id: json['id'] as String? ?? '',
      source: source,
      verdict: json['verdict'] as String? ?? 'no_face',
      syntheticPercent: (json['syntheticPercent'] as num?)?.toInt() ?? 0,
      faceDeepfakePercent: (json['faceDeepfakePercent'] as num?)?.toInt() ?? 0,
      aiVideoPercent: (json['aiVideoPercent'] as num?)?.toInt() ?? 0,
      realPercent: (json['realPercent'] as num?)?.toInt() ?? 0,
      faceDetected: json['faceDetected'] == true,
      framesAnalyzed: (json['framesAnalyzed'] as num?)?.toInt() ?? 0,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      latencyMs: (json['latencyMs'] as num?)?.toInt() ?? 0,
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
      faceBox: NormalizedRectBox.fromMap(json['faceBox']),
      cropBox: NormalizedRectBox.fromMap(json['cropBox']),
      imageWidth: (json['imageWidth'] as num?)?.toInt() ?? 0,
      imageHeight: (json['imageHeight'] as num?)?.toInt() ?? 0,
      regionLabel: (json['regionLabel'] as String? ?? '').trim(),
      captureScope: (json['captureScope'] as String? ?? '').trim(),
      previewImagePath:
          (rawPreview == null || rawPreview.isEmpty) ? null : rawPreview,
    );
  }
}
