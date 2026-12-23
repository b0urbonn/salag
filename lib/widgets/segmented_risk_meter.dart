import 'package:flutter/widgets.dart';

import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';

/// 10-segment pill risk meter with animated JetBrainsMono count-up score.
class SegmentedRiskMeter extends StatelessWidget {
  const SegmentedRiskMeter({
    super.key,
    required this.score,
    required this.riskLevel,
  });

  final int score;
  final RiskLevel riskLevel;

  @override
  Widget build(BuildContext context) {
    final appPalette = context.palette;
    final palette = RiskPalette.of(riskLevel, appPalette);
    final clampedScore = score.clamp(0, 100);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: clampedScore.toDouble()),
      duration: disableAnimations ? Duration.zero : AppDurations.countUp,
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        final displayScore = value.round().clamp(0, 100);
        final filledSegments = displayScore == 0
            ? 0
            : (displayScore / 10).ceil().clamp(1, 10);

        return Semantics(
          label: 'Risk score $clampedScore out of 100',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      'RISK SCORE',
                      style: AppTypography.eyebrow.copyWith(
                        color: palette.accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  RichText(
                    textScaler: MediaQuery.textScalerOf(context),
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: '$displayScore',
                          style: AppTypography.monoScore.copyWith(
                            color: palette.accent,
                          ),
                        ),
                        TextSpan(
                          text: ' / 100',
                          style: AppTypography.mono.copyWith(
                            color: appPalette.muted,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: List.generate(10, (index) {
                  final isFilled = index < filledSegments;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: index < 9 ? 4 : 0),
                      child: AnimatedContainer(
                        duration: disableAnimations
                            ? Duration.zero
                            : const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        height: 6,
                        decoration: BoxDecoration(
                          color: isFilled
                              ? palette.accent
                              : palette.accent.withValues(alpha: 0.18),
                          borderRadius: AppRadius.borderPill,
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        );
      },
    );
  }
}
