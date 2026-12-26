import 'package:flutter/widgets.dart';

import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';

/// 10-segment pill risk meter with graduated telemetry precision and animated
/// JetBrainsMono tabular count-up readout.
class SegmentedRiskMeter extends StatelessWidget {
  const SegmentedRiskMeter({
    super.key,
    required this.score,
    required this.riskLevel,
    this.label = 'RISK SCORE',
    this.compact = false,
    this.showScore = true,
    this.trailingLabel,
  });

  final int score;
  final RiskLevel riskLevel;

  /// Tracked uppercase eyebrow label (defaults to `'RISK SCORE'`).
  final String label;

  /// Slightly slimmer vertical rhythm for dense telemetry cards.
  final bool compact;

  /// Whether to show the numeric `score / 100` readout on the right.
  /// Set `false` when the parent verdict card already displays the headline `%`.
  final bool showScore;

  /// Optional right-aligned uppercase status label shown when [showScore] is
  /// `false` (e.g., `'LOW RISK'`, `'CAUTION'`, `'HIGH RISK'`).
  final String? trailingLabel;

  @override
  Widget build(BuildContext context) {
    final appPalette = context.palette;
    final palette = RiskPalette.of(riskLevel, appPalette);
    final clampedScore = score.clamp(0, 100);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final Color trackColor = appPalette.id == AppThemeId.araw
        ? appPalette.tintStrong
        : palette.accent.withValues(alpha: appPalette.isDark ? 0.22 : 0.14);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: clampedScore.toDouble()),
      duration: disableAnimations ? Duration.zero : AppDurations.countUp,
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        final displayScore = value.round().clamp(0, 100);
        final filledSegments = displayScore == 0
            ? 0
            : (displayScore / 10).ceil().clamp(1, 10);

        final double baseHeight = compact ? 5.5 : 6.5;
        final double peakHeight = compact ? 7.0 : 8.5;

        return Semantics(
          label: '$label $clampedScore out of 100',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      label.toUpperCase(),
                      style: AppTypography.eyebrow.copyWith(
                        color: showScore ? palette.accent : appPalette.muted,
                      ),
                    ),
                    if (showScore)
                      RichText(
                        textScaler: MediaQuery.textScalerOf(context),
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: '$displayScore',
                              style: AppTypography.monoScore.copyWith(
                                fontSize: compact ? 19 : 22,
                                color: palette.accent,
                              ),
                            ),
                            TextSpan(
                              text: ' / 100',
                              style: AppTypography.mono.copyWith(
                                color: appPalette.muted,
                                fontSize: compact ? 12.5 : 13.5,
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (trailingLabel != null &&
                        trailingLabel!.trim().isNotEmpty)
                      Text(
                        trailingLabel!.toUpperCase(),
                        style: AppTypography.eyebrow.copyWith(
                          color: palette.accent,
                          letterSpacing: 0.9,
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(height: compact ? 8 : 10),
              SizedBox(
                height: peakHeight,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: List.generate(10, (index) {
                    final isFilled = index < filledSegments;
                    final isLead =
                        isFilled && index == filledSegments - 1;
                    // Subtle graduated intensity from segment 0 to leading edge.
                    final double segmentAlpha = filledSegments <= 1
                        ? 1.0
                        : (0.76 + 0.24 * (index / (filledSegments - 1)))
                            .clamp(0.76, 1.0);
                    final Color segmentColor = isFilled
                        ? palette.accent.withValues(alpha: segmentAlpha)
                        : trackColor;

                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: index < 9 ? 3.5 : 0),
                        child: AnimatedContainer(
                          duration: disableAnimations
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                          height: isLead ? peakHeight : baseHeight,
                          decoration: BoxDecoration(
                            color: segmentColor,
                            borderRadius: AppRadius.borderPill,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
