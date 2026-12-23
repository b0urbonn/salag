// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_tokens.dart';
import 'pixel_icon.dart';

/// Persistent 3-tab morphing floating pill navigation dock (`Check`,
/// `History / Matuto`, and `Tema`) with a smooth spring-sliding active pill,
/// icon scale detent, and soft canvas gradient scrim underneath.
class FloatingPillNav extends StatelessWidget {
  const FloatingPillNav({
    super.key,
    required this.currentIndex,
    required this.onSelected,
    this.historyCount = 0,
    this.hapticsEnabled = true,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;
  final int historyCount;
  final bool hapticsEnabled;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final alignmentX = switch (currentIndex) {
      0 => -1.0,
      1 => 0.0,
      _ => 1.0,
    };

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.38, 1.0],
          colors: [
            palette.canvas.withValues(alpha: 0.0),
            palette.canvas.withValues(alpha: 0.88),
            palette.canvas,
          ],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Container(
              margin: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: AppRadius.borderPill,
                border: Border.all(
                  color: palette.line,
                  width: palette.cardBorderWidth,
                ),
                boxShadow: palette.floatingShadows,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final slotWidth = constraints.maxWidth / 3;
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      // Smooth spring-sliding active pill indicator
                      Positioned.fill(
                        child: AnimatedAlign(
                          duration: disableAnimations
                              ? Duration.zero
                              : const Duration(milliseconds: 260),
                          curve: Curves.easeOutBack,
                          alignment: Alignment(alignmentX, 0),
                          child: Container(
                            width: slotWidth,
                            decoration: BoxDecoration(
                              color: palette.ctaFill,
                              borderRadius: AppRadius.borderPill,
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: _PillNavItem(
                              label: 'Check',
                              iconName: 'shield-check',
                              selected: currentIndex == 0,
                              hapticsEnabled: hapticsEnabled,
                              onTap: () => onSelected(0),
                            ),
                          ),
                          Expanded(
                            child: _PillNavItem(
                              label: 'History / Matuto',
                              compactLabel: 'Matuto',
                              iconName: 'book-open',
                              selected: currentIndex == 1,
                              badgeCount: historyCount,
                              hapticsEnabled: hapticsEnabled,
                              onTap: () => onSelected(1),
                            ),
                          ),
                          Expanded(
                            child: _PillNavItem(
                              label: 'Ayos',
                              iconName: 'palette',
                              selected: currentIndex == 2,
                              hapticsEnabled: hapticsEnabled,
                              onTap: () => onSelected(2),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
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
    required this.hapticsEnabled,
    this.compactLabel,
    this.badgeCount = 0,
  });

  final String label;
  final String? compactLabel;
  final String iconName;
  final bool selected;
  final VoidCallback onTap;
  final bool hapticsEnabled;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final foreground = selected ? palette.ctaInk : palette.muted;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final displayText = compactLabel ?? label;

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
              if (hapticsEnabled) {
                HapticFeedback.selectionClick();
              }
              onTap();
            }
          },
          borderRadius: AppRadius.borderPill,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedScale(
                    scale: selected && !disableAnimations ? 1.12 : 1.0,
                    duration: AppDurations.nav,
                    curve: Curves.easeOutBack,
                    child: PixelIcon(iconName, size: 18, color: foreground),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      displayText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label.copyWith(
                        color: foreground,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  if (badgeCount > 0 && !selected) ...[
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: palette.brandTint,
                        borderRadius: AppRadius.borderPill,
                      ),
                      child: Text(
                        badgeCount > 99 ? '99+' : '$badgeCount',
                        style: AppTypography.monoSmall.copyWith(
                          fontSize: 10,
                          color: palette.brand,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
