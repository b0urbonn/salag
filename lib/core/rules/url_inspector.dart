import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'rule_config.dart';

/// Classification result for a single URL or bare domain extracted from user text.
@immutable
class InspectedUrl {
  const InspectedUrl({
    required this.raw,
    required this.host,
    required this.isOfficial,
    required this.isShortener,
    required this.isOffPlatformRedirect,
    required this.isIpAddress,
    required this.hasSuspiciousTld,
    required this.isPunycode,
    required this.hasPhishingDomainKeyword,
    this.hasAtSymbolSpoof = false,
    this.isAbusedFreeHost = false,
    this.isGibberishDomain = false,
    this.isGamblingDomain = false,
    this.impersonatedBrandKey,
  });

  final String raw;
  final String host;
  final bool isOfficial;
  final bool isShortener;
  final bool isOffPlatformRedirect;
  final bool isIpAddress;
  final bool hasSuspiciousTld;
  final bool isPunycode;
  final bool hasPhishingDomainKeyword;
  final bool hasAtSymbolSpoof;
  final bool isAbusedFreeHost;
  final bool isGibberishDomain;
  final bool isGamblingDomain;
  final String? impersonatedBrandKey;

  bool get isBrandLookalike => !isOfficial && impersonatedBrandKey != null;

  bool get isFakeDomain =>
      !isOfficial &&
      !isShortener &&
      !isOffPlatformRedirect &&
      (isIpAddress ||
          hasSuspiciousTld ||
          isBrandLookalike ||
          isPunycode ||
          hasAtSymbolSpoof);

  bool get isNonOfficialExternalLink =>
      !isOfficial && !isOffPlatformRedirect;
}

/// Extracts URLs and bare domains from SMS/chat text and inspects them for
/// PH lookalike spoofing, suspicious TLDs, raw IP hosts, and URL shorteners.
class UrlInspector {
  UrlInspector(this._config);

  final ScamRulesConfig _config;

  static final RegExp _schemeOrWwwPattern = RegExp(
    r'(?:https?:\/\/|www\.)[^\s<>()"\x27\[\]{}]+',
    caseSensitive: false,
  );

  static final RegExp _bareIpPattern = RegExp(
    r'(?<![\w.@])(?:\d{1,3}\.){3}\d{1,3}(?::\d{1,5})?(?:\/[^\s<>()"\x27\[\]{}]*)?(?![\w])',
    caseSensitive: false,
  );

  static final RegExp _bareDomainPattern = RegExp(
    r'(?<![\w@\/.])(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+([a-z]{2,15})(?::\d{1,5})?(?:\/[^\s<>()"\x27\[\]{}]*)?',
    caseSensitive: false,
  );

  static final RegExp _ipv4HostPattern = RegExp(
    r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$',
  );

  static final RegExp _trailingPunctuation = RegExp(r'[.,!?;:)\]}\x27"]+$');

  /// Common TLDs accepted for bare-domain extraction (in addition to JSON suspicious TLDs).
  static const Set<String> _commonBareTlds = {
    'com',
    'net',
    'org',
    'ph',
    'gov',
    'edu',
    'co',
    'io',
    'app',
    'dev',
    'me',
    'ly',
    'gd',
    'gy',
    'at',
    'id',
    'gg',
    'ee',
    'de',
    'ru',
    'to',
    'in',
    'us',
    'uk',
    'sg',
    'asia',
    'biz',
    'pro',
    'link',
    'club',
    'store',
    'tech',
    'fun',
    'life',
    'today',
    'world',
    'space',
    'press',
    'win',
    'bid',
    'help',
    'support',
    'tv',
    'ws',
    'ai',
    'cloud',
    'digital',
    'agency',
    'center',
    'zone',
    'page',
    'gl',
    'sh',
    'vc',
    'su',
    'gle',
    'do',
    'ink',
    'fr',
    'dog',
    'group',
    'be',
    'bet',
  };

  /// Short 2-letter TLDs that frequently collide with Tagalog/English words
  /// when users omit spaces after periods (e.g. "ko.At", "go.In", "123456.Do").
  static const Set<String> _ambiguousShortTlds = {
    'at',
    'in',
    'to',
    'me',
    'id',
    'us',
    'de',
    'co',
    'do',
    'fr',
    'be',
  };

