import 'package:flutter/foundation.dart';

/// Structured offline dissection of a URL/domain found in a message so users
/// can visually see *who actually owns the domain* vs the official PH brand.
@immutable
class LinkXrayReport {
  const LinkXrayReport({
    required this.rawInput,
    required this.host,
    required this.registrableDomain,
    required this.defangedHost,
    required this.virusTotalUrl,
    required this.isOfficial,
    required this.isShortener,
    required this.isSuspiciousTld,
    required this.isIpAddress,
    required this.verdictEn,
    required this.verdictTaglish,
    required this.explanationEn,
    required this.explanationTaglish,
    this.subdomain,
    this.impersonatedBrand,
    this.officialDomain,
  });

  final String rawInput;
  final String host;
  final String? subdomain;
  final String registrableDomain;

  /// Safe non-clickable form (e.g. `gcash-verify[.]xyz`) for sharing/reporting.
  final String defangedHost;

  /// Optional external browser URL for user-initiated VirusTotal lookup
  /// (requires zero INTERNET permission in Hinto Muna).
  final String virusTotalUrl;

  final bool isOfficial;
  final bool isShortener;
  final bool isSuspiciousTld;
  final bool isIpAddress;
  final String? impersonatedBrand;
  final String? officialDomain;
  final String verdictEn;
  final String verdictTaglish;
  final String explanationEn;
  final String explanationTaglish;
}

class LinkXray {
  LinkXray._();

  static const Set<String> _officialDomains = {
    'gcash.com',
    'maya.ph',
    'paymaya.com',
    'bdo.com.ph',
    'bpi.com.ph',
    'metrobank.com.ph',
    'landbank.com',
    'unionbankph.com',
    'rcbc.com',
    'securitybank.com',
    'pnb.com.ph',
    'chinabank.ph',
    'eastwestbanker.com',
    'psbank.com.ph',
    'seabank.ph',
    'gotyme.com.ph',
    'lbcexpress.com',
    'jtexpress.ph',
    'phlpost.gov.ph',
    'flashexpress.ph',
    'ninjavan.co',
    'shopee.ph',
    'lazada.com.ph',
    'globe.com.ph',
    'smart.com.ph',
    'dito.ph',
    'pldthome.com',
    'convergeict.com',
    'sss.gov.ph',
    'pagibigfund.gov.ph',
    'philhealth.gov.ph',
    'lto.gov.ph',
    'bir.gov.ph',
    'dswd.gov.ph',
    'pcso.gov.ph',
    'gov.ph',
    'sec.gov.ph',
    'bsp.gov.ph',
    'ntc.gov.ph',
    'cicc.gov.ph',
  };

  static const Set<String> _shorteners = {
    'bit.ly',
    'tinyurl.com',
    't.co',
    'rb.gy',
    'cutt.ly',
    'shorturl.at',
    'is.gd',
    'rebrand.ly',
    'tiny.cc',
    'ow.ly',
    's.id',
    'gg.gg',
    'linktr.ee',
    'qrco.de',
    't.ly',
    'v.gd',
    'clck.ru',
  };

  static const Set<String> _suspiciousTlds = {
    'xyz',
    'top',
    'click',
    'buzz',
    'loan',
    'icu',
    'vip',
    'shop',
    'online',
    'site',
    'live',
    'cc',
    'tk',
    'ml',
    'ga',
    'cf',
    'gq',
    'cfd',
    'sbs',
    'work',
    'info',
    'rest',
    'monster',
    'pw',
  };

