// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/models/web_guard_models.dart';
import '../../core/pro/pro_entitlement.dart';
import '../../theme/app_tokens.dart';
import '../guardia_ui_kit.dart';
import '../info_tip_button.dart';
import '../pixel_icon.dart';
import '../spring_button.dart';
import '../surface_card.dart';

/// Compact quick-pause & live DNS self-test bar shown when Web Guard is running.
class WebGuardQuickControlsBar extends StatelessWidget {
  const WebGuardQuickControlsBar({
    super.key,
    required this.status,
    required this.isTaglish,
    required this.isTestingDns,
    required this.hapticsEnabled,
    required this.onPauseMinutes,
    required this.onResumeNow,
    required this.onRunDnsSelfTest,
  });

  final WebGuardStatus status;
  final bool isTaglish;
  final bool isTestingDns;
  final bool hapticsEnabled;
  final ValueChanged<int> onPauseMinutes;
  final VoidCallback onResumeNow;
  final VoidCallback onRunDnsSelfTest;

  String _formatClock(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final isPaused = status.isPaused;
    final until = status.pauseUntil;

    if (isPaused) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFBBF24).withValues(alpha: 0.16),
          borderRadius: AppRadius.borderMd,
          border: Border.all(
            color: const Color(0xFFFBBF24).withValues(alpha: 0.55),
            width: 0.9,
          ),
        ),
        child: Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const PixelIcon(
                  'clock',
                  size: 16,
                  color: Color(0xFFFBBF24),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    until != null
                        ? (isTaglish
                            ? 'Naka-pause hanggang ${_formatClock(until)}'
                            : 'Paused until ${_formatClock(until)}')
                        : (isTaglish ? 'Pansamantalang naka-pause' : 'Temporarily paused'),
                    style: AppTypography.label.copyWith(
                      fontSize: 13,
                      color: GuardiaHeroCanopy.ink,
                    ),
                  ),
                ),
              ],
            ),
            SpringButton(
              onPressed: onResumeNow,
              haptic: hapticsEnabled,
              borderRadius: AppRadius.borderPill,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: const BoxDecoration(
                  color: Color(0xFF0F8A5F),
                  borderRadius: AppRadius.borderPill,
                ),
                child: Text(
                  isTaglish ? 'I-resume' : 'Resume now',
                  style: AppTypography.label.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _CanopyPillAction(
          iconName: 'clock',
          label: isTaglish ? 'Pause 5m' : 'Pause 5m',
          hapticsEnabled: hapticsEnabled,
          onTap: () => onPauseMinutes(5),
        ),
        _CanopyPillAction(
          iconName: 'clock',
          label: isTaglish ? 'Pause 15m' : 'Pause 15m',
          hapticsEnabled: hapticsEnabled,
          onTap: () => onPauseMinutes(15),
        ),
        _CanopyPillAction(
          iconName: 'shield-search',
          label: isTestingDns
              ? (isTaglish ? 'Sinusuri...' : 'Checking...')
              : (isTaglish ? 'Subukan DNS' : 'Test Shield'),
          hapticsEnabled: hapticsEnabled,
          onTap: isTestingDns ? null : onRunDnsSelfTest,
        ),
      ],
    );
  }
}

