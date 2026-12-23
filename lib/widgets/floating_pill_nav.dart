// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import 'pixel_icon.dart';

/// Sleek 5-tab native bottom navigation bar (`Check`, `Messages`, `History`,
/// `Learn`, `Settings`) with active indicator pill, scam/unread indicator dot,
/// and tactile haptics.
class FloatingPillNav extends StatelessWidget {
  const FloatingPillNav({
    super.key,
    required this.currentIndex,
    required this.onSelected,
    this.messagesBadgeCount = 0,
    this.historyCount = 0,
    this.hapticsEnabled = true,
    this.language = AppLanguage.english,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;
  final int messagesBadgeCount;
  final int historyCount;
  final bool hapticsEnabled;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(language);

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(
          top: BorderSide(color: palette.line, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: palette.ink.withValues(alpha: palette.isDark ? 0.32 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: _NavTab(
                      label: strings.tabCheck,
                      iconName: 'shield-check',
                      selected: currentIndex == 0,
                      hapticsEnabled: hapticsEnabled,
                      onTap: () => onSelected(0),
                    ),
                  ),
                  Expanded(
                    child: _NavTab(
                      label: strings.tabMessages,
                      iconName: 'message-square',
                      selected: currentIndex == 1,
                      badgeCount: messagesBadgeCount,
                      alertBadge: true,
                      hapticsEnabled: hapticsEnabled,
                      onTap: () => onSelected(1),
                    ),
                  ),
                  Expanded(
                    child: _NavTab(
                      label: strings.tabHistory,
                      iconName: 'clock',
                      selected: currentIndex == 2,
                      badgeCount: historyCount,
                      hapticsEnabled: hapticsEnabled,
                      onTap: () => onSelected(2),
                    ),
                  ),
                  Expanded(
                    child: _NavTab(
                      label: strings.tabLearn,
                      iconName: 'book-open',
                      selected: currentIndex == 3,
                      hapticsEnabled: hapticsEnabled,
                      onTap: () => onSelected(3),
                    ),
                  ),
                  Expanded(
                    child: _NavTab(
                      label: strings.tabSettings,
                      iconName: 'settings',
                      selected: currentIndex == 4,
                      hapticsEnabled: hapticsEnabled,
                      onTap: () => onSelected(4),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.label,
    required this.iconName,
    required this.selected,
    required this.onTap,
    required this.hapticsEnabled,
    this.badgeCount = 0,
    this.alertBadge = false,
  });

  final String label;
  final String iconName;
  final bool selected;
  final VoidCallback onTap;
  final bool hapticsEnabled;
  final int badgeCount;
  final bool alertBadge;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final iconColor = selected ? palette.brand : palette.muted;
    final labelColor = selected ? palette.ink : palette.muted;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.borderMd,
        child: InkWell(
          borderRadius: AppRadius.borderMd,
          onTap: () {
            if (!selected) {
              if (hapticsEnabled) HapticFeedback.selectionClick();
              onTap();
            }
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      AnimatedContainer(
                        duration: disableAnimations
                            ? Duration.zero
                            : const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        padding: EdgeInsets.symmetric(
                          horizontal: selected ? 13 : 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? palette.brandTint
                              : Colors.transparent,
                          borderRadius: AppRadius.borderPill,
                        ),
                        child: AnimatedScale(
                          scale: selected && !disableAnimations ? 1.08 : 1.0,
                          duration: AppDurations.nav,
                          curve: Curves.easeOutBack,
                          child: PixelIcon(
                            iconName,
                            size: 20,
                            color: iconColor,
                          ),
                        ),
                      ),
                      if (badgeCount > 0 && !selected)
                        Positioned(
                          right: 0,
                          top: -2,
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: alertBadge
                                  ? palette.riskHigh
                                  : palette.brand,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: palette.surface,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label.copyWith(
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: labelColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
