import 'package:flutter/foundation.dart';

import 'call_block_models.dart';
import 'scam_models.dart';
import 'web_guard_models.dart';

/// Origin module of a unified Guardia security alert.
enum AlertSourceType {
  sms,
  callBlock,
  deepfake,
  webGuard,
  scan,
}

/// Visual & badge severity tier for a unified Guardia alert.
enum AlertSeverity {
  high,
  medium,
  info,
}

/// Persisted offline record of an incoming SMS flagged by native `SmsReceiver`.
@immutable
class NativeSmsAlertRecord {
  const NativeSmsAlertRecord({
    required this.id,
    required this.sender,
    String? displaySender,
    required this.body,
    required this.timestamp,
    required this.score,
    required this.level,
    this.reasons = const <String>[],
  }) : displaySender = (displaySender == null || displaySender == '')
            ? sender
            : displaySender;

  final String id;
  final String sender;
  final String displaySender;
  final String body;
  final DateTime timestamp;
  final int score;

  /// One of `'high'`, `'medium'`, or `'low'`.
  final String level;
  final List<String> reasons;

  factory NativeSmsAlertRecord.fromMap(Map<Object?, Object?> map) {
    final tsRaw = map['timestamp'] ?? map['timestampMs'];
    final DateTime ts;
    if (tsRaw is num) {
      ts = DateTime.fromMillisecondsSinceEpoch(tsRaw.toInt());
    } else if (tsRaw is String) {
      ts = DateTime.tryParse(tsRaw) ?? DateTime.now();
    } else {
      ts = DateTime.now();
    }

    final sender = (map['sender'] as String? ?? 'Unknown').trim();
    final safeSender = sender.isEmpty ? 'Unknown' : sender;
    final rawDisplay = (map['displaySender'] as String?)?.trim() ??
        (map['contactName'] as String?)?.trim();
    final displaySender =
        (rawDisplay == null || rawDisplay.isEmpty) ? safeSender : rawDisplay;
    final body = (map['body'] as String? ?? '').trim();
    final score = (map['score'] as num?)?.toInt() ?? 0;

    final rawLevel = (map['level'] as String? ?? '').trim().toLowerCase();
    final level = (rawLevel == 'high' || rawLevel == 'medium' || rawLevel == 'low')
        ? rawLevel
        : (score >= 50
            ? 'high'
            : (score >= 20 ? 'medium' : 'low'));

    final rawReasons = map['reasons'] ?? map['topReasons'];
    final reasons = <String>[];
    if (rawReasons is List) {
      for (final item in rawReasons) {
        final s = item?.toString().trim() ?? '';
        if (s.isNotEmpty) reasons.add(s);
      }
    }

    final rawId = (map['id'] as String?)?.trim();
    final id = (rawId != null && rawId.isNotEmpty)
        ? rawId
        : 'sms_${ts.millisecondsSinceEpoch}_${(safeSender.hashCode ^ body.hashCode) & 0x7FFFFFFF}';

    return NativeSmsAlertRecord(
      id: id,
      sender: safeSender,
      displaySender: displaySender,
      body: body,
      timestamp: ts,
      score: score.clamp(0, 100),
      level: level,
      reasons: List<String>.unmodifiable(reasons),
    );
  }

  factory NativeSmsAlertRecord.fromJson(Map<String, dynamic> json) =>
      NativeSmsAlertRecord.fromMap(json);

  Map<String, dynamic> toMap() => {
        'id': id,
        'sender': sender,
        'displaySender': displaySender,
        'body': body,
        'timestamp': timestamp.millisecondsSinceEpoch,
        'score': score,
        'level': level,
        'reasons': reasons,
      };

  Map<String, dynamic> toJson() => toMap();
}

/// Unified security alert item surfaced in Guardia's Alerts hub & unread bell.
@immutable
class GuardiaAlertItem {
  const GuardiaAlertItem({
    required this.id,
    required this.source,
    required this.severity,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.timestamp,
    this.countsTowardUnread = true,
    this.analysisResult,
    this.callGuardEntry,
    this.blockedCall,
    this.webGuardLog,
    this.smsAlert,
  });

  final String id;
  final AlertSourceType source;
  final AlertSeverity severity;
  final String title;
  final String subtitle;
  final String badgeText;
  final DateTime timestamp;