class _CanopyPillAction extends StatelessWidget {
  const _CanopyPillAction({
    required this.iconName,
    required this.label,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final String iconName;
  final String label;
  final bool hapticsEnabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderPill,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: GuardiaHeroCanopy.glassFill,
          borderRadius: AppRadius.borderPill,
          border: Border.all(
            color: GuardiaHeroCanopy.glassBorder,
            width: 0.85,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelIcon(iconName, size: 13.5, color: GuardiaHeroCanopy.ink),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTypography.label.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: GuardiaHeroCanopy.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Inline DNS self-test result banner catching Android Private DNS bypasses.
class WebGuardDnsSelfTestBanner extends StatelessWidget {
  const WebGuardDnsSelfTestBanner({
    super.key,
    required this.result,
    required this.isTaglish,
    required this.onOpenNetworkSettings,
    required this.onDismiss,
  });

  final WebGuardDnsSelfTestResult result;
  final bool isTaglish;
  final VoidCallback onOpenNetworkSettings;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (tone, iconName, title, shortSub, infoDetails) = switch (result.status) {
      'active' => (
          GuardiaTone.success,
          'check-circle',
          isTaglish ? 'Aktibo ang DNS Shield' : 'DNS Shield active',
          result.queriesIntercepted > 0
              ? '${result.activeRuleCount} rules · ${result.queriesIntercepted} queries filtered'
              : (result.privateDnsMode == 'opportunistic'
                  ? '${result.activeRuleCount} rules · Private DNS: Auto'
                  : '${result.activeRuleCount} rules'),
          [
            isTaglish
                ? '${result.activeRuleCount} aktibong rules ang gumagana sa lahat ng browser at apps (${result.queriesIntercepted} queries na-filter). Kung lumulusot pa rin sa Chrome, i-off ang "Use secure DNS" sa Chrome Settings.'
                : '${result.activeRuleCount} active rules are filtering across browsers & apps (${result.queriesIntercepted} queries filtered). If Chrome bypasses rules, disable "Use secure DNS" in Chrome Settings.',
            if (result.privateDnsMode == 'opportunistic')
              isTaglish
                  ? 'Naka-Automatic ang Android Private DNS — awtomatikong nire-redirect ng Guardia ang DoT probes pabalik sa local filter.'
                  : 'Android Private DNS is set to Automatic — Guardia fast-resets DoT probes back to the local filter.',
          ],
        ),
      'private_dns_bypass' => (
          GuardiaTone.warning,
          'alert-triangle',
          isTaglish
              ? 'Naba-bypass ng Android Private DNS'
              : 'Bypassed by Android Private DNS',
          result.privateDnsHost,
          [
            isTaglish
                ? 'Naka-set ang phone mo sa Private DNS (${result.privateDnsHost}). Itakda ito sa "Off" o "Automatic" para dumaan ang lookups sa Guardia.'
                : 'Your phone is using strict Private DNS (${result.privateDnsHost}), which bypasses local filtering. Set Private DNS to "Off" or "Automatic".',
          ],
        ),
      'paused' => (
          GuardiaTone.warning,
          'clock',
          isTaglish ? 'Naka-pause ang Web Guard' : 'Web Guard paused',
          isTaglish ? 'Pansamantalang off' : 'Temporarily paused',
          [
            isTaglish
                ? 'Pansamantalang pinapayagan ang lahat ng DNS lookups hanggang mag-resume.'
                : 'All DNS lookups are temporarily allowed until you resume.',
          ],
        ),
      'offline' => (
          GuardiaTone.neutral,
          'wifi-off',
          isTaglish ? 'Walang internet' : 'Offline',
          isTaglish ? 'Handa ang filter' : 'Filter ready',
          [
            isTaglish
                ? 'Handa na ang local TUN filter at gagana agad pagbalik ng Wi-Fi o mobile data.'
                : 'The local TUN filter is ready and will filter as soon as Wi-Fi or mobile data reconnects.',
          ],
        ),
      _ => (
          GuardiaTone.neutral,
          'info',
          isTaglish ? 'Naka-off ang Web Guard' : 'Web Guard is off',
          isTaglish ? 'I-on sa itaas' : 'Turn on above',
          [
            isTaglish
                ? 'I-on ang master switch sa itaas para paganahin ang local DNS shield.'
                : 'Turn on the master switch above to activate the local DNS shield.',
          ],
        ),
    };

    final borderColor = switch (tone) {
      GuardiaTone.success => palette.riskLowBorder,
      GuardiaTone.warning => palette.riskMediumBorder,
      _ => palette.line,
    };

    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(13, 10, 8, 10),
      borderColor: borderColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TintedIconBadge(
                iconName: iconName,
                size: 30,
                iconSize: 15,
                radius: 9,
                tone: tone,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.label.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: palette.ink,
                      ),
                    ),
                    if (shortSub.isNotEmpty)
                      Text(
                        shortSub,
                        style: AppTypography.meta.copyWith(
                          fontSize: 12,
                          color: palette.muted,
                        ),
                      ),
                  ],
                ),
              ),
              GuardiaInfoIconButton(
                title: title,
                details: infoDetails,
                iconName: iconName,
                tone: tone,
                isTaglish: isTaglish,
              ),
              IconButton(
                tooltip: isTaglish ? 'Isara' : 'Dismiss',
                visualDensity: VisualDensity.compact,
                onPressed: onDismiss,
                icon: PixelIcon('x-circle', size: 16, color: palette.muted),
              ),
            ],
          ),
          if (result.privateDnsActive) ...[
            const SizedBox(height: 8),
            SecondaryButton(
              label: isTaglish
                  ? 'Buksan ang Network & Private DNS Settings'
                  : 'Open Network & Private DNS Settings',
              leadingIcon: 'settings',
              minHeight: 40,
              onPressed: onOpenNetworkSettings,
            ),
          ],
        ],
      ),
    );
  }
}

