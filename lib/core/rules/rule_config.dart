import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Metadata for a single scam detection rule loaded from `scam_rules_ph.json`.
@immutable
class RuleDefinition {
  const RuleDefinition({
    required this.id,
    required this.weight,
    required this.iconName,
    required this.title,
    required this.explanation,
    required this.safeCardLabel,
    this.softWeight,
  });

  final String id;
  final int weight;
  final int? softWeight;
  final String iconName;
  final String title;
  final String explanation;
  final String safeCardLabel;

  factory RuleDefinition.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String?;
    if (id == null || id.trim().isEmpty) {
      throw const FormatException('Rule definition is missing a valid id.');
    }
    return RuleDefinition(
      id: id.trim(),
      weight: (json['weight'] as num?)?.toInt() ?? 0,
      softWeight: (json['soft_weight'] as num?)?.toInt(),
      iconName: (json['icon_name'] as String?)?.trim() ?? 'alert-triangle',
      title: (json['title'] as String?)?.trim() ?? id,
      explanation: (json['explanation'] as String?)?.trim() ?? '',
      safeCardLabel:
          (json['safe_card_label'] as String?)?.trim() ??
          ((json['title'] as String?)?.trim() ?? id),
    );
  }
}

/// Official PH brand metadata used for lookalike checks and tailored Taglish guidance.
@immutable
class BrandDomainInfo {
  const BrandDomainInfo({
    required this.key,
    required this.displayName,
    required this.officialDomains,
    required this.aliases,
    required this.domainTokens,
    required this.category,
    required this.hasApp,
  });

  final String key;
  final String displayName;
  final List<String> officialDomains;
  final List<String> aliases;
  final List<String> domainTokens;
  final String category;
  final bool hasApp;

  String get primaryDomain =>
      officialDomains.isNotEmpty ? officialDomains.first : '';

  bool get isFinancial =>
      category == 'ewallet' || category == 'bank' || category == 'crypto';

  factory BrandDomainInfo.fromJson(String key, Map<String, dynamic> json) {
    List<String> readStrings(String field) {
      final raw = json[field];
      if (raw is! List) return const [];
      return raw
          .map((e) => e.toString().trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    }

    final domains = readStrings('official_domains');
    final aliases = readStrings('aliases');
    final domainTokens = readStrings('domain_tokens');

    return BrandDomainInfo(
      key: key.trim().toLowerCase(),
      displayName: (json['display_name'] as String?)?.trim() ?? key,
      officialDomains: domains,
      aliases: aliases.isNotEmpty ? aliases : [key.trim().toLowerCase()],
      domainTokens: domainTokens.isNotEmpty
          ? domainTokens
          : [key.trim().toLowerCase()],
      category: (json['category'] as String?)?.trim().toLowerCase() ?? 'other',
      hasApp: json['has_app'] as bool? ?? false,
    );
  }
}

/// Parsed offline PH rules configuration loaded from JSON.
@immutable
class ScamRulesConfig {
  const ScamRulesConfig({
    required this.version,
    required this.officialDomains,
    required this.brandDomains,
    required this.shorteners,
    required this.offPlatformRedirectHosts,
    this.abusedFreeHosts = const {},
    required this.suspiciousTlds,
    required this.rulesById,
    required this.ruleOrder,
  });

  final String version;
  final Set<String> officialDomains;
  final Map<String, BrandDomainInfo> brandDomains;
  final Set<String> shorteners;
  final Set<String> offPlatformRedirectHosts;
  final Set<String> abusedFreeHosts;
  final Set<String> suspiciousTlds;
  final Map<String, RuleDefinition> rulesById;
  final Map<String, int> ruleOrder;

  RuleDefinition? rule(String id) => rulesById[id];

  factory ScamRulesConfig.fromJsonString(String jsonSource) {
    final decoded = jsonDecode(jsonSource);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Rules JSON root must be a JSON object.');
    }

    Set<String> readLowerSet(String field) {
      final raw = decoded[field];
      if (raw is! List) return const {};
      return raw
          .map((e) => e.toString().trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toSet();
    }

    final rawBrands = decoded['brand_domains'];
    final brands = <String, BrandDomainInfo>{};
    if (rawBrands is Map<String, dynamic>) {
      for (final entry in rawBrands.entries) {
        final value = entry.value;
        if (value is Map<String, dynamic>) {
          final info = BrandDomainInfo.fromJson(entry.key, value);
          brands[info.key] = info;
        }
      }
    }

    final rawRules = decoded['rules'];
    final rulesById = <String, RuleDefinition>{};
    final ruleOrder = <String, int>{};
    if (rawRules is List) {
      for (var i = 0; i < rawRules.length; i++) {
        final item = rawRules[i];
        if (item is Map<String, dynamic>) {
          final def = RuleDefinition.fromJson(item);
          rulesById[def.id] = def;
          ruleOrder[def.id] = i;
        }
      }
    }

    final rawTlds = readLowerSet('suspicious_tlds');
    final normalizedTlds = rawTlds
        .map((t) => t.startsWith('.') ? t : '.$t')
        .toSet();

    final official = readLowerSet('official_domains');
    for (final brand in brands.values) {
      official.addAll(brand.officialDomains);
    }

    return ScamRulesConfig(
      version: (decoded['version'] as String?)?.trim().isNotEmpty == true
          ? (decoded['version'] as String).trim()
          : '1.0.0',
      officialDomains: Set.unmodifiable(official),
      brandDomains: Map.unmodifiable(brands),
      shorteners: Set.unmodifiable(readLowerSet('shorteners')),
      offPlatformRedirectHosts: Set.unmodifiable(
        readLowerSet('offplatform_redirect_hosts'),
      ),
      abusedFreeHosts: Set.unmodifiable(readLowerSet('abused_free_hosts')),
      suspiciousTlds: Set.unmodifiable(normalizedTlds),
      rulesById: Map.unmodifiable(rulesById),
      ruleOrder: Map.unmodifiable(ruleOrder),
    );
  }
}
