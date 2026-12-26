import 'package:flutter/foundation.dart';

/// Persisted offline Call Block rules for Guardia (`ROLE_CALL_SCREENING` + local).
@immutable
class CallBlockSettings {
  const CallBlockSettings({
    this.blockBlocklist = true,
    this.blockUnknownHidden = false,
    this.blockScamCountries = false,
    this.blockInternational = false,
  });

  final bool blockBlocklist;
  final bool blockUnknownHidden;
  final bool blockScamCountries;
  final bool blockInternational;

  CallBlockSettings copyWith({
    bool? blockBlocklist,
    bool? blockUnknownHidden,
    bool? blockScamCountries,
    bool? blockInternational,
  }) {
    return CallBlockSettings(
      blockBlocklist: blockBlocklist ?? this.blockBlocklist,
      blockUnknownHidden: blockUnknownHidden ?? this.blockUnknownHidden,
      blockScamCountries: blockScamCountries ?? this.blockScamCountries,
      blockInternational: blockInternational ?? this.blockInternational,
    );
  }

  Map<String, dynamic> toJson() => {
        'blockBlocklist': blockBlocklist,
        'blockUnknownHidden': blockUnknownHidden,
        'blockScamCountries': blockScamCountries,
        'blockInternational': blockInternational,
      };

  factory CallBlockSettings.fromJson(Map<String, dynamic> json) {
    return CallBlockSettings(
      blockBlocklist: json['blockBlocklist'] != false,
      blockUnknownHidden: json['blockUnknownHidden'] == true,
      blockScamCountries: json['blockScamCountries'] == true,
      blockInternational: json['blockInternational'] == true,
    );
  }
}

/// A user-saved number or wildcard prefix on Guardia's local Blocklist or Approved List.
@immutable
class CallRuleNumber {
  const CallRuleNumber({
    required this.id,
    required this.number,
    required this.label,
    required this.category,
    required this.addedAt,
    bool isPrefix = false,
  }) : _isPrefixFlag = isPrefix;

  final String id;
  final String number;
  final String label;

  /// E.g. `'Scam'`, `'Gambling / Spam'`, `'Loan Harassment'`, `'Fake Bank'`,
  /// `'Telemarketer'`, `'Overseas / Wangiri'`, `'Trusted'`.
  final String category;
  final DateTime addedAt;
  final bool _isPrefixFlag;

  /// Automatically `true` when [isPrefix] was set OR [number] ends with `*`.
  bool get isPrefix => _isPrefixFlag || number.trim().endsWith('*');

  /// User-facing number formatting (appends `*` for prefix rules when missing).
  String get displayNumber {
    final trimmed = number.trim();
    if (!isPrefix) return trimmed;
    return trimmed.endsWith('*') ? trimmed : '$trimmed*';
  }

  String get normalizedDigits => normalizePhoneDigits(number);

  /// Comparable normalized digit prefix without trailing `*`.
  String get normalizedPrefix =>
      normalizePhoneDigits(number.replaceAll('*', ''));

  Map<String, dynamic> toJson() => {
        'id': id,
        'number': number,
        'label': label,
        'category': category,
        'addedAt': addedAt.toIso8601String(),
        'isPrefix': isPrefix,
      };

  factory CallRuleNumber.fromJson(Map<String, dynamic> json) {
    final rawNumber = (json['number'] as String? ?? '').trim();
    return CallRuleNumber(
      id: json['id'] as String? ?? '',
      number: rawNumber,
      label: (json['label'] as String? ?? '').trim(),
      category: (json['category'] as String? ?? 'Scam').trim(),
      addedAt: DateTime.tryParse(json['addedAt'] as String? ?? '') ??
          DateTime.now(),
      isPrefix: json['isPrefix'] == true || rawNumber.endsWith('*'),
    );
  }
}

/// A locally recorded call screened/blocked by Guardia Call Screening.
@immutable
class BlockedCallLogEntry {
  const BlockedCallLogEntry({
    required this.id,
    required this.number,
    required this.reason,
    required this.timestamp,
    this.wasBlocked = true,
  });

  final String id;
  final String number;
  final String reason;
  final DateTime timestamp;
  final bool wasBlocked;