/// Entry banner opening the dedicated Phone Adware & Auto-Install Cleaner.
class WebGuardAdwareCleanerCard extends StatelessWidget {
  const WebGuardAdwareCleanerCard({
    super.key,
    required this.isTaglish,
    required this.isDirectEdition,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final bool isTaglish;
  final bool isDirectEdition;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: SpringButton(
        onPressed: onTap,
        haptic: hapticsEnabled,
        borderRadius: AppRadius.borderLg,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const TintedIconBadge(
                iconName: 'shield-search',
                size: 38,
                iconSize: 18,
                radius: 11,
                tone: GuardiaTone.danger,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isTaglish ? 'Adware Cleaner' : 'Adware Cleaner',
                      style: AppTypography.label.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isDirectEdition
                          ? (isTaglish
                              ? 'OEM bloat, hidden APKs at pop-ups'
                              : 'OEM bloat, hidden APKs & pop-ups')
                          : (isTaglish
                              ? 'OEM bloat at pop-up permissions'
                              : 'OEM bloat & pop-up permissions'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.meta.copyWith(
                        fontSize: 12,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              PixelIcon('chevron-right', size: 17, color: palette.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Upgraded Blocked Log row displaying category chip, vendor tag & 1-tap Allow.
class WebGuardEnhancedLogRow extends StatelessWidget {
  const WebGuardEnhancedLogRow({
    super.key,
    required this.entry,
    required this.reasonMeta,
    required this.relativeTime,
    required this.isTaglish,
    required this.alreadyAllowed,
    required this.onAllowDomain,
  });

  final WebGuardLogEntry entry;
  final ({String label, GuardiaTone tone}) reasonMeta;
  final String relativeTime;
  final bool isTaglish;
  final bool alreadyAllowed;
  final VoidCallback onAllowDomain;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (fg, bg) = switch (reasonMeta.tone) {
      GuardiaTone.danger => (palette.riskHigh, palette.riskHighTint),
      GuardiaTone.warning => (palette.riskMedium, palette.riskMediumTint),
      GuardiaTone.brand => (
          palette.isDark ? palette.brandLight : palette.brandDark,
          palette.brandTint,
        ),
      _ => (palette.inkSoft, palette.tint),
    };

    final metaLine = entry.vendor.isNotEmpty
        ? '${entry.vendor} · $relativeTime'
        : relativeTime;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  entry.domain,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2.5,
                ),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: AppRadius.borderPill,
                ),
                child: Text(
                  reasonMeta.label,
                  style: AppTypography.monoSmall.copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: Text(
                  metaLine,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.meta.copyWith(
                    fontSize: 11.5,
                    color: palette.muted,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (alreadyAllowed)
                Text(
                  isTaglish ? 'Pinapayagan' : 'Allowed',
                  style: AppTypography.meta.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: palette.riskLow,
                  ),
                )
              else
                InkWell(
                  onTap: onAllowDomain,
                  borderRadius: AppRadius.borderPill,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: palette.canvas,
                      borderRadius: AppRadius.borderPill,
                      border: Border.all(color: palette.line, width: 0.9),
                    ),
                    child: Text(
                      isTaglish ? 'Payagan' : 'Allow',
                      style: AppTypography.label.copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Zero-server Online Community DNS Filterlists card (Direct edition only).
/// Fetches HaGeZi, AdGuard DNS, OISD, StevenBlack, Peter Lowe & custom HTTPS
/// filterlists directly on-device with conditional GET & instant hot-reload.
class WebGuardOnlineFilterListsCard extends StatelessWidget {
  const WebGuardOnlineFilterListsCard({
    super.key,
    required this.lists,
    required this.isRefreshing,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.onRefreshAll,
    required this.onToggleList,
    required this.onAddCustomList,
    required this.onRemoveCustomList,
  });

  final List<WebGuardFilterListInfo> lists;
  final bool isRefreshing;
  final bool isTaglish;
  final bool hapticsEnabled;
  final VoidCallback onRefreshAll;
  final void Function(WebGuardFilterListInfo list, bool enabled) onToggleList;
  final VoidCallback onAddCustomList;
  final ValueChanged<WebGuardFilterListInfo> onRemoveCustomList;

  String _formatUpdated(DateTime? dt) {
    if (dt == null) {
      return isTaglish ? 'I-tap ang Update' : 'Tap Update to fetch';
    }
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return isTaglish ? 'Ngayon lang' : 'Just updated';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final enabledCount = lists.where((l) => l.enabled).length;

    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const TintedIconBadge(
                iconName: 'globe',
                size: 34,
                iconSize: 16,
                radius: 10,
                tone: GuardiaTone.brand,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isTaglish
                          ? 'Online Filterlists (Walang Server)'
                          : 'Online Filterlists (Zero Server)',
                      style: AppTypography.label.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.ink,
                      ),
                    ),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            isTaglish
                                ? '$enabledCount naka-on · Diretso mula sa HaGeZi, AdGuard & OISD'
                                : '$enabledCount active · Direct HTTPS from HaGeZi, AdGuard & OISD',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.meta.copyWith(
                              fontSize: 11.5,
                              color: palette.muted,
                            ),
                          ),
                        ),
                        ListenableBuilder(
                          listenable: ProEntitlement.instance,
                          builder: (context, _) =>
                              ProEntitlement.instance.isPro
                                  ? const SizedBox.shrink()
                                  : Padding(
                                      padding:
                                          const EdgeInsets.only(left: 5),
                                      child: Tooltip(
                                        message: 'Guardia Lifetime',
                                        child: PixelIcon(
                                          'lock',
                                          size: 11,
                                          color: palette.muted,
                                        ),
                                      ),
                                    ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SpringButton(
                onPressed: isRefreshing ? null : onRefreshAll,
                haptic: hapticsEnabled,
                borderRadius: AppRadius.borderPill,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: palette.ctaFill,
                    borderRadius: AppRadius.borderPill,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isRefreshing)
                        SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: palette.ctaInk,
                          ),
                        )
                      else
                        PixelIcon(
                          'download',
                          size: 13.5,
                          color: palette.ctaInk,
                        ),
                      const SizedBox(width: 6),
                      Text(
                        isRefreshing
                            ? (isTaglish ? 'Nag-uupdate...' : 'Updating...')
                            : (isTaglish ? 'I-update Ngayon' : 'Update Lists Now'),
                        style: AppTypography.label.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: palette.ctaInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SpringButton(
                onPressed: onAddCustomList,
                haptic: hapticsEnabled,
                borderRadius: AppRadius.borderPill,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: palette.canvas,
                    borderRadius: AppRadius.borderPill,
                    border: Border.all(color: palette.line),
                  ),
                  child: Text(
                    isTaglish ? '+ Custom URL' : '+ Custom URL',
                    style: AppTypography.label.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (lists.isNotEmpty) ...[
            const SizedBox(height: 10),
            Divider(height: 1, color: palette.line),
            for (var i = 0; i < lists.length; i++) ...[
              if (i > 0) Divider(height: 1, color: palette.line),
              _FilterListRow(
                item: lists[i],
                subtitle: lists[i].lastError.isNotEmpty
                    ? lists[i].lastError
                    : (lists[i].domainCount > 0
                        ? '${lists[i].domainCount} domains · ${_formatUpdated(lists[i].lastUpdated)}'
                        : _formatUpdated(lists[i].lastUpdated)),
                hasError: lists[i].lastError.isNotEmpty,
                onToggle: (v) => onToggleList(lists[i], v),
                onDelete: lists[i].isCustom
                    ? () => onRemoveCustomList(lists[i])
                    : null,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _FilterListRow extends StatelessWidget {
  const _FilterListRow({
    required this.item,
    required this.subtitle,
    required this.hasError,
    required this.onToggle,
    this.onDelete,
  });

  final WebGuardFilterListInfo item;
  final String subtitle;
  final bool hasError;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.meta.copyWith(
                    fontSize: 11.5,
                    color: hasError ? palette.riskHigh : palette.muted,
                  ),
                ),
              ],
            ),
          ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Remove list',
              visualDensity: VisualDensity.compact,
              onPressed: onDelete,
              icon: PixelIcon('trash', size: 16, color: palette.riskHigh),
            ),
          Switch.adaptive(
            value: item.enabled,
            onChanged: onToggle,
          ),
        ],
      ),
    );
  }
}