  /// Phishing-related tokens inside a non-official hostname.
  static const Set<String> _phishingHostKeywords = {
    'verify',
    'verification',
    'login',
    'signin',
    'secure',
    'security',
    'unlock',
    'account',
    'update',
    'claim',
    'reward',
    'rewards',
    'ayuda',
    'redelivery',
    'delivery',
    'parcel',
    'track',
    'tracking',
    'kyc',
    'support',
    'helpdesk',
    'confirm',
    'wallet',
    'banking',
    'refund',
    'promo',
    'bonus',
    'cashout',
    'suspended',
    'reactivate',
    'portal',
    'pay',
    'billing',
    'violation',
    'notice',
    'copyright',
    'appeal',
    'trademark',
    'icloud',
    'findmy',
    'appleid',
    'invoice',
    'customs',
    'airdrop',
    'walletconnect',
    'seedphrase',
    'recovery',
    'disconnect',
    'disconnection',
    'simreg',
    'ncap',
    'subpoena',
    'points',
    'redeem',
    'rfid',
    'easytrip',
    'autosweep',
    'etravel',
    'passport',
    'mmda',
    'toll',
    'scatter',
    'jili',
    'casino',
    'cashin',
    'loan',
    'utang',
    'pagcor',
  };

  /// Non-TLD labels skipped by the offline DGA/gibberish detector.
  static const Set<String> _dgaSkippedLabels = {
    'www',
    'm',
    'app',
    'api',
    'cdn',
    'mail',
    'web',
    'pay',
    'gov',
    'ph',
    'com',
  };

  /// Gambling / illegal online casino host tokens matched as substrings across
  /// normalized non-TLD labels.
  static const Set<String> _gamblingHostTokens = {
    'jili',
    'jiliko',
    'jilibet',
    'scatter',
    'phwin',
    'philwin',
    'bet88',
    'bet777',
    'bet99',
    'win777',
    'win888',
    'win999',
    'lucky777',
    'lucky888',
    'slot777',
    'casino',
    'sabong',
    'esabong',
    'talpak',
    'superace',
    'vip777',
    'vip888',
    'bingo777',
    'bingoplus',
    'colorgame',
    'okbet',
    'spin777',
    '747live',
    'phdream',
    'phlwin',
    '888bet',
    '999win',
    '777pub',
    '777jili',
    'jili777',
    'jili88',
    'jili99',
    'phbet',
    'pinasbet',
    'panaloko',
    'pesobet',
    'gcashbet',
    'swerte77',
    'swerte88',
    'swerte99',
  };

  /// Shorter/ambiguous gambling host tokens requiring exact label or hyphen-part match
  /// (prevents false positives like `appwindow.com` or `timeslots.com`).
  static const Set<String> _gamblingBoundaryHostTokens = {
    'pwin',
    'slots',
    'pogo',
  };

  static final RegExp _gamblingPrefixDigitsPattern = RegExp(
    r'\b(?:ph|pinas|peso|lucky|win|bet|vip|slot|jili|spin|mega|super|rich|king|ace)(\d{2,4})\b',
    caseSensitive: false,
  );

  static final RegExp _gamblingDigitsSuffixPattern = RegExp(
    r'\b\d{2,4}(?:ph|win|bet|jili|slot|vip|casino|sabong)\b',
    caseSensitive: false,
  );

  static final RegExp _gamblingGluedDigitsSuffixPattern = RegExp(
    r'(?:^|[^0-9])\d{2,4}(?:ph|win|bet|jili|slot|vip|casino|sabong)$',
    caseSensitive: false,
  );

  static final RegExp _hexOnlyPattern = RegExp(r'^[0-9a-f]+$');

  /// Tokens that are 3-4 characters and could accidentally appear inside
  /// unrelated English/Tagalog words unless checked at label boundaries.
  static const Set<String> _shortBrandTokens = {
    'bdo',
    'bpi',
    'lbc',
    'jnt',
    'sss',
    'lto',
    'bir',
    'pnb',
    'rcbc',
    'dswd',
    'pcso',
    'pldt',
    'dito',
    'ltms',
    'maya',
    'cimb',
    'aub',
    'nbi',
    'ntc',
    'dhl',
    'ups',
    'usps',
    'okx',
    'wise',
    'meta',
    'temu',
    'amzn',
    'mmda',
    'dfa',
    'etravel',
  };

