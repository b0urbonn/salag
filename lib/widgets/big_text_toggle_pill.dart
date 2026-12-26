// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'spring_button.dart';

/// Quick senior-friendly "Aa+" Big-Text toggle pill (>= 48x48 dp touch target).
class BigTextTogglePill extends StatelessWidget {
  const BigTextTogglePill({
    super.key,
    required this.enabled,
    required this.onPressed,
  });

  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final Color activeInk =
        palette.isDark ? palette.brandLight : palette.brandDark;

    return Tooltip(
      message: enabled
          ? 'Malaking Letra: Naka-on'
          : 'I-on ang Malaking Letra (Big-Text)',
      child: Semantics(
        toggled: enabled,
        button: true,
        label: 'Malaking Letra mode',
        child: SpringButton(
          onPressed: onPressed,
          borderRadius: AppRadius.borderPill,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 52, minHeight: 48),
            child: Center(
              child: AnimatedContainer(
                duration:
                    disableAnimations ? Duration.zero : AppDurations.selection,
                curve: Curves.easeOutCubic,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7.5),
                decoration: BoxDecoration(
                  color: enabled ? palette.brandTint : palette.surface,
                  borderRadius: AppRadius.borderPill,
                  border: Border.all(
                    color: enabled
                        ? palette.brand
                        : (palette.showDefaultCardBorder
                            ? palette.lineStrong
                            : palette.line),
                    width: enabled ? 1.5 : palette.cardBorderWidth,
                  ),
                  boxShadow: enabled ? const [] : palette.cardShadows,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (enabled) ...[
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: palette.brand,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      'Aa+',
                      style: AppTypography.label.copyWith(
                        fontSize: 13.5,
                        height: 1.15,
                        letterSpacing: -0.2,
                        fontWeight: FontWeight.w700,
                        color: enabled ? activeInk : palette.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
