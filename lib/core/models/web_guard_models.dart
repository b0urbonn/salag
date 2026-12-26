import 'package:flutter/foundation.dart';

/// A user-added website domain rule blocked by Guardia Web Guard.
@immutable
class WebGuardRule {
  const WebGuardRule({
    required this.id,
    required this.domain,
    this.label = '',
    required this.addedAt,
  });

  final String id;
  final String domain;
  final String label;
  final DateTime addedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'domain': domain,
        'label': label,
        'addedAt': addedAt.toIso8601String(),
      };

  factory WebGuardRule.fromJson(Map<String, dynamic> json) {
    final rawDomain = (json['domain'] as String? ?? '').trim();
    final normalized = normalizeWebGuardDomain(rawDomain) ?? rawDomain.toLowerCase();
    return WebGuardRule(
      id: (json['id'] as String? ?? '').trim(),
      domain: normalized,
      label: (json['label'] as String? ?? '').trim(),
      addedAt: DateTime.tryParse(json['addedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

/// Persisted offline Web Guard configuration (on-device DNS sinkhole).
@immutable
class WebGuardSettings {
  const WebGuardSettings({
    this.blockGamblingPack = true,
    this.blockScamDgaPack = true,
    this.blockAutoInstallPack = true,
    this.blockMalvertisingPack = true,
    this.blockAdsTrackersPack = true,
    this.focusSocialIds = const <String>{},
    this.focusLockEnabled = false,
    this.vpnDisclosureAccepted = false,
  });

  final bool blockGamblingPack;
  final bool blockScamDgaPack;
  final bool blockAutoInstallPack;
  final bool blockMalvertisingPack;
  final bool blockAdsTrackersPack;
  final Set<String> focusSocialIds;
  final bool focusLockEnabled;
  final bool vpnDisclosureAccepted;

  WebGuardSettings copyWith({
    bool? blockGamblingPack,
    bool? blockScamDgaPack,
    bool? blockAutoInstallPack,
    bool? blockMalvertisingPack,
    bool? blockAdsTrackersPack,
    Set<String>? focusSocialIds,
    bool? focusLockEnabled,
    bool? vpnDisclosureAccepted,
  }) {
    return WebGuardSettings(
      blockGamblingPack: blockGamblingPack ?? this.blockGamblingPack,
      blockScamDgaPack: blockScamDgaPack ?? this.blockScamDgaPack,
      blockAutoInstallPack: blockAutoInstallPack ?? this.blockAutoInstallPack,
      blockMalvertisingPack:
          blockMalvertisingPack ?? this.blockMalvertisingPack,
      blockAdsTrackersPack: blockAdsTrackersPack ?? this.blockAdsTrackersPack,
      focusSocialIds: focusSocialIds != null
          ? Set<String>.unmodifiable(focusSocialIds)
          : this.focusSocialIds,
      focusLockEnabled: focusLockEnabled ?? this.focusLockEnabled,
      vpnDisclosureAccepted:
          vpnDisclosureAccepted ?? this.vpnDisclosureAccepted,
    );
  }

  Map<String, dynamic> toJson() {
    final sortedFocus = focusSocialIds.toList()..sort();
    return {
      'blockGamblingPack': blockGamblingPack,
      'blockScamDgaPack': blockScamDgaPack,
      'blockAutoInstallPack': blockAutoInstallPack,
      'blockMalvertisingPack': blockMalvertisingPack,
      'blockAdsTrackersPack': blockAdsTrackersPack,
      'focusSocialIds': sortedFocus,
      'focusLockEnabled': focusLockEnabled,
      'vpnDisclosureAccepted': vpnDisclosureAccepted,
    };
  }

  factory WebGuardSettings.fromJson(Map<String, dynamic> json) {
    final rawFocus = json['focusSocialIds'];
    final parsedFocus = <String>{};
    if (rawFocus is List) {
      for (final item in rawFocus) {
        final id = item.toString().trim().toLowerCase();
        if (id.isNotEmpty) {
          parsedFocus.add(id);
        }
      }
    }
    return WebGuardSettings(
      blockGamblingPack: json['blockGamblingPack'] != false,
      blockScamDgaPack: json['blockScamDgaPack'] != false,
      blockAutoInstallPack: json['blockAutoInstallPack'] != false,
      blockMalvertisingPack: json['blockMalvertisingPack'] != false,
      blockAdsTrackersPack: json['blockAdsTrackersPack'] != false,
      focusSocialIds: Set<String>.unmodifiable(parsedFocus),
      focusLockEnabled: json['focusLockEnabled'] == true,
      vpnDisclosureAccepted: json['vpnDisclosureAccepted'] == true,
    );
  }
}

/// Metadata and runtime state of an online zero-server DNS filterlist (Direct edition).
@immutable
class WebGuardFilterListInfo {
  const WebGuardFilterListInfo({
    required this.id,
    required this.name,
    this.description = '',
    required this.url,
    this.category = 'recommended',
    this.enabled = false,
    this.isCustom = false,
    this.domainCount = 0,
    this.lastUpdatedEpochMs = 0,
    this.lastError = '',
  });

  final String id;
  final String name;
  final String description;
  final String url;
  final String category;
  final bool enabled;
  final bool isCustom;
  final int domainCount;
  final int lastUpdatedEpochMs;
  final String lastError;

  DateTime? get lastUpdated => lastUpdatedEpochMs > 0
      ? DateTime.fromMillisecondsSinceEpoch(lastUpdatedEpochMs)
      : null;

  factory WebGuardFilterListInfo.fromMap(Map<Object?, Object?> map) {
    return WebGuardFilterListInfo(
      id: (map['id'] as String? ?? '').trim(),
      name: (map['name'] as String? ?? '').trim(),
      description: (map['description'] as String? ?? '').trim(),
      url: (map['url'] as String? ?? '').trim(),
      category: (map['category'] as String? ?? 'recommended').trim(),
      enabled: map['enabled'] == true,
      isCustom: map['isCustom'] == true,
      domainCount: (map['domainCount'] as num?)?.toInt() ?? 0,
      lastUpdatedEpochMs: (map['lastUpdatedEpochMs'] as num?)?.toInt() ?? 0,
      lastError: (map['lastError'] as String? ?? '').trim(),
    );
  }
}

/// Summary returned after refreshing online DNS filterlists over HTTPS.
@immutable
class WebGuardFilterListRefreshResult {
  const WebGuardFilterListRefreshResult({
    this.supported = false,
    this.updatedCount = 0,
    this.unchangedCount = 0,
    this.failedCount = 0,
    this.lists = const <WebGuardFilterListInfo>[],
  });

  final bool supported;
  final int updatedCount;
  final int unchangedCount;
  final int failedCount;
  final List<WebGuardFilterListInfo> lists;

  factory WebGuardFilterListRefreshResult.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const WebGuardFilterListRefreshResult();
    final rawLists = map['lists'];
    final parsed = <WebGuardFilterListInfo>[];
    if (rawLists is List) {
      for (final item in rawLists) {
        if (item is Map<Object?, Object?>) {
          final info = WebGuardFilterListInfo.fromMap(item);
          if (info.id.isNotEmpty) parsed.add(info);
        }
      }
    }
    return WebGuardFilterListRefreshResult(
      supported: map['supported'] == true,
      updatedCount: (map['updatedCount'] as num?)?.toInt() ?? 0,
      unchangedCount: (map['unchangedCount'] as num?)?.toInt() ?? 0,
      failedCount: (map['failedCount'] as num?)?.toInt() ?? 0,
      lists: List<WebGuardFilterListInfo>.unmodifiable(parsed),
    );
  }
}

/// Live runtime state of the native Android local VPN DNS filter.
@immutable
class WebGuardStatus {
  const WebGuardStatus({
    this.isRunning = false,
    this.vpnPermissionGranted = false,
    this.blockedCount = 0,
    this.activeRuleCount = 0,
    this.isPaused = false,
    this.pauseUntilEpochMs = 0,
    this.fullAdBlockAvailable = false,
    this.distributionChannel = 'play',
    this.supportUrl = '',
    this.autoInstallRuleCount = 0,
    this.malvertisingRuleCount = 0,
    this.adsFullRuleCount = 0,
    this.onlineFilterListCount = 0,
    this.queriesIntercepted = 0,
  });

  final bool isRunning;
  final bool vpnPermissionGranted;
  final int blockedCount;
  final int activeRuleCount;
  final bool isPaused;
  final int pauseUntilEpochMs;
  final bool fullAdBlockAvailable;
  final String distributionChannel;
  final String supportUrl;
  final int autoInstallRuleCount;
  final int malvertisingRuleCount;
  final int adsFullRuleCount;
  final int onlineFilterListCount;
  final int queriesIntercepted;

  bool get isDirectEdition =>
      fullAdBlockAvailable || distributionChannel == 'direct';

  DateTime? get pauseUntil => pauseUntilEpochMs > 0
      ? DateTime.fromMillisecondsSinceEpoch(pauseUntilEpochMs)
      : null;

  WebGuardStatus copyWith({
    bool? isRunning,
    bool? vpnPermissionGranted,
    int? blockedCount,
    int? activeRuleCount,
    bool? isPaused,
    int? pauseUntilEpochMs,
    bool? fullAdBlockAvailable,
    String? distributionChannel,
    String? supportUrl,
    int? autoInstallRuleCount,
    int? malvertisingRuleCount,
    int? adsFullRuleCount,
    int? onlineFilterListCount,
    int? queriesIntercepted,
  }) {
    return WebGuardStatus(
      isRunning: isRunning ?? this.isRunning,
      vpnPermissionGranted: vpnPermissionGranted ?? this.vpnPermissionGranted,
      blockedCount: blockedCount ?? this.blockedCount,
      activeRuleCount: activeRuleCount ?? this.activeRuleCount,
      isPaused: isPaused ?? this.isPaused,
      pauseUntilEpochMs: pauseUntilEpochMs ?? this.pauseUntilEpochMs,
      fullAdBlockAvailable: fullAdBlockAvailable ?? this.fullAdBlockAvailable,
      distributionChannel: distributionChannel ?? this.distributionChannel,
      supportUrl: supportUrl ?? this.supportUrl,
      autoInstallRuleCount: autoInstallRuleCount ?? this.autoInstallRuleCount,
      malvertisingRuleCount:
          malvertisingRuleCount ?? this.malvertisingRuleCount,
      adsFullRuleCount: adsFullRuleCount ?? this.adsFullRuleCount,
      onlineFilterListCount:
          onlineFilterListCount ?? this.onlineFilterListCount,
      queriesIntercepted: queriesIntercepted ?? this.queriesIntercepted,
    );
  }

  factory WebGuardStatus.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const WebGuardStatus();
    return WebGuardStatus(
      isRunning: map['isRunning'] == true,
      vpnPermissionGranted: map['vpnPermissionGranted'] == true,
      blockedCount: (map['blockedCount'] as num?)?.toInt() ?? 0,
      activeRuleCount: (map['activeRuleCount'] as num?)?.toInt() ?? 0,
      isPaused: map['isPaused'] == true,
      pauseUntilEpochMs: (map['pauseUntilEpochMs'] as num?)?.toInt() ?? 0,
      fullAdBlockAvailable: map['fullAdBlockAvailable'] == true,
      distributionChannel:
          (map['distributionChannel'] as String? ?? 'play').trim(),
      supportUrl: (map['supportUrl'] as String? ?? '').trim(),
      autoInstallRuleCount:
          (map['autoInstallRuleCount'] as num?)?.toInt() ?? 0,
      malvertisingRuleCount:
          (map['malvertisingRuleCount'] as num?)?.toInt() ?? 0,
      adsFullRuleCount: (map['adsFullRuleCount'] as num?)?.toInt() ?? 0,
      onlineFilterListCount:
          (map['onlineFilterListCount'] as num?)?.toInt() ?? 0,
      queriesIntercepted: (map['queriesIntercepted'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Result returned when attempting to start the native Web Guard VPN service.
@immutable
class WebGuardStartResult {
  const WebGuardStartResult({
    this.started = false,
    this.denied = false,
    this.status = const WebGuardStatus(),
  });

  final bool started;
  final bool denied;
  final WebGuardStatus status;

  factory WebGuardStartResult.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const WebGuardStartResult();
    final started = map['started'] == true;
    final denied = map['denied'] == true;
    final rawStatus = map['status'];
    final WebGuardStatus status;
    if (rawStatus is Map<Object?, Object?>) {
      status = WebGuardStatus.fromMap(rawStatus);
    } else if (map.containsKey('isRunning') ||
        map.containsKey('vpnPermissionGranted') ||
        map.containsKey('blockedCount') ||
        map.containsKey('activeRuleCount')) {
      status = WebGuardStatus.fromMap(map);
    } else {
      status = WebGuardStatus(
        isRunning: started,
        vpnPermissionGranted: started && !denied,
      );
    }
    return WebGuardStartResult(
      started: started,
      denied: denied,
      status: status,
    );
  }
}

/// A locally recorded blocked DNS lookup caught by Guardia Web Guard.
@immutable
class WebGuardLogEntry {
  const WebGuardLogEntry({
    required this.domain,
    required this.reason,
    required this.timestamp,
    this.vendor = '',
  });

  final String domain;
  final String reason;
  final DateTime timestamp;
  final String vendor;

  factory WebGuardLogEntry.fromMap(Map<Object?, Object?> map) {
    final tsRaw = map['timestamp'];
    final DateTime ts;
    if (tsRaw is num) {
      ts = DateTime.fromMillisecondsSinceEpoch(tsRaw.toInt());
    } else if (tsRaw is String) {
      ts = DateTime.tryParse(tsRaw) ?? DateTime.now();
    } else {
      ts = DateTime.now();
    }
    return WebGuardLogEntry(
      domain: (map['domain'] as String? ?? '').trim().toLowerCase(),
      reason: (map['reason'] as String? ?? 'custom').trim(),
      vendor: (map['vendor'] as String? ?? '').trim(),
      timestamp: ts,
    );
  }
}

/// Result of inspecting live Web Guard DNS interception & Android Private DNS.
@immutable
class WebGuardDnsSelfTestResult {
  const WebGuardDnsSelfTestResult({
    this.status = 'vpn_off',
    this.intercepted = false,
    this.privateDnsActive = false,
    this.privateDnsHost = '',
    this.privateDnsMode = 'off',
    this.queriesIntercepted = 0,
    this.isPaused = false,
    this.activeRuleCount = 0,
  });

  /// One of: `active`, `paused`, `private_dns_bypass`, `vpn_off`, `offline`.
  final String status;
  final bool intercepted;
  final bool privateDnsActive;
  final String privateDnsHost;

  /// One of: `off`, `opportunistic`, `strict`.
  final String privateDnsMode;
  final int queriesIntercepted;
  final bool isPaused;
  final int activeRuleCount;

  factory WebGuardDnsSelfTestResult.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const WebGuardDnsSelfTestResult();
    return WebGuardDnsSelfTestResult(
      status: (map['status'] as String? ?? 'vpn_off').trim(),
      intercepted: map['intercepted'] == true,
      privateDnsActive: map['privateDnsActive'] == true,
      privateDnsHost: (map['privateDnsHost'] as String? ?? '').trim(),
      privateDnsMode: (map['privateDnsMode'] as String? ?? 'off').trim(),
      queriesIntercepted: (map['queriesIntercepted'] as num?)?.toInt() ?? 0,
      isPaused: map['isPaused'] == true,
      activeRuleCount: (map['activeRuleCount'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Detected OEM auto-installer, pre-installed ad daemon, or hidden adware APK.
@immutable
class DetectedAdwareApp {
  const DetectedAdwareApp({
    required this.packageName,
    required this.displayName,
    required this.vendor,
    required this.category,
    this.note = '',
    this.isEnabled = true,
    this.isSystemApp = false,
    this.riskFlags = const <String>[],
  });

  final String packageName;
  final String displayName;
  final String vendor;

  /// One of: `ghost_adware`, `oem_auto_installer`, `oem_ad_engine`.
  final String category;
  final String note;
  final bool isEnabled;
  final bool isSystemApp;
  final List<String> riskFlags;

  bool get isGhostAdware => category == 'ghost_adware';
  bool get isAutoInstaller => category == 'oem_auto_installer';

  factory DetectedAdwareApp.fromMap(Map<Object?, Object?> map) {
    final rawFlags = map['riskFlags'];
    final flags = <String>[];
    if (rawFlags is List) {
      for (final f in rawFlags) {
        final s = f?.toString().trim() ?? '';
        if (s.isNotEmpty) flags.add(s);
      }
    }
    return DetectedAdwareApp(
      packageName: (map['packageName'] as String? ?? '').trim(),
      displayName: (map['displayName'] as String? ?? '').trim(),
      vendor: (map['vendor'] as String? ?? '').trim(),
      category: (map['category'] as String? ?? 'oem_ad_engine').trim(),
      note: (map['note'] as String? ?? '').trim(),
      isEnabled: map['isEnabled'] != false,
      isSystemApp: map['isSystemApp'] == true,
      riskFlags: List<String>.unmodifiable(flags),
    );
  }
}

/// Installed Android browser detected for 1-tap notification spam cleanup.
@immutable
class InstalledBrowserEntry {
  const InstalledBrowserEntry({
    required this.packageName,
    required this.displayName,
  });

  final String packageName;
  final String displayName;

  factory InstalledBrowserEntry.fromMap(Map<Object?, Object?> map) {
    return InstalledBrowserEntry(
      packageName: (map['packageName'] as String? ?? '').trim(),
      displayName: (map['displayName'] as String? ?? '').trim(),
    );
  }
}

/// Result of scanning the device for OEM auto-installers, ad engines & ghost APKs.
@immutable
class OemAdwareScanResult {
  const OemAdwareScanResult({
    this.manufacturer = '',
    this.brand = '',
    this.model = '',
    this.brandFamily = 'generic',
    this.deepScanSupported = false,
    this.distributionChannel = 'play',
    this.detectedApps = const <DetectedAdwareApp>[],
    this.installedBrowsers = const <InstalledBrowserEntry>[],
  });

  final String manufacturer;
  final String brand;
  final String model;
  final String brandFamily;
  final bool deepScanSupported;
  final String distributionChannel;
  final List<DetectedAdwareApp> detectedApps;
  final List<InstalledBrowserEntry> installedBrowsers;

  int get activeThreatCount =>
      detectedApps.where((a) => a.isEnabled || a.isGhostAdware).length;

  int get ghostAdwareCount =>
      detectedApps.where((a) => a.isGhostAdware).length;

  factory OemAdwareScanResult.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const OemAdwareScanResult();
    final rawApps = map['detectedApps'];
    final apps = <DetectedAdwareApp>[];
    if (rawApps is List) {
      for (final item in rawApps) {
        if (item is Map<Object?, Object?>) {
          final parsed = DetectedAdwareApp.fromMap(item);
          if (parsed.packageName.isNotEmpty) apps.add(parsed);
        }
      }
    }
    final rawBrowsers = map['installedBrowsers'];
    final browsers = <InstalledBrowserEntry>[];
    if (rawBrowsers is List) {
      for (final item in rawBrowsers) {
        if (item is Map<Object?, Object?>) {
          final parsed = InstalledBrowserEntry.fromMap(item);
          if (parsed.packageName.isNotEmpty) browsers.add(parsed);
        }
      }
    }
    return OemAdwareScanResult(
      manufacturer: (map['manufacturer'] as String? ?? '').trim(),
      brand: (map['brand'] as String? ?? '').trim(),
      model: (map['model'] as String? ?? '').trim(),
      brandFamily: (map['brandFamily'] as String? ?? 'generic').trim(),
      deepScanSupported: map['deepScanSupported'] == true,
      distributionChannel:
          (map['distributionChannel'] as String? ?? 'play').trim(),
      detectedApps: List<DetectedAdwareApp>.unmodifiable(apps),
      installedBrowsers: List<InstalledBrowserEntry>.unmodifiable(browsers),
    );
  }
}

/// Descriptor for a 1-tap social / distraction focus blocker pack.
@immutable
class FocusSocialPack {
  const FocusSocialPack({
    required this.id,
    required this.displayName,
    required this.description,
    required this.descriptionTaglish,
    required this.domains,
  });

  final String id;
  final String displayName;
  final String description;
  final String descriptionTaglish;
  final List<String> domains;
}

/// Guardia's 110 verified official Philippine bank, e-wallet, government,
/// telco, courier, and trusted global domains automatically protected from
/// accidental heuristic blocks (mirrored from `assets/rules/scam_rules_ph.json`).
const Set<String> kBundledOfficialPhDomains = {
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
  'cimbbank.com.ph',
  'tonikbank.com',
  'aub.com.ph',
  'bankcom.com.ph',
  'coins.ph',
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
  'meralco.com.ph',
  'mayniladwater.com.ph',
  'manilawater.com',
  'sss.gov.ph',
  'pagibigfund.gov.ph',
  'philhealth.gov.ph',
  'lto.gov.ph',
  'bir.gov.ph',
  'dswd.gov.ph',
  'pcso.gov.ph',
  'nbi.gov.ph',
  'comelec.gov.ph',
  'gov.ph',
  'sec.gov.ph',
  'bsp.gov.ph',
  'ntc.gov.ph',
  'cicc.gov.ph',
  'paypal.com',
  'wise.com',
  'westernunion.com',
  'remitly.com',
  'binance.com',
  'coinbase.com',
  'okx.com',
  'bybit.com',
  'metamask.io',
  'trustwallet.com',
  'apple.com',
  'icloud.com',
  'google.com',
  'microsoft.com',
  'live.com',
  'office.com',
  'facebook.com',
  'instagram.com',
  'meta.com',
  'tiktok.com',
  'netflix.com',
  'spotify.com',
  'amazon.com',
  'temu.com',
  'dhl.com',
  'fedex.com',
  'ups.com',
  'usps.com',
  'office365.com',
  'easytrip.ph',
  'autosweeprfid.com',
  'mmda.gov.ph',
  'etravel.gov.ph',
  'dfa.gov.ph',
  'passport.gov.ph',
  'philsys.gov.ph',
  'egov.gov.ph',
  'pagcor.ph',
  'npc.gov.ph',
  'pnp.gov.ph',
  'youtube.com',
  'youtu.be',
  'github.com',
  'wikipedia.org',
  'reddit.com',
  'linkedin.com',
  'x.com',
  'twitter.com',
  'zoom.us',
  'viber.com',
  'whatsapp.com',
  'messenger.com',
  'grab.com',
  'foodpanda.ph',
  'angkas.com',
  'philippineairlines.com',
  'cebupacificair.com',
  'airasia.com',
  'smstore.com',
  'jollibee.com.ph',
};

/// Curated offline PH-relevant illegal gambling, scatter, e-sabong & betting
/// domain blocklist preset.
const List<String> kGamblingPresetDomains = [
  '1xbet.com',
  '22bet.com',
  'melbet.com',
  'stake.com',
  'bc.game',
  'roobet.com',
  'bingoplus.com',
  'arenaplus.ph',
  'arenaplus.net',
  'okbet.com',
  'playtime.ph',
  'jilibet.com',
  'jiliko.com',
  'jilino1.com',
  'phlwin.com',
  'phdream.com',
  'phbet.com',
  'phjoy.com',
  'phwin.com',
  's5.com',
  '747live.net',
  '747.live',
  'fb777.com',
  'jili777.com',
  'superace88.com',
  'taya777.com',
  'taya365.com',
  'panaloko.com',
  'swerte99.com',
  'casinoplus.com.ph',
  'bet88.ph',
  'betso88.com',
  'fc178.com',
  'jlslot.com',
  'winph.com',
  'megapanalo.com',
  'luckycola.com',
  'pesobet.com',
  'sabonginternational.com',
  'wpc16.com',
];

/// Curated 1-tap Focus / Distraction blocker packs covering app & web hosts.
const Map<String, FocusSocialPack> kFocusSocialPacks = {
  'facebook': FocusSocialPack(
    id: 'facebook',
    displayName: 'Facebook',
    description: 'Facebook & Messenger web/app hosts',
    descriptionTaglish: 'Facebook at Messenger web/app hosts',
    domains: [
      'facebook.com',
      'fb.com',
      'fbcdn.net',
      'messenger.com',
      'm.me',
    ],
  ),
  'tiktok': FocusSocialPack(
    id: 'tiktok',
    displayName: 'TikTok',
    description: 'TikTok feeds, video CDNs & short links',
    descriptionTaglish: 'TikTok feeds, video CDNs, at short links',
    domains: [
      'tiktok.com',
      'tiktokv.com',
      'tiktokcdn.com',
      'musical.ly',
    ],
  ),
  'instagram': FocusSocialPack(
    id: 'instagram',
    displayName: 'Instagram',
    description: 'Instagram web, reels & media CDNs',
    descriptionTaglish: 'Instagram web, reels, at media CDNs',
    domains: [
      'instagram.com',
      'cdninstagram.com',
      'ig.me',
    ],
  ),
  'x': FocusSocialPack(
    id: 'x',
    displayName: 'X / Twitter',
    description: 'X / Twitter timelines, links & media',
    descriptionTaglish: 'X / Twitter timelines, links, at media',
    domains: [
      'x.com',
      'twitter.com',
      't.co',
      'twimg.com',
    ],
  ),
  'reddit': FocusSocialPack(
    id: 'reddit',
    displayName: 'Reddit',
    description: 'Reddit communities, short links & media',
    descriptionTaglish: 'Reddit communities, short links, at media',
    domains: [
      'reddit.com',
      'redd.it',
      'redditmedia.com',
      'redditstatic.com',
    ],
  ),
  'youtube': FocusSocialPack(
    id: 'youtube',
    displayName: 'YouTube',
    description: 'YouTube videos, Shorts & streaming hosts',
    descriptionTaglish: 'YouTube videos, Shorts, at streaming hosts',
    domains: [
      'youtube.com',
      'youtu.be',
      'googlevideo.com',
      'ytimg.com',
    ],
  ),
};

final RegExp _schemePrefixPattern = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://');
final RegExp _whitespacePattern = RegExp(r'\s');
final RegExp _zeroWidthPattern = RegExp(r'[\u200B-\u200F\u2060\uFEFF\u00AD]');
final RegExp _dnsLabelPattern = RegExp(r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$');
final RegExp _alphaTldPattern = RegExp(r'^[a-z]{2,63}$');
final RegExp _punycodeTldPattern = RegExp(r'^xn--[a-z0-9-]{2,59}$');
final RegExp _ipv4Pattern = RegExp(r'^\d{1,3}(?:\.\d{1,3}){3}$');
final RegExp _digitsOnlyPattern = RegExp(r'^\d{1,5}$');

/// Extracts and normalizes a bare domain from any pasted URL or host input.
///
/// Examples:
/// - `'https://www.TikTok.com/@user/video/123?foo=bar'` -> `'tiktok.com'`
/// - `'m.facebook.com/login'` -> `'facebook.com'`
/// - `'SCATTER88.XYZ:443/'` -> `'scatter88.xyz'`
/// - `'m.me'` -> `'m.me'`
///
/// Returns `null` for empty, malformed, IP literal, `localhost`, single-label,
/// or space-containing inputs.
String? normalizeWebGuardDomain(String raw) {
  var value = raw.replaceAll(_zeroWidthPattern, '').trim();
  if (value.isEmpty) return null;
  if (_whitespacePattern.hasMatch(value)) return null;

  // Strip scheme (https://, http://, etc.) or protocol-relative prefix (//).
  if (_schemePrefixPattern.hasMatch(value)) {
    value = value.replaceFirst(_schemePrefixPattern, '');
  } else if (value.startsWith('//')) {
    value = value.substring(2);
  }

  // Cut path, query, or fragment first so characters like `@` in `/@user` stay ignored.
  final cutIndex = value.indexOf(RegExp(r'[/\\?#]'));
  if (cutIndex >= 0) {
    value = value.substring(0, cutIndex);
  }

  if (value.isEmpty) return null;

  // Reject userinfo / email addresses (`user@host`) and bracketed IPv6 literals.
  if (value.contains('@') || value.startsWith('[') || value.contains(']')) {
    return null;
  }

  // Handle optional `:port` while rejecting IPv6 colons or invalid ports.
  final firstColon = value.indexOf(':');
  if (firstColon >= 0) {
    if (value.indexOf(':', firstColon + 1) >= 0) {
      return null;
    }
    final port = value.substring(firstColon + 1);
    if (port.isEmpty || !_digitsOnlyPattern.hasMatch(port)) {
      return null;
    }
    final parsedPort = int.tryParse(port);
    if (parsedPort == null || parsedPort < 1 || parsedPort > 65535) {
      return null;
    }
    value = value.substring(0, firstColon);
  }

  var host = value.toLowerCase();

  // Strip trailing dots (e.g. FQDN trailing dot `example.com.`).
  while (host.endsWith('.')) {
    host = host.substring(0, host.length - 1);
  }

  if (host.isEmpty || host.startsWith('.') || host.contains('..')) {
    return null;
  }

  // Strip common `www.` / `m.` prefixes only when at least a registrable pair
  // remains (preserves real short domains like `m.me`).
  while (true) {
    if (host.startsWith('www.') && host.substring(4).contains('.')) {
      host = host.substring(4);
    } else if (host.startsWith('m.') && host.substring(2).contains('.')) {
      host = host.substring(2);
    } else {
      break;
    }
  }

  if (host.length < 4 || host.length > 253) return null;
  if (host == 'localhost' || host.endsWith('.localhost')) return null;
  if (_ipv4Pattern.hasMatch(host)) return null;

  final labels = host.split('.');
  if (labels.length < 2) return null;

  for (final label in labels) {
    if (label.isEmpty || label.length > 63 || !_dnsLabelPattern.hasMatch(label)) {
      return null;
    }
  }

  final tld = labels.last;
  if (!_alphaTldPattern.hasMatch(tld) && !_punycodeTldPattern.hasMatch(tld)) {
    return null;
  }

  return host;
}

/// Returns `true` when [host] equals [ruleDomain] or is a subdomain of it
/// (`sub.ruleDomain`), ignoring case and trailing dots.
bool matchesBlockedDomain(String host, String ruleDomain) {
  var cleanHost = host.trim().toLowerCase();
  var cleanRule = ruleDomain.trim().toLowerCase();
  while (cleanHost.endsWith('.')) {
    cleanHost = cleanHost.substring(0, cleanHost.length - 1);
  }
  while (cleanRule.endsWith('.')) {
    cleanRule = cleanRule.substring(0, cleanRule.length - 1);
  }
  if (cleanHost.isEmpty || cleanRule.isEmpty) return false;
  return cleanHost == cleanRule || cleanHost.endsWith('.$cleanRule');
}

/// Flattens all enabled focus pack domains into a deduplicated list.
List<String> computeFocusDomains(Set<String> focusSocialIds) {
  if (focusSocialIds.isEmpty) return const [];
  final result = <String>{};
  for (final id in focusSocialIds) {
    final pack = kFocusSocialPacks[id.trim().toLowerCase()];
    if (pack != null) {
      result.addAll(pack.domains);
    }
  }
  return List<String>.unmodifiable(result);
}

/// Counts total active domain & heuristic rules enabled in Web Guard.
int totalActiveRuleCount({
  required List<WebGuardRule> customRules,
  required WebGuardSettings settings,
  WebGuardStatus? status,
}) {
  final domains = <String>{};
  for (final rule in customRules) {
    final norm = normalizeWebGuardDomain(rule.domain) ?? rule.domain.trim().toLowerCase();
    if (norm.isNotEmpty) domains.add(norm);
  }
  if (settings.blockGamblingPack) {
    domains.addAll(kGamblingPresetDomains);
  }
  domains.addAll(computeFocusDomains(settings.focusSocialIds));
  var total = domains.length + (settings.blockScamDgaPack ? 1 : 0);
  if (settings.blockAutoInstallPack) {
    total += (status != null && status.autoInstallRuleCount > 0)
        ? status.autoInstallRuleCount
        : 141;
  }
  if (settings.blockMalvertisingPack) {
    total += (status != null && status.malvertisingRuleCount > 0)
        ? status.malvertisingRuleCount
        : 219;
  }
  if (settings.blockAdsTrackersPack && (status?.fullAdBlockAvailable == true)) {
    total += status!.adsFullRuleCount;
  }
  return total;
}

/// Big-tech, social, CDN, and e-commerce parent roots that serve ads/trackers
/// on dedicated subdomains (e.g. `adservice.google.com`, `an.facebook.com`,
/// `ads.tiktok.com`, `ads.shopee.ph`). These must NOT be suffix-allowlisted
/// globally so ad-blocker rules can block their ad subdomains while native
/// exact-host anti-breakage keeps the core apps & sites working cleanly.
const Set<String> kAdBearingParentDomains = {
  'google.com',
  'microsoft.com',
  'live.com',
  'office.com',
  'office365.com',
  'apple.com',
  'icloud.com',
  'facebook.com',
  'instagram.com',
  'meta.com',
  'tiktok.com',
  'youtube.com',
  'youtu.be',
  'amazon.com',
  'temu.com',
  'reddit.com',
  'linkedin.com',
  'x.com',
  'twitter.com',
  'netflix.com',
  'spotify.com',
  'shopee.ph',
  'lazada.com.ph',
  'grab.com',
  'foodpanda.ph',
};

/// Builds the effective native allowlist by combining Guardia's verified
/// official PH banks, e-wallets, telcos, couriers & government domains
/// (excluding ad-bearing big-tech/social parent roots and any domain explicitly
/// blocked by user custom rules or enabled Focus packs) with the user's
/// explicit allowlist (which always takes highest precedence).
List<String> buildEffectiveWebGuardAllowlist({
  required Iterable<String> userAllowlist,
  required Iterable<String> officialDomains,
  Iterable<String> customBlockedDomains = const [],
  Iterable<String> focusBlockedDomains = const [],
}) {
  final explicitBlocks = <String>{};
  for (final raw in customBlockedDomains) {
    final norm = normalizeWebGuardDomain(raw) ?? raw.trim().toLowerCase();
    if (norm.isNotEmpty) explicitBlocks.add(norm);
  }
  for (final raw in focusBlockedDomains) {
    final norm = normalizeWebGuardDomain(raw) ?? raw.trim().toLowerCase();
    if (norm.isNotEmpty) explicitBlocks.add(norm);
  }

  final merged = <String>{};
  for (final raw in officialDomains) {
    final clean = raw.trim().toLowerCase();
    if (clean.isEmpty) continue;
    // Never suffix-allowlist big-tech/social/e-commerce roots that host ad subdomains.
    if (kAdBearingParentDomains.contains(clean)) continue;
    final blockedByUser = explicitBlocks.any(
      (b) => matchesBlockedDomain(clean, b) || matchesBlockedDomain(b, clean),
    );
    if (!blockedByUser) {
      merged.add(clean);
    }
  }
  for (final raw in userAllowlist) {
    final norm = normalizeWebGuardDomain(raw) ?? raw.trim().toLowerCase();
    if (norm.isNotEmpty) {
      merged.add(norm);
    }
  }
  return List<String>.unmodifiable(merged);
}