  /// Safe prefix/suffix fragments commonly glued directly onto short brand tokens
  /// in phishing domains (e.g. `bdoonline.com`, `mybpi.xyz`, `lbctrack.top`).
  static const Set<String> _compoundBrandAffixes = {
    'ph',
    'my',
    'go',
    'pay',
    'app',
    'web',
    'net',
    'hub',
    'online',
    'verify',
    'login',
    'secure',
    'support',
    'help',
    'care',
    'track',
    'express',
    'portal',
    'promo',
    'claim',
    'reward',
    'rewards',
    'bank',
    'banking',
    'wallet',
    'account',
    'update',
    'unlock',
    'service',
    'alert',
    'notice',
    'official',
    'cash',
    'gov',
    'info',
    'ayuda',
    'parcel',
    'points',
    'redeem',
    'appeal',
    'copyright',
    'customs',
    'billing',
    'airdrop',
    'recovery',
    'security',
    'rfid',
    'toll',
    'passport',
    'clearance',
    'violation',
    'ticket',
    'fine',
  };

  List<InspectedUrl> extractAndInspect(String text) {
    if (text.trim().isEmpty) return const [];

    final matches = <_RawSpan>[];

    void addIfNotOverlapping(int start, int end, String raw) {
      for (final existing in matches) {
        if (start < existing.end && end > existing.start) {
          return;
        }
      }
      matches.add(_RawSpan(start: start, end: end, raw: raw));
    }

    // 1. Full URLs with scheme or www.
    for (final m in _schemeOrWwwPattern.allMatches(text)) {
      final cleaned = _stripTrailingPunctuation(m.group(0)!);
      if (cleaned.isEmpty) continue;
      if (_isPrecededByEmailAt(text, m.start)) continue;
      addIfNotOverlapping(m.start, m.start + cleaned.length, cleaned);
    }

    // 2. Bare IPv4 URLs (must be valid IPv4 octets AND have /path or :port
    //    so ordinary version numbers don't trigger).
    for (final m in _bareIpPattern.allMatches(text)) {
      final cleaned = _stripTrailingPunctuation(m.group(0)!);
      if (cleaned.isEmpty) continue;
      if (_isPrecededByEmailAt(text, m.start)) continue;
      final hasPathOrPort = cleaned.contains('/') || cleaned.contains(':');
      final host = _extractHost(cleaned);
      if (host != null && _isValidIpv4(host) && hasPathOrPort) {
        addIfNotOverlapping(m.start, m.start + cleaned.length, cleaned);
      }
    }

    // 3. Bare domains (e.g. gcash-verify.xyz, bit.ly/abc, t.me/ph_task_hr).
    for (final m in _bareDomainPattern.allMatches(text)) {
      final cleaned = _stripTrailingPunctuation(m.group(0)!);
      if (cleaned.isEmpty) continue;
      if (_isPrecededByEmailAt(text, m.start)) continue;

      final tldRaw = m.group(1)!;
      final tldLower = tldRaw.toLowerCase();
      final isAllowedTld =
          _commonBareTlds.contains(tldLower) ||
          _config.suspiciousTlds.contains('.$tldLower');
      if (!isAllowedTld) continue;

      final host = _extractHost(cleaned);
      if (host == null || host.isEmpty) continue;

      // Guard against missing space after a period like "ko.At" or "phone.Live".
      if (_looksLikeMissingSpaceAfterPeriod(cleaned, tldRaw)) {
        continue;
      }

      // Guard against ambiguous 2-letter TLDs like "ko.at" or "uwi.na" unless
      // it is a known shortener/redirect host, has a /path, or has a hyphen/3+ labels.
      if (_ambiguousShortTlds.contains(tldLower) &&
          !_matchesHostSet(host, _config.shorteners) &&
          !_matchesHostSet(host, _config.offPlatformRedirectHosts) &&
          !_matchesHostSet(host, _config.abusedFreeHosts) &&
          !_matchesHostSet(host, _config.officialDomains)) {
        final hasPath = cleaned.contains('/');
        final hasHyphen = host.contains('-');
        final labelCount = host.split('.').length;
        if (!hasPath && !hasHyphen && labelCount < 3) {
          continue;
        }
      }

      addIfNotOverlapping(m.start, m.start + cleaned.length, cleaned);
    }

    matches.sort((a, b) => a.start.compareTo(b.start));

    final seen = <String>{};
    final results = <InspectedUrl>[];
    for (final span in matches) {
      final dedupeKey = span.raw.toLowerCase();
      if (!seen.add(dedupeKey)) continue;
      final inspected = inspectRawUrl(span.raw);
      if (inspected != null) {
        results.add(inspected);
      }
    }
    return results;
  }

