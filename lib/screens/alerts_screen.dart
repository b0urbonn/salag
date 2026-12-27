// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n/app_strings.dart';
import '../core/models/alert_models.dart';
import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Unified **Alerts Center** reachable from the Home upper-right notification
/// bell. Consolidates flagged SMS alerts, blocked calls, Deepfake detections,
/// Web Guard blocks, and flagged text/link scans with read/unread tracking and
/// 1-tap inspection.
class AlertsScreen extends StatefulWidget {
  const AlertsScreen({
    super.key,
    required this.settings,
    required this.alerts,
    required this.seenWatermarkMs,
    required this.readAlertIds,
    required this.onInspectAlert,
    required this.onMarkAllRead,
    this.onRefresh,
  });

  final AppSettings settings;
  final List<GuardiaAlertItem> alerts;
  final int seenWatermarkMs;
  final Set<String> readAlertIds;
  final ValueChanged<GuardiaAlertItem> onInspectAlert;
  final VoidCallback onMarkAllRead;
  final Future<void> Function()? onRefresh;

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

enum _AlertFilter { all, sms, calls, deepfake, web, scans }

class _AlertsScreenState extends State<AlertsScreen> {
  _AlertFilter _filter = _AlertFilter.all;

  bool _isUnread(GuardiaAlertItem item) {
    if (!item.countsTowardUnread) return false;
    final ts = item.timestamp.millisecondsSinceEpoch;
    return ts > widget.seenWatermarkMs &&
        !widget.readAlertIds.contains(item.id);
  }

  List<GuardiaAlertItem> _filteredAlerts() {
    return switch (_filter) {
      _AlertFilter.all => widget.alerts,
      _AlertFilter.sms =>
        widget.alerts
            .where((a) => a.source == AlertSourceType.sms)
            .toList(growable: false),
      _AlertFilter.calls =>
        widget.alerts
            .where((a) => a.source == AlertSourceType.callBlock)
            .toList(growable: false),
      _AlertFilter.deepfake =>
        widget.alerts
            .where((a) => a.source == AlertSourceType.deepfake)
            .toList(growable: false),
      _AlertFilter.web =>
        widget.alerts
            .where((a) => a.source == AlertSourceType.webGuard)
            .toList(growable: false),
      _AlertFilter.scans =>
        widget.alerts
            .where((a) => a.source == AlertSourceType.scan)
            .toList(growable: false),
    };
  }

  String _formatRelativeTime(DateTime ts, bool isTl) {
    final diff = DateTime.now().difference(ts);
    if (diff.inSeconds < 60) return isTl ? 'Ngayon lang' : 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${ts.month}/${ts.day}';
  }

