import 'dart:ui';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import 'bantay_mascot.dart';

/// Brief (~400ms) offline radar pulse featuring Bantay before showing results.
Future<void> showBantayScanPulse(
  BuildContext context, {
  AppLanguage language = AppLanguage.english,
  Duration duration = const Duration(milliseconds: 400),
}) async {
  if (MediaQuery.disableAnimationsOf(context)) return;
  final strings = AppStrings.of(language);
  final navigator = Navigator.of(context, rootNavigator: true);
  var closed = false;

  Future<void>.delayed(duration, () {
    if (!closed && navigator.mounted && navigator.canPop()) {
      closed = true;
      navigator.pop();
    }
  });

  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: strings.scanningLabel,
    barrierColor: const Color(0x40111614),
    transitionDuration: const Duration(milliseconds: 130),
    pageBuilder: (dialogContext, _, _) {
      final palette = dialogContext.palette;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 244,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: AppRadius.borderXl,
                boxShadow: palette.floatingShadows,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BantayMascot(
                    mood: BantayMood.scanning,
                    size: 100,
                    interactive: false,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    strings.scanningLabel,
                    textAlign: TextAlign.center,
                    style: AppTypography.title.copyWith(color: palette.ink),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '100% offline · 0 data sent',
                    textAlign: TextAlign.center,
                    style: AppTypography.meta.copyWith(
                      fontSize: 12.5,
                      color: palette.brand,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 6 * curved.value,
          sigmaY: 6 * curved.value,
        ),
        child: FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
  closed = true;
}