  InspectedUrl? inspectRawUrl(String raw) {
    final host = _extractHost(raw);
    if (host == null || host.isEmpty) return null;

    final hasAtSpoof = _hasAtSymbolAuthoritySpoof(raw);
    final isIp = _isValidIpv4(host);
    final isOfficial =
        !isIp && !hasAtSpoof && _matchesHostSet(host, _config.officialDomains);
    final isShortener = !isIp && _matchesHostSet(host, _config.shorteners);
    final isOffPlatformRedirect =
        !isIp && _matchesHostSet(host, _config.offPlatformRedirectHosts);
    final isAbusedFreeHost =
        !isIp &&
        !isOfficial &&
        _matchesHostSet(host, _config.abusedFreeHosts);
    final hasSuspiciousTld =
        !isIp &&
        !isOfficial &&
        _config.suspiciousTlds.any((tld) => host.endsWith(tld));
    final isPunycode = host.split('.').any((l) => l.startsWith('xn--'));

    final impersonatedBrandKey =
        (!isIp && !isOfficial && !isShortener && !isOffPlatformRedirect)
        ? (_detectImpersonatedBrand(host) ??
            (hasAtSpoof ? _detectImpersonatedBrand(_extractUserInfoPart(raw)) : null))
        : null;

    final hasPhishingKeyword =
        (!isIp && !isOfficial && !isShortener && !isOffPlatformRedirect) &&
        _hasPhishingHostKeyword(host);

    final isGibberishDomain =
        !isIp &&
        !isOfficial &&
        !isShortener &&
        !isOffPlatformRedirect &&
        looksLikeGibberishHost(host);

    final isGamblingDomain =
        !isIp &&
        !isOfficial &&
        !isShortener &&
        !isOffPlatformRedirect &&
        looksLikeGamblingHost(host);

    return InspectedUrl(
      raw: raw,
      host: host,
      isOfficial: isOfficial,
      isShortener: isShortener,
      isOffPlatformRedirect: isOffPlatformRedirect,
      isIpAddress: isIp,
      hasSuspiciousTld: hasSuspiciousTld,
      isPunycode: isPunycode,
      hasPhishingDomainKeyword: hasPhishingKeyword,
      hasAtSymbolSpoof: hasAtSpoof,
      isAbusedFreeHost: isAbusedFreeHost,
      isGibberishDomain: isGibberishDomain,
      isGamblingDomain: isGamblingDomain,
      impersonatedBrandKey: impersonatedBrandKey,
    );
  }

  /// Offline DGA / gibberish burner hostname detector inspecting ONLY non-TLD
  /// hostname labels (never URL paths). Shared with `LinkXray`.
  static bool looksLikeGibberishHost(String host) {
    final normalizedHost = host.trim().toLowerCase();
    if (normalizedHost.isEmpty) return false;
    final labels = _extractNonTldLabels(normalizedHost);
    for (final label in labels) {
      if (_dgaSkippedLabels.contains(label)) continue;
      if (label.startsWith('xn--')) continue;
      if (_looksLikeGibberishLabel(label)) return true;
    }
    return false;
  }

