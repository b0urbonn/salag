// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../core/rules/link_xray.dart';
import '../theme/app_tokens.dart';
import 'pixel_icon.dart';
import 'guardia_ui_kit.dart';
import 'spring_button.dart';
import 'surface_card.dart';

/// Domain dissection card that reveals who actually owns each link in a
/// checked message vs. the official PH brand, with 1-tap safe defanged copying
/// and external VirusTotal browser lookup.
class LinkXrayCard extends StatefulWidget {
  const LinkXrayCard({
    super.key,
    required this.urls,
    required this.settings,
    required this.androidBridge,
  });

  final List<String> urls;
  final AppSettings settings;
  final AndroidBridge androidBridge;

  @override
  State<LinkXrayCard> createState() => _LinkXrayCardState();
}

class _LinkXrayCardState extends State<LinkXrayCard> {
  String? _recentlyCopiedKey;

  List<String> _dedupedUrls() {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in widget.urls) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;
      final normalized = trimmed.toLowerCase();
      if (seen.add(normalized)) {
        result.add(trimmed);
      }
    }
    return result;
  }

  Future<void> _copyDefanged(
    BuildContext context,
    LinkXrayReport report,
    bool isTaglish,
  ) async {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    await Clipboard.setData(ClipboardData(text: report.defangedHost));
    if (!context.mounted) return;
    setState(() => _recentlyCopiedKey = report.defangedHost);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            isTaglish
                ? 'Nakopya ang hindi naki-click na domain (${report.defangedHost})'
                : 'Copied non-clickable domain (${report.defangedHost})',
          ),
        ),
      );
  }

  Future<void> _openVirusTotal(
    BuildContext context,
    LinkXrayReport report,
    bool isTaglish,
  ) async {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    final opened =
        await widget.androidBridge.openExternalUrl(report.virusTotalUrl);
    if (!context.mounted) return;
    if (!opened) {
      await Clipboard.setData(ClipboardData(text: report.virusTotalUrl));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isTaglish
                  ? 'Nakopya ang VirusTotal link — i-paste sa browser mo.'
                  : 'Copied VirusTotal link — paste it in your browser.',
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final allUrls = _dedupedUrls();
    if (allUrls.isEmpty) return const SizedBox.shrink();

    final visibleUrls = allUrls.take(3).toList(growable: false);
    final hiddenCount = allUrls.length - visibleUrls.length;
    final reports = visibleUrls.map(LinkXray.inspect).toList(growable: false);

    final palette = context.palette;
    final isTaglish = widget.settings.language == AppLanguage.taglish;
    final haptics = widget.settings.hapticsEnabled;

    return SurfaceCard(
      padding: const EdgeInsets.all(18),
      radius: AppRadius.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < reports.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Divider(height: 1, color: palette.line),
              ),
            _DissectedLinkSection(
              report: reports[i],
              showHeaderBadge: i == 0,
              totalCount: reports.length,
              isTaglish: isTaglish,
              hapticsEnabled: haptics,
              copied: _recentlyCopiedKey == reports[i].defangedHost,
              onCopySafe: () => _copyDefanged(context, reports[i], isTaglish),
              onCheckVirusTotal: () =>
                  _openVirusTotal(context, reports[i], isTaglish),
            ),
          ],
          if (hiddenCount > 0) ...[
            const SizedBox(height: 10),
            Text(
              isTaglish
                  ? '+$hiddenCount pang link ang nakita sa mensahe.'
                  : '+$hiddenCount more link${hiddenCount == 1 ? '' : 's'} detected in this message.',
              style: AppTypography.meta.copyWith(
                fontSize: 12,
                color: palette.muted,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: PixelIcon(
                  'info',
                  size: 13,
                  color: palette.muted,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isTaglish
                      ? 'Bubuksan ang VirusTotal sa browser mo.'
                      : 'VirusTotal opens in your browser.',
                  style: AppTypography.meta.copyWith(
                    fontSize: 12,
                    height: 1.4,
                    color: palette.muted,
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

class _DissectedLinkSection extends StatelessWidget {
  const _DissectedLinkSection({
    required this.report,
    required this.showHeaderBadge,
    required this.totalCount,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.copied,
    required this.onCopySafe,
    required this.onCheckVirusTotal,
  });

  final LinkXrayReport report;
  final bool showHeaderBadge;
  final int totalCount;
  final bool isTaglish;
  final bool hapticsEnabled;
  final bool copied;
  final VoidCallback onCopySafe;
  final VoidCallback onCheckVirusTotal;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final bool isHighRisk = report.impersonatedBrand != null ||
        report.isIpAddress ||
        report.isSuspiciousTld;

    final (Color accent, Color tint, Color border, String iconName) =
        report.isOfficial
            ? (
                palette.riskLow,
                palette.riskLowTint,
                palette.riskLowBorder,
                'shield-check',
              )
            : isHighRisk
                ? (
                    palette.riskHigh,
                    palette.riskHighTint,
                    palette.riskHighBorder,
                    'shield-ban',
                  )
                : (
                    palette.riskMedium,
                    palette.riskMediumTint,
                    palette.riskMediumBorder,
                    'shield-alert',
                  );

    final verdictText = isTaglish ? report.verdictTaglish : report.verdictEn;
    final explanationText =
        isTaglish ? report.explanationTaglish : report.explanationEn;

    final rawOwner = report.isOfficial
        ? report.registrableDomain
        : report.registrableDomain.replaceAll('.', '[.]');
    final ownerDisplay = rawOwner.isEmpty ? report.rawInput : rawOwner;

    final rawSubdomain = report.subdomain?.trim();
    final hasSubdomain = rawSubdomain != null && rawSubdomain.isNotEmpty;
    final subdomainDisplay = hasSubdomain
        ? (report.isOfficial
            ? rawSubdomain
            : rawSubdomain.replaceAll('.', '[.]'))
        : null;
    final hasOfficialComparison =
        report.impersonatedBrand != null && report.officialDomain != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header badge + risk verdict pill (wraps cleanly at 200% font scale)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (showHeaderBadge)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
                decoration: BoxDecoration(
                  color: palette.tint,
                  borderRadius: AppRadius.borderPill,
                  border: palette.showDefaultCardBorder
                      ? Border.all(
                          color: palette.lineStrong,
                          width: palette.cardBorderWidth,
                        )
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PixelIcon('eye', size: 13, color: palette.inkSoft),
                    const SizedBox(width: 5),
                    Text(
                      'LINK X-RAY',
                      style: AppTypography.eyebrow.copyWith(
                        fontSize: 10.5,
                        color: palette.inkSoft,
                      ),
                    ),
                    if (totalCount > 1) ...[
                      const SizedBox(width: 5),
                      Text(
                        '· $totalCount',
                        style: AppTypography.monoSmall.copyWith(
                          fontSize: 10.5,
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
              decoration: BoxDecoration(
                color: tint,
                borderRadius: AppRadius.borderPill,
                border: Border.all(
                  color: border,
                  width: palette.showDefaultCardBorder
                      ? palette.cardBorderWidth
                      : 1.0,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PixelIcon(iconName, size: 13.5, color: accent),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      verdictText,
                      style: AppTypography.label.copyWith(
                        fontSize: 12,
                        color: accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Domain anatomy comparison box
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: palette.canvas,
            borderRadius: AppRadius.borderMd,
            border: Border.all(
              color: palette.line,
              width: palette.cardBorderWidth,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (subdomainDisplay != null) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  decoration: BoxDecoration(
                    color: palette.tint,
                    borderRadius: AppRadius.borderSm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.isOfficial
                            ? 'SUBDOMAIN'
                            : (isTaglish
                                ? 'SUBDOMAIN (PANG-LITO)'
                                : 'DECOY SUBDOMAIN'),
                        style: AppTypography.eyebrow.copyWith(
                          fontSize: 10,
                          color: palette.muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subdomainDisplay,
                        style: AppTypography.mono.copyWith(
                          fontSize: 13,
                          color: palette.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],

              // Highlighted REAL DESTINATION block (defanged mono)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: AppRadius.borderSm,
                  border: Border.all(
                    color: border,
                    width: palette.cardBorderWidth,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          isTaglish
                              ? 'REAL DESTINATION (TOTOONG MAY-ARI)'
                              : 'REAL DESTINATION',
                          style: AppTypography.eyebrow.copyWith(
                            fontSize: 10,
                            color: accent,
                          ),
                        ),
                        if (!report.isOfficial)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(
                                alpha: palette.isDark ? 0.22 : 0.12,
                              ),
                              borderRadius: AppRadius.borderPill,
                            ),
                            child: Text(
                              isTaglish ? 'HINDI NAKI-CLICK' : 'DEFANGED',
                              style: AppTypography.monoSmall.copyWith(
                                fontSize: 9.5,
                                color: accent,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      ownerDisplay,
                      style: AppTypography.mono.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),

              // Official brand comparison block when impersonation is caught
              if (hasOfficialComparison) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(height: 1, color: palette.line),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          'VS',
                          style: AppTypography.monoSmall.copyWith(
                            fontSize: 10,
                            color: palette.muted,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Container(height: 1, color: palette.line),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: palette.riskLowTint,
                    borderRadius: AppRadius.borderSm,
                    border: Border.all(
                      color: palette.riskLowBorder,
                      width: palette.cardBorderWidth,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const TintedIconBadge(
                        iconName: 'shield-check',
                        size: 30,
                        iconSize: 15,
                        radius: 9,
                        tone: GuardiaTone.success,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'OFFICIAL DOMAIN · ${report.impersonatedBrand!.toUpperCase()}',
                              style: AppTypography.eyebrow.copyWith(
                                fontSize: 10,
                                color: palette.riskLow,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              report.officialDomain!,
                              style: AppTypography.mono.copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: palette.riskLow,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 11),

        // 1-sentence plain explanation
        Text(
          explanationText,
          style: AppTypography.bodySoft.copyWith(
            fontSize: 13.5,
            height: 1.48,
            color: palette.inkSoft,
          ),
        ),
        const SizedBox(height: 13),

        // Cleaner VirusTotal / Copy defanged action row
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _XrayActionPill(
              iconName: copied ? 'check' : 'clipboard-copy',
              label: copied
                  ? (isTaglish ? 'Nakopya' : 'Copied')
                  : (isTaglish ? 'Kopyahin (ligtas)' : 'Copy safe'),
              accent: copied
                  ? (palette.isDark ? palette.brandLight : palette.brandDark)
                  : palette.ink,
              backgroundColor: copied ? palette.brandTint : palette.tint,
              borderColor: copied
                  ? palette.brandBorder
                  : (palette.showDefaultCardBorder
                      ? palette.lineStrong
                      : palette.line),
              hapticsEnabled: hapticsEnabled,
              onTap: onCopySafe,
            ),
            _XrayActionPill(
              iconName: 'external-link',
              label:
                  isTaglish ? 'Suriin sa VirusTotal' : 'Check on VirusTotal',
              accent: palette.isDark ? palette.brandLight : palette.brandDark,
              backgroundColor: palette.brandTint,
              borderColor: palette.brandBorder,
              hapticsEnabled: hapticsEnabled,
              onTap: onCheckVirusTotal,
            ),
          ],
        ),
      ],
    );
  }
}

class _XrayActionPill extends StatelessWidget {
  const _XrayActionPill({
    required this.iconName,
    required this.label,
    required this.accent,
    required this.backgroundColor,
    required this.borderColor,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final String iconName;
  final String label;
  final Color accent;
  final Color backgroundColor;
  final Color borderColor;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderPill,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 42),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: AppRadius.borderPill,
          border: Border.all(
            color: borderColor,
            width: palette.cardBorderWidth,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelIcon(iconName, size: 14.5, color: accent),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: AppTypography.label.copyWith(
                  fontSize: 13,
                  color: accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