  static const Map<String, (String brand, String official)> _brandChecks = {
    'gcash': ('GCash', 'gcash.com'),
    'gc4sh': ('GCash', 'gcash.com'),
    'maya': ('Maya', 'maya.ph'),
    'paymaya': ('Maya', 'maya.ph'),
    'bdo': ('BDO', 'bdo.com.ph'),
    'bpi': ('BPI', 'bpi.com.ph'),
    'metrobank': ('Metrobank', 'metrobank.com.ph'),
    'unionbank': ('UnionBank', 'unionbankph.com'),
    'landbank': ('LandBank', 'landbank.com'),
    'gotyme': ('GoTyme', 'gotyme.com.ph'),
    'seabank': ('SeaBank', 'seabank.ph'),
    'lbc': ('LBC', 'lbcexpress.com'),
    'phlpost': ('PHLPost', 'phlpost.gov.ph'),
    'philpost': ('PHLPost', 'phlpost.gov.ph'),
    'jnt': ('J&T Express', 'jtexpress.ph'),
    'shopee': ('Shopee', 'shopee.ph'),
    'lazada': ('Lazada', 'lazada.com.ph'),
    'sss': ('SSS', 'sss.gov.ph'),
    'lto': ('LTO', 'lto.gov.ph'),
    'pagibig': ('Pag-IBIG', 'pagibigfund.gov.ph'),
    'dswd': ('DSWD', 'dswd.gov.ph'),
    'globe': ('Globe', 'globe.com.ph'),
    'smart': ('Smart', 'smart.com.ph'),
  };

  static const Set<String> _multiPartSuffixes = {
    'com.ph',
    'gov.ph',
    'org.ph',
    'net.ph',
    'edu.ph',
    'co.uk',
    'com.sg',
    'com.au',
  };

  static final RegExp _ipv4Pattern =
      RegExp(r'^(\d{1,3}\.){3}\d{1,3}$');

  static LinkXrayReport inspect(String rawUrl) {
    final host = _extractHost(rawUrl);
    final defanged = host.replaceAll('.', '[.]');
    final isIp = _ipv4Pattern.hasMatch(host);
    final vtUrl = isIp
        ? 'https://www.virustotal.com/gui/ip-address/${Uri.encodeComponent(host)}'
        : 'https://www.virustotal.com/gui/domain/${Uri.encodeComponent(host)}';

    if (isIp) {
      return LinkXrayReport(
        rawInput: rawUrl,
        host: host,
        registrableDomain: host,
        defangedHost: defanged,
        virusTotalUrl: vtUrl,
        isOfficial: false,
        isShortener: false,
        isSuspiciousTld: true,
        isIpAddress: true,
        verdictEn: 'Raw IP Address',
        verdictTaglish: 'Direktang IP Address',
        explanationEn:
            'Legitimate Philippine banks and couriers never use raw numeric IP addresses in text links.',
        explanationTaglish:
            'Hindi gumagamit ng raw IP address ang mga opisyal na bangko o courier sa text.',
      );
    }

    final (sub, registrable, tld) = _splitDomain(host);
    final isOfficial = _isOfficialHost(host);
    final isShortener = _shorteners.contains(registrable) ||
        _shorteners.contains(host);
    final isSuspiciousTld = _suspiciousTlds.contains(tld);

    String? impBrand;
    String? officialDom;
    if (!isOfficial) {
      final compactHost = host.replaceAll(RegExp(r'[-_]'), '');
      for (final entry in _brandChecks.entries) {
        if (compactHost.contains(entry.key)) {
          impBrand = entry.value.$1;
          officialDom = entry.value.$2;
          break;
        }
      }
    }

    if (isOfficial) {
      return LinkXrayReport(
        rawInput: rawUrl,
        host: host,
        subdomain: sub,
        registrableDomain: registrable,
        defangedHost: defanged,
        virusTotalUrl: vtUrl,
        isOfficial: true,
        isShortener: false,
        isSuspiciousTld: false,
        isIpAddress: false,
        officialDomain: registrable,
        verdictEn: 'Verified PH Domain',
        verdictTaglish: 'Opisyal na PH Domain',
        explanationEn:
            'Matches our verified Philippine official domain list ($registrable). Still prefer opening the official app directly.',
        explanationTaglish:
            'Tugma sa opisyal na PH domain ($registrable). Mas ligtas pa ring buksan mismo ang official app.',
      );
    }

    if (impBrand != null && officialDom != null) {
      return LinkXrayReport(
        rawInput: rawUrl,
        host: host,
        subdomain: sub,
        registrableDomain: registrable,
        defangedHost: defanged,
        virusTotalUrl: vtUrl,
        isOfficial: false,
        isShortener: isShortener,
        isSuspiciousTld: isSuspiciousTld,
        isIpAddress: false,
        impersonatedBrand: impBrand,
        officialDomain: officialDom,
        verdictEn: 'Lookalike / Fake $impBrand Link',
        verdictTaglish: 'Pekeng Link ng $impBrand',
        explanationEn:
            'Uses "$impBrand" to trick you, but this site is actually owned by "$registrable" — NOT the real "$officialDom".',
        explanationTaglish:
            'Ginagamit lang ang pangalang "$impBrand", pero ang totoong may-ari ng site ay "$registrable" — HINDI "$officialDom".',
      );
    }

    if (isShortener) {
      return LinkXrayReport(
        rawInput: rawUrl,
        host: host,
        subdomain: sub,
        registrableDomain: registrable,
        defangedHost: defanged,
        virusTotalUrl: vtUrl,
        isOfficial: false,
        isShortener: true,
        isSuspiciousTld: false,
        isIpAddress: false,
        verdictEn: 'Hidden Shortened Link',
        verdictTaglish: 'Nakatagong Shortened Link',
        explanationEn:
            '"$registrable" hides the real destination website. Scammers use short links to disguise phishing pages.',
        explanationTaglish:
            'Itinatago ng "$registrable" ang totoong website na pupuntahan. Madalas itong gamitin sa phishing.',
      );
    }

    if (isSuspiciousTld) {
      return LinkXrayReport(
        rawInput: rawUrl,
        host: host,
        subdomain: sub,
        registrableDomain: registrable,
        defangedHost: defanged,
        virusTotalUrl: vtUrl,
        isOfficial: false,
        isShortener: false,
        isSuspiciousTld: true,
        isIpAddress: false,
        verdictEn: 'High-Risk Domain Extension (.$tld)',
        verdictTaglish: 'Kahina-hinalang Extension (.$tld)',
        explanationEn:
            'Cheap ".$tld" domains are heavily abused in disposable PH SMS phishing campaigns.',
        explanationTaglish:
            'Madalas gamitin ang ".$tld" sa mga pansamantalang scam website sa Pilipinas.',
      );
    }

    return LinkXrayReport(
      rawInput: rawUrl,
      host: host,
      subdomain: sub,
      registrableDomain: registrable,
      defangedHost: defanged,
      virusTotalUrl: vtUrl,
      isOfficial: false,
      isShortener: false,
      isSuspiciousTld: false,
      isIpAddress: false,
      verdictEn: 'Unverified External Domain',
      verdictTaglish: 'Hindi Opisyal na Domain',
      explanationEn:
          '"$registrable" is not on our verified Philippine official domains list. Double-check before opening.',
      explanationTaglish:
          'Wala ang "$registrable" sa listahan ng opisyal na PH domains. Siguraduhin muna bago buksan.',
    );
  }