  static bool _looksLikeGibberishLabel(String label) {
    final clean = label.replaceAll('-', '');
    if (clean.length < 6) return false;

    var transitions = 0;
    var prevType = 0; // 1 = letter, 2 = digit
    var digitCount = 0;
    var vowelCount = 0;
    final alphaBuf = StringBuffer();

    for (var i = 0; i < clean.length; i++) {
      final code = clean.codeUnitAt(i);
      final isLetter = code >= 97 && code <= 122;
      final isDigit = code >= 48 && code <= 57;
      if (isLetter) {
        alphaBuf.writeCharCode(code);
        if (_isVowelCode(code)) vowelCount++;
        if (prevType == 2) transitions++;
        prevType = 1;
      } else if (isDigit) {
        digitCount++;
        if (prevType == 1) transitions++;
        prevType = 2;
      } else {
        prevType = 0;
      }
    }

    // Check 1: Alternating letter<->digit gibberish (e.g. h92hk2hek, x7k9p2, a3b8c2d).
    if (clean.length >= 6 && transitions >= 3) {
      return true;
    }

    final alpha = alphaBuf.toString();

    // Check 2: Zero-vowel consonant dump (e.g. xkqzprvw, bdrfghjk).
    if (alpha.length >= 6 && vowelCount == 0) {
      return true;
    }

    // Compute max consecutive consonants within hyphen/digit-separated chunks so
    // legitimate hyphenated domains (e.g. bdo-points-ph, gc4sh-support) do not
    // merge consonants across word boundaries.
    var maxConsonants = 0;
    var currentConsonants = 0;
    for (var i = 0; i < label.length; i++) {
      final code = label.codeUnitAt(i);
      final isLetter = code >= 97 && code <= 122;
      if (isLetter && !_isVowelCode(code)) {
        currentConsonants++;
        if (currentConsonants > maxConsonants) {
          maxConsonants = currentConsonants;
        }
      } else {
        currentConsonants = 0;
      }
    }

    final entropy = _shannonEntropy(clean);
    final vowelRatio = alpha.isEmpty ? 0.0 : vowelCount / alpha.length;

    // Check 3: Extreme consonant cluster + entropy (e.g. krtmpvxa).
    if ((maxConsonants >= 5 && entropy >= 3.2) ||
        (maxConsonants >= 6 && entropy >= 2.95 && vowelRatio < 0.20)) {
      return true;
    }

    // Check 4: High entropy + low vowel ratio + mixed digits (e.g. hk9xqz2pl).
    if (clean.length >= 8 &&
        digitCount >= 1 &&
        alpha.length >= 3 &&
        entropy >= 3.65 &&
        vowelRatio < 0.22) {
      return true;
    }

    // Check 5: Random hex / burner token label (e.g. a9f3c8e2d1.somehost.com).
    if (clean.length >= 10 &&
        digitCount >= 1 &&
        alpha.isNotEmpty &&
        transitions >= 2 &&
        _hexOnlyPattern.hasMatch(clean)) {
      return true;
    }

    return false;
  }

  static bool _isVowelCode(int code) {
    return code == 97 || // a
        code == 101 || // e
        code == 105 || // i
        code == 111 || // o
        code == 117 || // u
        code == 121; // y
  }

  static double _shannonEntropy(String input) {
    if (input.isEmpty) return 0.0;
    final counts = <int, int>{};
    for (var i = 0; i < input.length; i++) {
      final code = input.codeUnitAt(i);
      counts[code] = (counts[code] ?? 0) + 1;
    }
    final len = input.length.toDouble();
    var entropy = 0.0;
    for (final count in counts.values) {
      final p = count / len;
      entropy -= p * (math.log(p) / math.ln2);
    }
    return entropy;
  }

  /// Offline PH online gambling / casino / scatter burner hostname detector.
  /// Shared with `LinkXray`.
  static bool looksLikeGamblingHost(String host) {
    final normalizedHost = host.trim().toLowerCase();
    if (normalizedHost.isEmpty) return false;
    final labels = _extractNonTldLabels(normalizedHost);
    for (final label in labels) {
      final compact = label.replaceAll('-', '');
      final parts = label.split('-').where((p) => p.isNotEmpty).toList();

      for (final token in _gamblingHostTokens) {
        if (compact.contains(token)) return true;
      }

      for (final part in parts) {
        if (_gamblingBoundaryHostTokens.contains(part)) return true;
        if (part.endsWith('slots') && part != 'timeslots') return true;
      }

      for (final candidate in <String>{label, ...parts}) {
        final prefixMatch = _gamblingPrefixDigitsPattern.firstMatch(candidate);
        if (prefixMatch != null) {
          final full = prefixMatch.group(0)!.toLowerCase();
          final digits = prefixMatch.group(1)!;
          final isWindowsVersion = full == 'win10' || full == 'win11';
          final isCalendarYear =
              digits.length == 4 &&
              (digits.startsWith('202') || digits.startsWith('203'));
          if (!isWindowsVersion && !isCalendarYear) {
            return true;
          }
        }
        if (_gamblingDigitsSuffixPattern.hasMatch(candidate) ||
            _gamblingGluedDigitsSuffixPattern.hasMatch(candidate)) {
          return true;
        }
      }
    }
    return false;
  }

  bool _hasAtSymbolAuthoritySpoof(String raw) {
    final withoutScheme =
        raw.trim().replaceFirst(RegExp(r'^https?:\/\/', caseSensitive: false), '');
    final authority = withoutScheme.split(RegExp(r'[\/?#]')).first;
    return authority.contains('@');
  }

