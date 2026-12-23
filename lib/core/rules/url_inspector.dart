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
  final String? impersonatedBrandKey;

  bool get isBrandLookalike => !isOfficial && impersonatedBrandKey != null;

  bool get isFakeDomain =>
      !isOfficial &&
      !isShortener &&
      !isOffPlatformRedirect &&
      (isIpAddress || hasSuspiciousTld || isBrandLookalike || isPunycode);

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
  };

  /// Short 2-letter TLDs that frequently collide with Tagalog/English words
  /// when users omit spaces after periods (e.g. "ko.At", "go.In").
  static const Set<String> _ambiguousShortTlds = {
    'at',
    'in',
    'to',
    'me',
    'id',
    'us',
    'de',
    'co',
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
  };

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

    final isIp = _isValidIpv4(host);
    final isOfficial = !isIp && _matchesHostSet(host, _config.officialDomains);
    final isShortener = !isIp && _matchesHostSet(host, _config.shorteners);
    final isOffPlatformRedirect =
        !isIp && _matchesHostSet(host, _config.offPlatformRedirectHosts);
    final hasSuspiciousTld =
        !isIp &&
        !isOfficial &&
        _config.suspiciousTlds.any((tld) => host.endsWith(tld));
    final isPunycode = host.split('.').any((l) => l.startsWith('xn--'));

    final impersonatedBrandKey =
        (!isIp && !isOfficial && !isShortener && !isOffPlatformRedirect)
        ? _detectImpersonatedBrand(host)
        : null;

    final hasPhishingKeyword =
        (!isIp && !isOfficial && !isShortener && !isOffPlatformRedirect) &&
        _hasPhishingHostKeyword(host);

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
      impersonatedBrandKey: impersonatedBrandKey,
    );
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

  List<String> _nonTldLabels(String host) {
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
