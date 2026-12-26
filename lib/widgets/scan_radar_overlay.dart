import 'dart:ui';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import 'pixel_icon.dart';

/// Brief (~400ms) scan pulse featuring the Guardia app icon before showing results.
Future<void> showBantayScanPulse(
  BuildContext context, {
  AppLanguage language = AppLanguage.english,
  Duration duration = const Duration(milliseconds: 400),
}) async {
  if (MediaQuery.disableAnimationsOf(context)) return;
  final strings = AppStrings.of(language);
  final isTaglish = language == AppLanguage.taglish;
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
    barrierColor: const Color(0x470F1512),
    transitionDuration: const Duration(milliseconds: 140),
    pageBuilder: (dialogContext, _, _) {
      final palette = dialogContext.palette;
      return SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 228, maxWidth: 288),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 22,
                  ),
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
                      _RadarPulseHalo(
                        color: palette.brand,
                        tint: palette.brandTint,
                        child: const GuardiaLogo(size: 56),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        strings.scanningLabel,
                        textAlign: TextAlign.center,
                        style: AppTypography.title.copyWith(color: palette.ink),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isTaglish ? 'LOKAL NA PAGSUSURI' : 'OFFLINE SCAN',
                        textAlign: TextAlign.center,
                        style: AppTypography.monoSmall.copyWith(
                          fontSize: 10.5,
                          letterSpacing: 0.9,
                          color: palette.isDark
                              ? palette.brandLight
                              : palette.brandDark,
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
    },
    transitionBuilder: (context, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 7 * curved.value,
          sigmaY: 7 * curved.value,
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

/// Subtle expanding sonar ring behind Bantay during the brief offline scan pulse.
class _RadarPulseHalo extends StatefulWidget {
  const _RadarPulseHalo({
    required this.color,
    required this.tint,
    required this.child,
  });

  final Color color;
  final Color tint;
  final Widget child;

  @override
  State<_RadarPulseHalo> createState() => _RadarPulseHaloState();
}

class _RadarPulseHaloState extends State<_RadarPulseHalo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 108,
          height: 108,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.tint.withValues(alpha: 0.55),
          ),
        ),
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = Curves.easeOutCubic.transform(_controller.value);
            return Transform.scale(
              scale: 0.85 + (0.45 * t),
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: widget.color.withValues(alpha: (0.42 * (1.0 - t))),
                    width: 2.0,
                  ),
                ),
              ),
            );
          },
        ),
        widget.child,
      ],
    );
  }
}
