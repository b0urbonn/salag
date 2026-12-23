import 'dart:ui';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'bantay_mascot.dart';

/// Brief, snappy (~460ms) offline radar scan sheet featuring Bantay in scanning
/// mood before revealing ResultScreen. Respects reduced-motion & toggle settings.
Future<void> showBantayScanPulse(
  BuildContext context, {
  Duration duration = const Duration(milliseconds: 440),
}) async {
  if (MediaQuery.disableAnimationsOf(context)) return;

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
    barrierLabel: 'Sinusuri ang mensahe',
    barrierColor: const Color(0x47101613),
    transitionDuration: const Duration(milliseconds: 140),
    pageBuilder: (dialogContext, _, _) {
      final palette = dialogContext.palette;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 260,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: AppRadius.borderXl,
                border: Border.all(
                  color: palette.brandBorder,
                  width: 1.5,
                ),
                boxShadow: palette.floatingShadows,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BantayMascot(
                    mood: BantayMood.scanning,
                    size: 112,
                    interactive: false,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Sinusuri ni Bantay...',
                    textAlign: TextAlign.center,
                    style: AppTypography.title.copyWith(color: palette.ink),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '100% offline rules check',
                    textAlign: TextAlign.center,
                    style: AppTypography.monoSmall.copyWith(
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