  Map<String, dynamic> toJson() => {
        'id': id,
        'number': number,
        'reason': reason,
        'timestamp': timestamp.toIso8601String(),
        'wasBlocked': wasBlocked,
      };

  factory BlockedCallLogEntry.fromJson(Map<String, dynamic> json) {
    final tsRaw = json['timestamp'];
    DateTime ts;
    if (tsRaw is int) {
      ts = DateTime.fromMillisecondsSinceEpoch(tsRaw);
    } else if (tsRaw is String) {
      ts = DateTime.tryParse(tsRaw) ?? DateTime.now();
    } else {
      ts = DateTime.now();
    }
    return BlockedCallLogEntry(
      id: json['id'] as String? ?? 'log_${ts.microsecondsSinceEpoch}',
      number: (json['number'] as String? ?? 'Unknown number').trim(),
      reason: (json['reason'] as String? ?? 'Blocked by rule').trim(),
      timestamp: ts,
      wasBlocked: json['wasBlocked'] != false,
    );
  }
}

/// High-risk overseas scam-hub & Wangiri callback country prefixes (100% offline).
const Map<String, String> kHighRiskScamCountryPrefixes = {
  '+855': 'Cambodia',
  '+95': 'Myanmar',
  '+856': 'Laos',
  '+234': 'Nigeria',
  '+233': 'Ghana',
  '+225': 'Ivory Coast',
  '+252': 'Somalia',
  '+881': 'Satellite (GMSS)',
  '+882': 'Satellite (International)',
  '+675': 'Papua New Guinea',
  '+375': 'Belarus',
  '+216': 'Tunisia',
};

/// Supplemental verified PH agency & tollway RFID hotlines for offline lookup.
const List<({String name, String hotline, String domain, String role})>
    kExtraOfficialPhHotlines = [
  (
    name: 'PAGCOR',
    hotline: '(02) 8521-1542',
    domain: 'pagcor.ph',
    role: 'Philippine Amusement and Gaming Corporation',
  ),
  (
    name: 'Easytrip RFID',
    hotline: '(02) 8555-7575',
    domain: 'easytrip.ph',
    role: 'NLEX / SCTEX / CALAX / CAVITEX Official RFID Support',
  ),
  (
    name: 'Autosweep RFID',
    hotline: '(02) 5318-8655',
    domain: 'autosweeprfid.com',
    role: 'SLEX / Skyway / NAIAX / STAR / TPLEX Official RFID Support',
  ),
];

/// Normalizes a Philippine or international phone string to a comparable key.
/// Mirrors native Kotlin `GuardiaCallScreeningService.normalizeDigits`.
String normalizePhoneDigits(String raw) {
  var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('0063') && (digits.length == 13 || digits.length == 14)) {
    digits = digits.substring(2);
  }
  if (digits.startsWith('63') && (digits.length == 11 || digits.length == 12)) {
    digits = '0${digits.substring(2)}';
  }
  return digits;
}

/// Checks whether [rawInput] matches a saved blocked prefix (in normalized PH
/// or raw international digit form), mirroring `GuardiaCallScreeningService`.
bool matchesBlockedPrefix(String rawInput, String normalizedPrefix) {
  if (normalizedPrefix.isEmpty) return false;
  final rawDigits = rawInput.replaceAll(RegExp(r'[^0-9]'), '');
  if (rawDigits.isEmpty) return false;
  final rawDigitsNo00 =
      rawDigits.startsWith('00') && rawDigits.length > 2
          ? rawDigits.substring(2)
          : rawDigits;
  final normalized = normalizePhoneDigits(rawInput);
  final phAs63 = normalized.startsWith('0') && normalized.length >= 9
      ? '63${normalized.substring(1)}'
      : '';
  return normalized.startsWith(normalizedPrefix) ||
      rawDigits.startsWith(normalizedPrefix) ||
      rawDigitsNo00.startsWith(normalizedPrefix) ||
      (phAs63.isNotEmpty && phAs63.startsWith(normalizedPrefix));
}

