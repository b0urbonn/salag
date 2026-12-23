import 'package:flutter/services.dart';

import '../models/scam_models.dart';

/// Offline rule-based PH scam text analyzer.
/// Contract locked by coordinator; full implementation owned by rules-engine worker.
class ScamAnalyzer {
  ScamAnalyzer._({required this.rulesVersion});

  final String rulesVersion;

  static Future<ScamAnalyzer> fromAsset({
    String assetPath = 'assets/rules/scam_rules_ph.json',
    AssetBundle? bundle,
  }) async {
    final source = await (bundle ?? rootBundle).loadString(assetPath);
    return ScamAnalyzer.fromJsonString(source);
  }

  factory ScamAnalyzer.fromJsonString(String jsonSource) {
    return ScamAnalyzer._(rulesVersion: '1.0.0');
  }

  AnalysisResult analyze(
    String rawText, {
    bool senderImpersonationConfirmed = false,
    String source = 'paste',
    DateTime? now,
  }) {
    final timestamp = now ?? DateTime.now();
    return AnalysisResult(
      id: timestamp.microsecondsSinceEpoch.toString(),
      originalText: rawText,
      senderImpersonationConfirmed: senderImpersonationConfirmed,
      score: 0,
      rawScore: 0,
      riskLevel: RiskLevel.low,
      flags: const [],
      actionSteps: const [],
      detectedUrls: const [],
      rulesVersion: rulesVersion,
      analyzedAt: timestamp,
      source: source,
    );
  }
}