  String _extractUserInfoPart(String raw) {
    final withoutScheme =
        raw.trim().replaceFirst(RegExp(r'^https?:\/\/', caseSensitive: false), '');
    final authority = withoutScheme.split(RegExp(r'[\/?#]')).first;
    if (!authority.contains('@')) return '';
    return authority.split('@').first.toLowerCase();
  }

  bool _isPrecededByEmailAt(String text, int start) {
    if (start <= 0) return false;
    return text[start - 1] == '@';
  }

  String _stripTrailingPunctuation(String input) {
    return input.replaceAll(_trailingPunctuation, '');
  }

  bool _looksLikeMissingSpaceAfterPeriod(String raw, String tldRaw) {
    // Allow all-lowercase or ALL-UPPERCASE SMS domains, reject `lowercase.TitleCase`
    // such as `ko.At` or `bahay.Live` when there is no path.
    if (raw.contains('/')) return false;
    final hostPart = raw.split(':').first;
    final lastDot = hostPart.lastIndexOf('.');
    if (lastDot <= 0) return false;
    final beforeDot = hostPart.substring(0, lastDot);
    final isBeforeAllLower = beforeDot == beforeDot.toLowerCase();
    final isTldTitleCase =
        tldRaw.length >= 2 &&
        tldRaw[0] == tldRaw[0].toUpperCase() &&
        tldRaw[0] != tldRaw[0].toLowerCase() &&
        tldRaw.substring(1) == tldRaw.substring(1).toLowerCase();
    return isBeforeAllLower && isTldTitleCase;
  }

  String? _extractHost(String raw) {
    var candidate = raw.trim();
    if (candidate.isEmpty) return null;

    // Normalize missing scheme so Uri.tryParse reliably extracts the host.
    if (!RegExp(r'^https?:\/\/', caseSensitive: false).hasMatch(candidate)) {
      candidate = 'https://$candidate';
    }

    final uri = Uri.tryParse(candidate);
    if (uri != null && uri.host.isNotEmpty) {
      var host = uri.host.toLowerCase();
      while (host.endsWith('.')) {
        host = host.substring(0, host.length - 1);
      }
      return host;
    }

    // Fallback parsing when path contains characters Uri.tryParse rejects.
    final stripped = raw
        .replaceFirst(RegExp(r'^https?:\/\/', caseSensitive: false), '')
        .split(RegExp(r'[\/?#]'))
        .first
        .split(':')
        .first
        .toLowerCase();
    return stripped.isEmpty ? null : stripped;
  }

  bool _isValidIpv4(String host) {
    final m = _ipv4HostPattern.firstMatch(host);
    if (m == null) return false;
    for (var i = 1; i <= 4; i++) {
      final octet = int.tryParse(m.group(i)!);
      if (octet == null || octet < 0 || octet > 255) return false;
    }
    return true;
  }

  bool _matchesHostSet(String host, Set<String> allowedHosts) {
    if (allowedHosts.contains(host)) return true;
    for (final domain in allowedHosts) {
      if (host.endsWith('.$domain')) return true;
    }
    return false;
  }

  bool _hasPhishingHostKeyword(String host) {
    final labels = _nonTldLabels(host);
    for (final label in labels) {
      for (final part in label.split('-')) {
        if (_phishingHostKeywords.contains(part)) return true;
      }
    }
    return false;
  }

