import 'dart:ui';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'pixel_icon.dart';
import 'spring_button.dart';

/// Theme-reactive confirmation dialog for destructive actions.
Future<bool> showConfirmModal({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Kanselahin',
  String iconName = 'trash',
  bool destructive = true,
}) async {
  final disableAnimations = MediaQuery.disableAnimationsOf(context);
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: cancelLabel,
    barrierColor: const Color(0x59101613),
    transitionDuration:
        disableAnimations ? Duration.zero : const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, _) {
      final palette = dialogContext.palette;
      final accent = destructive ? palette.riskHigh : palette.brand;
      final tint = destructive ? palette.riskHighTint : palette.brandTint;

      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Material(
              color: palette.surface,
              borderRadius: AppRadius.borderXl,
              elevation: 0,
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: AppRadius.borderXl,
                  border: Border.all(
                    color: palette.line,
                    width: palette.cardBorderWidth,
                  ),
                  boxShadow: palette.floatingShadows,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: tint,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: PixelIcon(iconName, size: 26, color: accent),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: AppTypography.h2.copyWith(color: palette.ink),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style:
                          AppTypography.bodyMuted.copyWith(color: palette.muted),
                    ),
                    const SizedBox(height: 24),
                    PrimaryButton(
                      label: confirmLabel,
                      backgroundColor: accent,
                      foregroundColor: const Color(0xFFFFFFFF),
                      minHeight: 52,
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                    ),
                    const SizedBox(height: 10),
                    SecondaryButton(
                      label: cancelLabel,
                      minHeight: 48,
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, _, child) {
      if (disableAnimations) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 8 * curved.value,
          sigmaY: 8 * curved.value,
        ),
        child: FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );

  return result ?? false;
}
