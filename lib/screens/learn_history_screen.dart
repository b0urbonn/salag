// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/learn_content.dart';
import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Backwards-compatible alias in case external references import the old name.
typedef LearnHistoryScreen = LearnScreen;

/// Tab 2: Focused Learn & Official PH Hotlines screen.
/// Purely dedicated to PH scam playbooks, 4 Golden Rules, and verified
/// offline hotlines (Settings owns preferences, Privacy, and About).
class LearnScreen extends StatelessWidget {
  const LearnScreen({
    super.key,
    required this.settings,
    required this.onTrySampleScam,
    required this.androidBridge,
  });

  final AppSettings settings;
  final ValueChanged<SampleScamItem> onTrySampleScam;
  final AndroidBridge androidBridge;

  Future<void> _copyText(
    BuildContext context,
    String text,
    String toastMessage,
  ) async {
    if (settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(toastMessage)));
  }

  Future<void> _dialHotline(
    BuildContext context,
    OfficialHotline hotline,
    AppStrings strings,
  ) async {
    final dialNumber = hotline.dialNumber;
    if (dialNumber == null || dialNumber.isEmpty) {
      await _copyText(
        context,
        hotline.contactDisplay,
        strings.isTaglish
            ? 'Nakopya ang ${hotline.agency}: ${hotline.contactDisplay}'
            : 'Copied ${hotline.agency}: ${hotline.contactDisplay}',
      );
      return;
    }
    if (settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    final opened = await androidBridge.openDialer(dialNumber);
    if (!context.mounted) return;
    if (!opened) {
      await _copyText(
        context,
        dialNumber,
        strings.isTaglish
            ? 'Hindi mabuksan ang dialer. Nakopya ang $dialNumber.'
            : 'Could not open dialer. Copied $dialNumber.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(settings.language);
    final haptics = settings.hapticsEnabled;
    final onBrandInk = palette.isDark ? palette.canvas : palette.surface;

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Clean Editorial Header
                StaggeredBlurReveal(
                  index: 0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.learnTitle,
                        style: AppTypography.h1.copyWith(color: palette.ink),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        strings.learnSubtitle,
                        style: AppTypography.bodyMuted.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Section 1: Common PH Scams
                Text(
                  strings.commonScamsHeading.toUpperCase(),
                  style: AppTypography.eyebrow.copyWith(color: palette.muted),
                ),
                const SizedBox(height: 12),

                ...List.generate(LearnContent.sampleScams.length, (i) {
                  final item = LearnContent.sampleScams[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: StaggeredBlurReveal(
                      index: i + 1,
                      maxStaggerIndex: 5,
                      child: _ScamLessonCard(
                        item: item,
                        tryLabel: strings.tryInChecker,
                        hapticsEnabled: haptics,
                        onTry: () => onTrySampleScam(item),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 14),

                // Section 2: 4 Golden Rules (single grouped card with numbered badges + indented dividers)
                Text(
                  strings.goldenRulesHeading.toUpperCase(),
                  style: AppTypography.eyebrow.copyWith(color: palette.muted),
                ),
                const SizedBox(height: 12),

                SurfaceCard(
                  padding: EdgeInsets.zero,
                  radius: AppRadius.lg,
                  child: Column(
                    children: [
                      for (var i = 0;
                          i < LearnContent.goldenRules.length;
                          i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            indent: 56,
                            color: palette.line,
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 15,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: palette.brand,
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '${i + 1}',
                                  style: AppTypography.monoSmall.copyWith(
                                    color: onBrandInk,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    LearnContent.goldenRules[i],
                                    style: AppTypography.bodySoft.copyWith(
                                      fontSize: 14.5,
                                      height: 1.48,
                                      color: palette.ink,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 26),

                // Section 3: Official PH Hotlines (single Apple/iOS grouped list card)
                Text(
                  strings.hotlinesHeading.toUpperCase(),
                  style: AppTypography.eyebrow.copyWith(color: palette.muted),
                ),
                const SizedBox(height: 12),

                SurfaceCard(
                  padding: EdgeInsets.zero,
                  radius: AppRadius.lg,
                  child: ClipRRect(
                    borderRadius: AppRadius.borderLg,
                    child: Column(
                      children: [
                        for (var i = 0;
                            i < LearnContent.officialHotlines.length;
                            i++) ...[
                          if (i > 0)
                            Divider(
                              height: 1,
                              indent: 16,
                              color: palette.line,
                            ),
                          _HotlineListRow(
                            hotline: LearnContent.officialHotlines[i],
                            strings: strings,
                            hapticsEnabled: haptics,
                            onCall: () => _dialHotline(
                              context,
                              LearnContent.officialHotlines[i],
                              strings,
                            ),
                            onCopy: () {
                              final h = LearnContent.officialHotlines[i];
                              _copyText(
                                context,
                                h.dialNumber ?? h.contactDisplay,
                                strings.isTaglish
                                    ? 'Nakopya ang ${h.agency}.'
                                    : 'Copied ${h.agency}.',
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScamLessonCard extends StatelessWidget {
  const _ScamLessonCard({
    required this.item,
    required this.tryLabel,
    required this.hapticsEnabled,
    required this.onTry,
  });

  final SampleScamItem item;
  final String tryLabel;
  final bool hapticsEnabled;
  final VoidCallback onTry;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SurfaceCard(
      padding: const EdgeInsets.all(18),
      radius: AppRadius.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: palette.brandTint,
                  borderRadius: AppRadius.borderSm,
                ),
                alignment: Alignment.center,
                child: PixelIcon(
                  item.iconName,
                  size: 19,
                  color: palette.brand,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: palette.tint,
                      borderRadius: AppRadius.borderPill,
                    ),
                    child: Text(
                      item.category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.meta.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            item.title,
            style: AppTypography.title.copyWith(color: palette.ink),
          ),
          const SizedBox(height: 6),
          Text(
            item.lessonTaglish,
            style: AppTypography.bodySoft.copyWith(
              fontSize: 14.5,
              height: 1.48,
              color: palette.inkSoft,
            ),
          ),
          const SizedBox(height: 14),
          SpringButton(
            onPressed: onTry,
            haptic: hapticsEnabled,
            borderRadius: AppRadius.borderMd,
            semanticLabel: '$tryLabel: ${item.title}',
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: palette.brandTint,
                borderRadius: AppRadius.borderMd,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      tryLabel,
                      style: AppTypography.label.copyWith(
                        fontSize: 14,
                        color: palette.brandDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  PixelIcon(
                    'arrow-right',
                    size: 16,
                    color: palette.brandDark,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HotlineListRow extends StatelessWidget {
  const _HotlineListRow({
    required this.hotline,
    required this.strings,
    required this.hapticsEnabled,
    required this.onCall,
    required this.onCopy,
  });

  final OfficialHotline hotline;
  final AppStrings strings;
  final bool hapticsEnabled;
  final VoidCallback onCall;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackActions = textScale >= 1.55;

    final infoColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          hotline.agency,
          style: AppTypography.label.copyWith(
            fontSize: 15,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          hotline.contactDisplay,
          style: AppTypography.mono.copyWith(
            fontSize: 13,
            color: palette.brand,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          hotline.role,
          style: AppTypography.meta.copyWith(
            fontSize: 12.5,
            color: palette.muted,
          ),
        ),
      ],
    );

    final actionButtons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _HotlineIconButton(
          iconName: 'clipboard-copy',
          tooltip: strings.isTaglish ? 'Kopyahin' : 'Copy number',
          backgroundColor: palette.tint,
          iconColor: palette.inkSoft,
          hapticsEnabled: hapticsEnabled,
          onTap: onCopy,
        ),
        if (hotline.dialNumber != null) ...[
          const SizedBox(width: 8),
          _HotlineIconButton(
            iconName: 'phone-call',
            tooltip: strings.isTaglish ? 'Tawagan' : 'Call hotline',
            backgroundColor: palette.brandTint,
            iconColor: palette.brandDark,
            hapticsEnabled: hapticsEnabled,
            onTap: onCall,
          ),
        ],
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: stackActions
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                infoColumn,
                const SizedBox(height: 10),
                actionButtons,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: infoColumn),
                const SizedBox(width: 12),
                actionButtons,
              ],
            ),
    );
  }
}

class _HotlineIconButton extends StatelessWidget {
  const _HotlineIconButton({
    required this.iconName,
    required this.tooltip,
    required this.backgroundColor,
    required this.iconColor,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final String iconName;
  final String tooltip;
  final Color backgroundColor;
  final Color iconColor;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SpringButton(
        onPressed: onTap,
        haptic: hapticsEnabled,
        borderRadius: AppRadius.borderPill,
        semanticLabel: tooltip,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: backgroundColor,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: PixelIcon(iconName, size: 18, color: iconColor),
        ),
      ),
    );
  }
}