  String? _detectImpersonatedBrand(String host) {
    // 1. Subdomain / embedded official domain spoof: e.g. `gcash.com.verify.xyz`
    //    or `bdo.com.ph-online.net`.
    for (final brand in _config.brandDomains.values) {
      for (final official in brand.officialDomains) {
        if (host != official &&
            !host.endsWith('.$official') &&
            (host.contains('$official.') || host.contains('$official-'))) {
          return brand.key;
        }
      }
    }

    // 2. Normalized / de-obfuscated brand token checks across non-TLD labels.
    final labels = _nonTldLabels(host);
    final rawSubparts = <String>{};
    for (final label in labels) {
      rawSubparts.add(label);
      rawSubparts.addAll(label.split('-').where((p) => p.isNotEmpty));
    }

    final joinedNoHyphens = labels.join('').replaceAll('-', '');
    final variants = <String>{
      joinedNoHyphens,
      _normalizeConfusables(joinedNoHyphens, oneAsI: false),
      _normalizeConfusables(joinedNoHyphens, oneAsI: true),
    };

    final normalizedSubparts = <String>{};
    for (final part in rawSubparts) {
      normalizedSubparts.add(part);
      normalizedSubparts.add(_normalizeConfusables(part, oneAsI: false));
      normalizedSubparts.add(_normalizeConfusables(part, oneAsI: true));
      final noDash = part.replaceAll('-', '');
      normalizedSubparts.add(noDash);
      normalizedSubparts.add(_normalizeConfusables(noDash, oneAsI: false));
      normalizedSubparts.add(_normalizeConfusables(noDash, oneAsI: true));
    }

    for (final brand in _config.brandDomains.values) {
      for (final token in brand.domainTokens) {
        if (token.isEmpty) continue;

        if (_shortBrandTokens.contains(token)) {
          // Require exact label/hyphen-part match OR glued phishing affix
          // (e.g. `bdoonline`, `mybpi`, `lbctrack`, `maya-promo`).
          if (normalizedSubparts.contains(token)) {
            return brand.key;
          }
          if (_matchesCompoundShortToken(normalizedSubparts, token)) {
            return brand.key;
          }
        } else if (token == 'globe' || token == 'smart') {
          // Common English words: flag as brand lookalike when exact label/part
          // or glued with phishing affixes / suspicious TLD.
          if (normalizedSubparts.contains(token) ||
              _matchesCompoundShortToken(normalizedSubparts, token)) {
            return brand.key;
          }
        } else {
          // Distinctive PH brand names (gcash, paymaya, metrobank, phlpost, etc.)
          for (final variant in variants) {
            if (variant.contains(token)) {
              return brand.key;
            }
          }
        }
      }
    }

    return null;
  }

  bool _matchesCompoundShortToken(Set<String> parts, String token) {
    for (final part in parts) {
      if (part.length <= token.length) continue;
      if (part.startsWith(token)) {
        final rest = part.substring(token.length);
        if (_compoundBrandAffixes.contains(rest)) return true;
        if (_compoundBrandAffixes.any(
          (affix) => affix.length >= 4 && rest.startsWith(affix),
        )) {
          return true;
        }
      }
      if (part.endsWith(token)) {
        final prefix = part.substring(0, part.length - token.length);
        if (_compoundBrandAffixes.contains(prefix)) return true;
        if (_compoundBrandAffixes.any(
          (affix) => affix.length >= 4 && prefix.endsWith(affix),
        )) {
          return true;
        }
      }
    }
    return false;
  }

  List<String> _nonTldLabels(String host) => _extractNonTldLabels(host);

  static List<String> _extractNonTldLabels(String host) {
    final labels = host.split('.').where((l) => l.isNotEmpty).toList();
    if (labels.length <= 1) return labels;
    // Strip leading www.
    if (labels.first == 'www' && labels.length > 2) {
      labels.removeAt(0);
    }
    // Strip `.com.ph`, `.gov.ph`, `.org.ph`, `.net.ph` or single TLD.
    if (labels.length >= 3 &&
        labels.last == 'ph' &&
        const {'com', 'gov', 'org', 'net', 'edu'}.contains(
          labels[labels.length - 2],
        )) {
      return labels.sublist(0, labels.length - 2);
    }
    return labels.sublist(0, labels.length - 1);
  }

  String _normalizeConfusables(String input, {required bool oneAsI}) {
    final buffer = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      switch (ch) {
        case '0':
        case '\u043E': // Cyrillic о
          buffer.write('o');
        case '1':
          buffer.write(oneAsI ? 'i' : 'l');
        case '3':
        case '\u0435': // Cyrillic е
          buffer.write('e');
        case '4':
        case '@':
        case '\u0430': // Cyrillic а
          buffer.write('a');
        case '5':
        case r'$':
          buffer.write('s');
        case '7':
          buffer.write('t');
        case '8':
          buffer.write('b');
        case '\u0440': // Cyrillic р
          buffer.write('p');
        case '\u0441': // Cyrillic с
          buffer.write('c');
        case '\u0445': // Cyrillic х
          buffer.write('x');
        case '\u0456': // Cyrillic і
          buffer.write('i');
        default:
          buffer.write(ch);
      }
    }
    return buffer.toString();
  }
}

class _RawSpan {
  const _RawSpan({required this.start, required this.end, required this.raw});

  final int start;
  final int end;
  final String raw;
}