/// Matches [raw] against [kHighRiskScamCountryPrefixes] (supports both `+<cc>`
/// and `00<cc>` dialing formats).
({String prefix, String country})? matchHighRiskScamCountry(String raw) {
  final compact = raw.replaceAll(RegExp(r'[\s\-()]'), '');
  if (!compact.startsWith('+') && !compact.startsWith('00')) return null;

  final entries = kHighRiskScamCountryPrefixes.entries.toList()
    ..sort((a, b) => b.key.length.compareTo(a.key.length));

  for (final entry in entries) {
    final code = entry.key.substring(1); // strip '+'
    if (compact.startsWith('+$code') || compact.startsWith('00$code')) {
      return (prefix: entry.key, country: entry.value);
    }
  }
  return null;
}

const Set<String> _kDitoPrefixes = {
  '0895', '0896', '0897', '0898',
  '0991', '0992', '0993', '0994',
};

const Set<String> _kGlobeTmPrefixes = {
  '0817',
  '0904', '0905', '0906',
  '0915', '0916', '0917',
  '0926', '0927',
  '0935', '0936', '0937',
  '0945',
  '0953', '0954', '0955', '0956',
  '0965', '0966', '0967',
  '0975', '0976', '0977', '0978', '0979',
  '0995', '0996', '0997',
};

const Set<String> _kSmartTntPrefixes = {
  '0813',
  '0907', '0908', '0909',
  '0910', '0911', '0912', '0913', '0914',
  '0918', '0919',
  '0920', '0921',
  '0928', '0929',
  '0930', '0938', '0939',
  '0946', '0947', '0948', '0949',
  '0950', '0951',
  '0961', '0963', '0964', '0968', '0969',
  '0970',
  '0980', '0981', '0982', '0985', '0989',
  '0998', '0999',
};

const Set<String> _kSunPrefixes = {
  '0922', '0923', '0924', '0925',
  '0931', '0932', '0933', '0934',
  '0940', '0941', '0942', '0943', '0944',
  '0971', '0972', '0973', '0974',
};

/// Identifies the original Philippine mobile carrier or landline region from
/// a normalized digit string (`09xx...`, `08xx...`, `02...`, `03x-08x...`).
String? identifyPhCarrierPrefix(String normalized) {
  if (normalized.length < 4 || !normalized.startsWith('0')) return null;
  if (normalized.startsWith('00')) return null;

  final p4 = normalized.substring(0, 4);
  if (normalized.length == 11 ||
      (normalized.length >= 4 && normalized.length <= 11 &&
          (_kDitoPrefixes.contains(p4) ||
              _kGlobeTmPrefixes.contains(p4) ||
              _kSmartTntPrefixes.contains(p4) ||
              _kSunPrefixes.contains(p4)))) {
    if (_kDitoPrefixes.contains(p4)) return 'PH Mobile · DITO ($p4)';
    if (_kGlobeTmPrefixes.contains(p4)) return 'PH Mobile · Globe / TM ($p4)';
    if (_kSmartTntPrefixes.contains(p4)) return 'PH Mobile · Smart / TNT ($p4)';
    if (_kSunPrefixes.contains(p4)) return 'PH Mobile · Sun ($p4)';
    if (normalized.startsWith('09') && normalized.length == 11) {
      return 'PH Mobile ($p4)';
    }
  }

  if (normalized.startsWith('02') &&
      normalized.length >= 9 &&
      normalized.length <= 10) {
    return 'Metro Manila Landline (02)';
  }

  if (normalized.length >= 9 &&
      normalized.length <= 10 &&
      RegExp(r'^0[3-8]').hasMatch(normalized)) {
    return 'Provincial PH Landline (${normalized.substring(0, 3)})';
  }

  return null;
}

/// Lightweight offline Philippine caller prefix & hotline lookup result.
@immutable
class OfflineNumberLookup {
  const OfflineNumberLookup({
    required this.rawInput,
    required this.status,
    required this.title,
    required this.detail,
    this.badgeLabel,
    this.suggestedBlockPrefix,
    this.suggestedBlockNote,
  });

  /// `'blocked'`, `'approved'`, `'official'`, `'danger'`, `'caution'`, `'neutral'`.
  final String status;
  final String rawInput;
  final String title;
  final String detail;
  final String? badgeLabel;
  final String? suggestedBlockPrefix;
  final String? suggestedBlockNote;
}