  /// Whether this alert increments the header bell unread counter.
  /// Routine Web Guard tracker/focus/custom logs keep this `false` so they stay
  /// inspectable under the Web filter without flooding the badge.
  final bool countsTowardUnread;

  final AnalysisResult? analysisResult;
  final CallGuardHistoryEntry? callGuardEntry;
  final BlockedCallLogEntry? blockedCall;
  final WebGuardLogEntry? webGuardLog;
  final NativeSmsAlertRecord? smsAlert;
}

const int _kSmsScanDedupWindowMs = 30 * 1000;

String _normalizeAlertBody(String raw) =>
    raw.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();

String _compactPreview(String raw, {int maxChars = 120}) {
  final compact = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (compact.length <= maxChars) return compact;
  return '${compact.substring(0, maxChars - 3)}...';
}

/// Pure aggregator that merges Guardia's offline protection streams into a
/// single reverse-chronological security alerts feed.
///
/// Included sources:
/// - Flagged text/link scans (`AnalysisResult` with `high` or `medium` risk)
/// - Flagged Deepfake Guard sessions/photos (`deepfake_alert` or `caution`)
/// - Native flagged SMS alerts (`NativeSmsAlertRecord`), deduplicated against
///   scan history when normalized message body matches within ±30 seconds
/// - Blocked calls (`BlockedCallLogEntry` with `wasBlocked == true`)
/// - Web Guard logs (`WebGuardLogEntry`), where security threats (`scam_dga`,
///   `malvertising`, `auto_install`, `gambling`) are `high`/`medium` and count
///   toward unread, while routine `ad_tracker`/`focus`/`custom` blocks are
///   `AlertSeverity.info` with `countsTowardUnread: false`.
List<GuardiaAlertItem> buildUnifiedAlerts({
  List<AnalysisResult> scanHistory = const [],
  List<CallGuardHistoryEntry> callGuardHistory = const [],
  List<NativeSmsAlertRecord> smsAlerts = const [],
  List<BlockedCallLogEntry> blockedCalls = const [],
  List<WebGuardLogEntry> webGuardLogs = const [],
  bool isTaglish = false,
}) {
  final items = <GuardiaAlertItem>[];
  final flaggedScansForDedup = <({String normBody, DateTime at})>[];

  // 1. Flagged Scam Scans (High & Medium only)
  for (final result in scanHistory) {
    if (result.riskLevel != RiskLevel.high &&
        result.riskLevel != RiskLevel.medium) {
      continue;
    }
    final normBody = _normalizeAlertBody(result.originalText);
    if (normBody.isNotEmpty) {
      flaggedScansForDedup.add((normBody: normBody, at: result.analyzedAt));
    }

    final isHigh = result.riskLevel == RiskLevel.high;
    final brand = result.detectedBrand?.trim() ?? '';
    final String title;
    if (brand.isNotEmpty) {
      title = isHigh
          ? (isTaglish ? 'Mataas na panganib · $brand' : 'High scam risk · $brand')
          : (isTaglish ? 'Kahina-hinala · $brand' : 'Suspicious · $brand');
    } else if (result.flags.isNotEmpty &&
        result.flags.first.title.trim().isNotEmpty) {
      title = result.flags.first.title.trim();
    } else {
      title = isHigh
          ? (isTaglish ? 'Mataas ang panganib sa text' : 'High scam risk message')
          : (isTaglish ? 'Kahina-hinalang text' : 'Suspicious message');
    }

    final subtitle = result.previewSnippet.isNotEmpty
        ? result.previewSnippet
        : (result.flags.isNotEmpty ? result.flags.first.explanation : '');

    items.add(
      GuardiaAlertItem(
        id: 'scan_${result.id.isNotEmpty ? result.id : result.analyzedAt.microsecondsSinceEpoch}',
        source: AlertSourceType.scan,
        severity: isHigh ? AlertSeverity.high : AlertSeverity.medium,
        title: title,
        subtitle: subtitle,
        badgeText: '${result.score}/100',
        timestamp: result.analyzedAt,
        countsTowardUnread: true,
        analysisResult: result,
      ),
    );
  }

  // 2. Native SMS Alerts (deduplicated against flagged scan history within 30s)
  final seenSmsIds = <String>{};
  for (final alert in smsAlerts) {
    final normLevel = alert.level.trim().toLowerCase();
    if (normLevel == 'low' && alert.score < 20) continue;
    if (alert.id.isNotEmpty && !seenSmsIds.add(alert.id)) continue;

    final normSmsBody = _normalizeAlertBody(alert.body);
    var duplicatedByScan = false;
    if (normSmsBody.isNotEmpty) {
      for (final scan in flaggedScansForDedup) {
        if (scan.normBody == normSmsBody &&
            (scan.at.difference(alert.timestamp).inMilliseconds).abs() <=
                _kSmsScanDedupWindowMs) {
          duplicatedByScan = true;
          break;
        }
      }
    }
    if (duplicatedByScan) continue;

    final isHigh = normLevel == 'high' || alert.score >= 50;
    final senderLabel = alert.displaySender.trim().isNotEmpty
        ? alert.displaySender.trim()
        : alert.sender.trim();
    final title = isHigh
        ? (isTaglish
            ? 'Scam SMS mula kay $senderLabel'
            : 'Scam SMS from $senderLabel')
        : (isTaglish
            ? 'Kahina-hinalang SMS · $senderLabel'
            : 'Suspicious SMS · $senderLabel');
    final preview = _compactPreview(alert.body);
    final subtitle = preview.isNotEmpty
        ? preview
        : (alert.reasons.isNotEmpty
            ? alert.reasons.join(' · ')
            : (isTaglish
                ? 'Na-flag ng Guardia SMS Guard offline'
                : 'Flagged offline by Guardia SMS Guard'));

    items.add(
      GuardiaAlertItem(
        id: 'sms_${alert.id.isNotEmpty ? alert.id : alert.timestamp.microsecondsSinceEpoch}',
        source: AlertSourceType.sms,
        severity: isHigh ? AlertSeverity.high : AlertSeverity.medium,
        title: title,
        subtitle: subtitle,
        badgeText: '${alert.score}/100',
        timestamp: alert.timestamp,
        countsTowardUnread: true,
        smsAlert: alert,
      ),
    );
  }

  // 3. Flagged Deepfake / Call Guard entries
  for (final entry in callGuardHistory) {
    if (entry.verdict != 'deepfake_alert' && entry.verdict != 'caution') {
      continue;
    }
    final isHigh = entry.verdict == 'deepfake_alert';
    final title = entry.isLiveCall
        ? (isHigh
            ? (isTaglish
                ? 'Posibleng Deepfake sa Video Call'
                : 'Deepfake alert on video call')
            : (isTaglish
                ? 'Kahina-hinalang mukha sa video call'
                : 'Suspicious face on video call'))
        : (isHigh
            ? (isTaglish
                ? 'Posibleng AI / Deepfake sa larawan'
                : 'Deepfake detected in photo')
            : (isTaglish
                ? 'May AI signal sa larawan'
                : 'Suspicious AI signals in photo'));

    final subtitle = entry.isLiveCall
        ? (isTaglish
            ? '${entry.framesAnalyzed} frames na-scan · ${entry.syntheticPercent}% synthetic signal'
            : '${entry.framesAnalyzed} frames scanned · ${entry.syntheticPercent}% synthetic signal')
        : (isTaglish
            ? 'Photo scan · ${entry.syntheticPercent}% synthetic signal'
            : 'Photo scan · ${entry.syntheticPercent}% synthetic signal');

    items.add(
      GuardiaAlertItem(
        id: 'deepfake_${entry.id.isNotEmpty ? entry.id : entry.timestamp.microsecondsSinceEpoch}',
        source: AlertSourceType.deepfake,
        severity: isHigh ? AlertSeverity.high : AlertSeverity.medium,
        title: title,
        subtitle: subtitle,
        badgeText: '${entry.syntheticPercent}% AI',
        timestamp: entry.timestamp,
        countsTowardUnread: true,
        callGuardEntry: entry,
      ),
    );
  }

  // 4. Blocked Calls (wasBlocked == true only)
  for (final call in blockedCalls) {
    if (!call.wasBlocked) continue;
    final contact = call.contactName?.trim() ?? '';
    final caller = contact.isNotEmpty ? '$contact (${call.number})' : call.number;
    final reasonLower = call.reason.toLowerCase();
    final isHigh = reasonLower.contains('blocklist') ||
        reasonLower.contains('prefix') ||
        reasonLower.contains('scam');

    items.add(
      GuardiaAlertItem(
        id: 'call_${call.id.isNotEmpty ? call.id : call.timestamp.microsecondsSinceEpoch}',
        source: AlertSourceType.callBlock,
        severity: isHigh ? AlertSeverity.high : AlertSeverity.medium,
        title: isTaglish ? 'Na-block na tawag · $caller' : 'Blocked call · $caller',
        subtitle: call.reason.trim().isNotEmpty
            ? call.reason.trim()
            : (isTaglish
                ? 'Hinarang ng CallBlock offline'
                : 'Blocked offline by CallBlock'),
        badgeText: 'Blocked',
        timestamp: call.timestamp,
        countsTowardUnread: true,
        blockedCall: call,
      ),
    );
  }

  // 5. Web Guard Blocked Logs (security threats vs routine blocks)
  final seenWebIds = <String>{};
  for (var i = 0; i < webGuardLogs.length; i++) {
    final log = webGuardLogs[i];
    if (log.domain.trim().isEmpty) continue;
    final reason = log.reason.trim().toLowerCase();
    final stableId =
        'web_${log.timestamp.millisecondsSinceEpoch}_${log.domain}_$reason';
    if (!seenWebIds.add(stableId)) continue;
    final vendorPrefix = log.vendor.trim().isNotEmpty ? '${log.vendor.trim()} · ' : '';

    final AlertSeverity severity;
    final bool countsTowardUnread;
    final String badgeText;
    final String subtitle;

    switch (reason) {
      case 'scam_dga':
        severity = AlertSeverity.high;
        countsTowardUnread = true;
        badgeText = 'Scam Domain';
        subtitle = isTaglish
            ? 'Hinarang na kahina-hinalang scam o phishing domain'
            : 'Blocked suspected scam or phishing domain';
      case 'malvertising':
        severity = AlertSeverity.high;
        countsTowardUnread = true;
        badgeText = 'Malvertising';
        subtitle =
            '$vendorPrefix${isTaglish ? 'Hinarang na malvertising redirect' : 'Blocked malvertising redirect'}';
      case 'auto_install':
        severity = AlertSeverity.high;
        countsTowardUnread = true;
        badgeText = 'Auto-Install';
        subtitle =
            '$vendorPrefix${isTaglish ? 'Hinarang na silent app installer' : 'Blocked silent app installer'}';
      case 'gambling':
        severity = AlertSeverity.medium;
        countsTowardUnread = true;
        badgeText = isTaglish ? 'Sugal' : 'Gambling';
        subtitle = isTaglish
            ? 'Hinarang na sugal / scatter domain'
            : 'Blocked gambling / scatter domain';
      case 'ad_tracker':
        severity = AlertSeverity.info;
        countsTowardUnread = false;
        badgeText = 'Tracker';
        subtitle =
            '$vendorPrefix${isTaglish ? 'Hinarang na ad tracker' : 'Blocked ad tracker'}';
      case 'focus':
        severity = AlertSeverity.info;
        countsTowardUnread = false;
        badgeText = 'Focus';
        subtitle = isTaglish
            ? 'Hinarang ng Focus Blocker'
            : 'Blocked by Focus Blocker';
      case 'custom':
      default:
        severity = AlertSeverity.info;
        countsTowardUnread = false;
        badgeText = 'Blocked';
        subtitle = isTaglish
            ? 'Hinarang ng custom rule mo'
            : 'Blocked by your custom rule';
    }

    items.add(
      GuardiaAlertItem(
        id: 'web_${log.timestamp.millisecondsSinceEpoch}_${log.domain}_$reason',
        source: AlertSourceType.webGuard,
        severity: severity,
        title: log.domain,
        subtitle: subtitle,
        badgeText: badgeText,
        timestamp: log.timestamp,
        countsTowardUnread: countsTowardUnread,
        webGuardLog: log,
      ),
    );
  }

  items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
  return List<GuardiaAlertItem>.unmodifiable(items);
}

/// Counts unread actionable alerts ([GuardiaAlertItem.countsTowardUnread])
/// newer than [lastSeenAt] (or all unread-eligible alerts when [lastSeenAt] is null).
int countUnreadAlerts(
  List<GuardiaAlertItem> alerts, {
  DateTime? lastSeenAt,
}) {
  var count = 0;
  for (final item in alerts) {
    if (!item.countsTowardUnread) continue;
    if (lastSeenAt == null || item.timestamp.isAfter(lastSeenAt)) {
      count++;
    }
  }
  return count;
}
