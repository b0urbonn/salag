// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_tokens.dart';
import 'pixel_icon.dart';

/// Persistent floating bottom pill navigation (`Check` and `History / Matuto`).
/// Active tab highlights in solid near-black `#101613` with 200ms transition.
class FloatingPillNav extends StatelessWidget {
  const FloatingPillNav({
    super.key,
    required this.currentIndex,
    required this.onSelected,
    this.historyCount = 0,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;
  final int historyCount;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadius.borderPill,
              border: Border.all(color: AppColors.line, width: 1),
              boxShadow: AppShadows.floating,
            ),
            child: Row(
              children: [
                Expanded(
                  child: _PillNavItem(
                    label: 'Check',
                    iconName: 'shield-check',
                    selected: currentIndex == 0,
                    onTap: () => onSelected(0),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _PillNavItem(
                    label: 'History / Matuto',
                    iconName: 'book-open',
                    selected: currentIndex == 1,
                    badgeCount: historyCount,
                    onTap: () => onSelected(1),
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

class _PillNavItem extends StatelessWidget {
  const _PillNavItem({
    required this.label,
    required this.iconName,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final String label;
  final String iconName;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? AppColors.surface : AppColors.muted;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.borderPill,
        child: InkWell(
          onTap: () {
            if (!selected) {
              HapticFeedback.selectionClick();
              onTap();
            }
          },
          borderRadius: AppRadius.borderPill,
          child: AnimatedContainer(
            duration: disableAnimations ? Duration.zero : AppDurations.nav,
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.ink : Colors.transparent,
              borderRadius: AppRadius.borderPill,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                PixelIcon(iconName, size: 18, color: foreground),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label.copyWith(
                      color: foreground,
                      fontSize: 14,
                    ),
                  ),
                ),
                if (badgeCount > 0 && !selected) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: const BoxDecoration(
                      color: AppColors.brandTint,
                      borderRadius: AppRadius.borderPill,
                    ),
                    child: Text(
                      badgeCount > 99 ? '99+' : '$badgeCount',
                      style: AppTypography.monoSmall.copyWith(
                        fontSize: 10.5,
                        color: AppColors.brand,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