  ({String iconName, GuardiaTone tone, String sourceTag}) _visualsFor(
    GuardiaAlertItem item,
    bool isTl,
  ) {
    final tone = switch (item.severity) {
      AlertSeverity.high => GuardiaTone.danger,
      AlertSeverity.medium => GuardiaTone.warning,
      AlertSeverity.info => GuardiaTone.brand,
    };
    return switch (item.source) {
      AlertSourceType.sms => (
        iconName: 'message-square',
        tone: tone,
        sourceTag: 'SMS',
      ),
      AlertSourceType.callBlock => (
        iconName: 'phone-off',
        tone: tone,
        sourceTag: isTl ? 'Tawag' : 'Call',
      ),
      AlertSourceType.deepfake => (
        iconName: 'video',
        tone: tone,
        sourceTag: 'Deepfake',
      ),
      AlertSourceType.webGuard => (
        iconName: 'globe',
        tone: tone,
        sourceTag: 'Web Guard',
      ),
      AlertSourceType.scan => (
        iconName: 'shield-alert',
        tone: tone,
        sourceTag: isTl ? 'Suri' : 'Scan',
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(widget.settings.language);
    final isTl = strings.isTaglish;
    final haptics = widget.settings.hapticsEnabled;

    final allAlerts = widget.alerts;
    final unreadCount = allAlerts.where(_isUnread).length;
    final visible = _filteredAlerts();

    int countFor(AlertSourceType src) =>
        allAlerts.where((a) => a.source == src).length;
    bool hasUnreadFor(AlertSourceType src) =>
        allAlerts.any((a) => a.source == src && _isUnread(a));

    final subtitleText = unreadCount > 0
        ? (isTl
              ? '$unreadCount hindi pa nababasa · ${allAlerts.length} lahat'
              : '$unreadCount unread · ${allAlerts.length} total')
        : (isTl
              ? '${allAlerts.length} lokal na alerto sa device'
              : '${allAlerts.length} local alerts on device');

    Widget listContent;
    if (visible.isEmpty) {
      listContent = Padding(
        padding: const EdgeInsets.only(top: 16),
        child: GuardiaEmptyState(
          iconName: 'bell',
          title: _filter == _AlertFilter.all
              ? strings.noAlertsTitle
              : (isTl
                    ? 'Walang alerto sa kategoryang ito'
                    : 'No alerts in this category'),
          description: strings.noAlertsBody,
          tone: GuardiaTone.success,
        ),
      );
    } else {
      listContent = SurfaceCard(
        padding: EdgeInsets.zero,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              for (var i = 0; i < visible.length; i++) ...[
                if (i > 0) Divider(height: 1, indent: 64, color: palette.line),
                _buildAlertRow(visible[i], palette, isTl, haptics),
              ],
            ],
          ),
        ),
      );
    }

    final body = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        18,
        10,
        18,
        MediaQuery.paddingOf(context).bottom + 28,
      ),
      children: [
        // Filter chips strip
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              GuardiaFilterChip(
                iconName: 'bell',
                label: isTl ? 'Lahat' : 'All',
                count: allAlerts.length,
                alert: unreadCount > 0,
                selected: _filter == _AlertFilter.all,
                hapticsEnabled: haptics,
                onTap: () => setState(() => _filter = _AlertFilter.all),
              ),
              const SizedBox(width: 8),
              GuardiaFilterChip(
                iconName: 'message-square',
                label: 'SMS',
                count: countFor(AlertSourceType.sms),
                alert: hasUnreadFor(AlertSourceType.sms),
                selected: _filter == _AlertFilter.sms,
                hapticsEnabled: haptics,
                onTap: () => setState(() => _filter = _AlertFilter.sms),
              ),
              const SizedBox(width: 8),
              GuardiaFilterChip(
                iconName: 'phone-off',
                label: isTl ? 'Tawag' : 'Calls',
                count: countFor(AlertSourceType.callBlock),
                alert: hasUnreadFor(AlertSourceType.callBlock),
                selected: _filter == _AlertFilter.calls,
                hapticsEnabled: haptics,
                onTap: () => setState(() => _filter = _AlertFilter.calls),
              ),
              const SizedBox(width: 8),
              GuardiaFilterChip(
                iconName: 'video',
                label: 'Deepfake',
                count: countFor(AlertSourceType.deepfake),
                alert: hasUnreadFor(AlertSourceType.deepfake),
                selected: _filter == _AlertFilter.deepfake,
                hapticsEnabled: haptics,
                onTap: () => setState(() => _filter = _AlertFilter.deepfake),
              ),
              const SizedBox(width: 8),
              GuardiaFilterChip(
                iconName: 'globe',
                label: 'Web',
                count: countFor(AlertSourceType.webGuard),
                alert: hasUnreadFor(AlertSourceType.webGuard),
                selected: _filter == _AlertFilter.web,
                hapticsEnabled: haptics,
                onTap: () => setState(() => _filter = _AlertFilter.web),
              ),
              const SizedBox(width: 8),
              GuardiaFilterChip(
                iconName: 'shield-alert',
                label: isTl ? 'Suri' : 'Scans',
                count: countFor(AlertSourceType.scan),
                alert: hasUnreadFor(AlertSourceType.scan),
                selected: _filter == _AlertFilter.scans,
                hapticsEnabled: haptics,
                onTap: () => setState(() => _filter = _AlertFilter.scans),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        StaggeredBlurReveal(index: 0, child: listContent),
      ],
    );