  static String _extractHost(String raw) {
    var trimmed = raw.trim().toLowerCase();
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'https://$trimmed';
    }
    final uri = Uri.tryParse(trimmed);
    var host = uri?.host.trim() ?? raw.trim().toLowerCase();
    if (host.startsWith('www.')) host = host.substring(4);
    return host.replaceAll(RegExp(r'[^a-z0-9.\-]'), '');
  }

  static bool _isOfficialHost(String host) {
    for (final official in _officialDomains) {
      if (host == official || host.endsWith('.$official')) {
        return true;
      }
    }
    return false;
  }

  static (String? sub, String registrable, String tld) _splitDomain(
      String host) {
    final parts = host.split('.').where((p) => p.isNotEmpty).toList();
    if (parts.length < 2) {
      return (null, host, '');
    }
    final lastTwo = '${parts[parts.length - 2]}.${parts.last}';
    if (_multiPartSuffixes.contains(lastTwo) && parts.length >= 3) {
      final reg = '${parts[parts.length - 3]}.$lastTwo';
      final sub = parts.length > 3
          ? parts.sublist(0, parts.length - 3).join('.')
          : null;
      return (sub, reg, lastTwo);
    }
    final reg = lastTwo;
    final sub = parts.length > 2
        ? parts.sublist(0, parts.length - 2).join('.')
        : null;
    return (sub, reg, parts.last);
  }
}
