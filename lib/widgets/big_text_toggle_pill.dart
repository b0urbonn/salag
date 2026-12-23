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
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: enabled ? palette.brandTint : palette.surface,
                  borderRadius: AppRadius.borderPill,
                  border: Border.all(
                    color: enabled ? palette.brand : palette.lineStrong,
                    width: enabled ? 1.5 : palette.cardBorderWidth,
                  ),
                ),
                child: Text(
                  'Aa+',
                  style: AppTypography.label.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: enabled ? palette.brandDark : palette.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