    final isLargeText = MediaQuery.textScalerOf(context).scale(14) > 19;
    final markAllReadButton = unreadCount > 0
        ? SpringButton(
            onPressed: () {
              if (haptics) HapticFeedback.selectionClick();
              widget.onMarkAllRead();
            },
            borderRadius: AppRadius.borderPill,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: palette.tint,
                borderRadius: AppRadius.borderPill,
                border: Border.all(color: palette.line),
              ),
              child: Text(
                strings.markAllRead,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.label.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
            ),
          )
        : null;

    return Scaffold(
      backgroundColor: palette.canvas,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 16, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            tooltip: isTl ? 'Bumalik' : 'Back',
                            onPressed: () {
                              if (haptics) HapticFeedback.selectionClick();
                              Navigator.of(context).pop();
                            },
                            icon: PixelIcon(
                              'arrow-right',
                              size: 20,
                              color: palette.ink,
                              flipX: true,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.alertsTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.h2.copyWith(
                                    fontSize: 20,
                                    color: palette.ink,
                                  ),
                                ),
                                Text(
                                  subtitleText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.meta.copyWith(
                                    fontSize: 12.5,
                                    color: palette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (markAllReadButton != null && !isLargeText) ...[
                            const SizedBox(width: 8),
                            Flexible(flex: 0, child: markAllReadButton),
                          ],
                        ],
                      ),
                      if (markAllReadButton != null && isLargeText) ...[
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: markAllReadButton,
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: widget.onRefresh != null
                      ? RefreshIndicator(
                          onRefresh: widget.onRefresh!,
                          child: body,
                        )
                      : body,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAlertRow(
    GuardiaAlertItem item,
    AppPalette palette,
    bool isTl,
    bool haptics,
  ) {
    final unread = _isUnread(item);
    final visuals = _visualsFor(item, isTl);
    final badgeFg = switch (item.severity) {
      AlertSeverity.high => palette.riskHigh,
      AlertSeverity.medium => palette.riskMedium,
      AlertSeverity.info => palette.inkSoft,
    };
    final badgeBg = switch (item.severity) {
      AlertSeverity.high => palette.riskHighTint,
      AlertSeverity.medium => palette.riskMediumTint,
      AlertSeverity.info => palette.tint,
    };

    return InkWell(
      onTap: () {
        if (haptics) HapticFeedback.selectionClick();
        widget.onInspectAlert(item);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                TintedIconBadge(
                  iconName: visuals.iconName,
                  size: 38,
                  iconSize: 18,
                  radius: 11,
                  tone: visuals.tone,
                ),
                if (unread)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: palette.riskHigh,
                        shape: BoxShape.circle,
                        border: Border.all(color: palette.surface, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.label.copyWith(
                            fontSize: 14,
                            fontWeight: unread
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: palette.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _formatRelativeTime(item.timestamp, isTl),
                        style: AppTypography.monoSmall.copyWith(
                          fontSize: 11,
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                  if (item.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      item.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.meta.copyWith(
                        fontSize: 12.5,
                        color: palette.muted,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: palette.tint,
                          borderRadius: AppRadius.borderPill,
                        ),
                        child: Text(
                          visuals.sourceTag,
                          style: AppTypography.monoSmall.copyWith(
                            fontSize: 10.5,
                            color: palette.inkSoft,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (item.badgeText.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: AppRadius.borderPill,
                          ),
                          child: Text(
                            item.badgeText,
                            style: AppTypography.monoSmall.copyWith(
                              fontSize: 10.5,
                              color: badgeFg,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: PixelIcon('chevron-right', size: 15, color: palette.muted),
            ),
          ],
        ),
      ),
    );
  }
}
