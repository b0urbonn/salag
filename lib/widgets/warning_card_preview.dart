import 'package:flutter/widgets.dart';

import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import 'pixel_icon.dart';

/// Compact live visual preview of the zero-PII Family GC Warning Card.
/// Renders strictly from [WarningCardPayload], guaranteeing zero user PII.
class WarningCardPreview extends StatelessWidget {
  const WarningCardPreview({
    super.key,
    required this.payload,
  });

  final WarningCardPayload payload;

  @override
  Widget build(BuildContext context) {
    final palette = RiskPalette.of(payload.riskLevel);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.borderLg,
        border: Border.all(color: AppColors.lineStrong, width: 1),
        boxShadow: AppShadows.card,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top dark header strip mirroring the exported PNG header
          Container(
            color: AppColors.ink,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const HintoLogo(size: 20, color: AppColors.brandTint),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'HINTO MUNA CARD',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.monoSmall.copyWith(
                          color: AppColors.surface,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                  ],
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.14),
                    borderRadius: AppRadius.borderPill,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const PixelIcon(
                        'lock',
                        size: 13,
                        color: AppColors.brandTint,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Walang personal data sa card',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.meta.copyWith(
                            color: AppColors.surface,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Card body preview
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Risk level pill + score
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: palette.tint,
                        borderRadius: AppRadius.borderPill,
                        border: Border.all(color: palette.border, width: 1),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PixelIcon(
                            palette.iconName,
                            size: 14,
                            color: palette.accent,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              payload.riskBadgeLabel,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.label.copyWith(
                                fontSize: 12.5,
                                color: palette.accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${payload.score}/100',
                      style: AppTypography.monoSmall.copyWith(
                        color: palette.accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                Text(
                  payload.headline,
                  style: AppTypography.title.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 12),

                // Sanitized bullets only
                ...payload.redFlagBullets.map(
                  (bullet) => Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 8),
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: palette.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            bullet,
                            style: AppTypography.bodySoft.copyWith(
                              fontSize: 14,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // Highlighted near-black primary warning callout (mirrors exported PNG)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: const BoxDecoration(
                    color: AppColors.ink,
                    borderRadius: AppRadius.borderMd,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ANO ANG DAPAT GAWIN',
                        style: AppTypography.eyebrow.copyWith(
                          color: const Color(0xFF7FE3CC),
                          fontSize: 10.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        payload.primaryWarning,
                        style: AppTypography.label.copyWith(
                          color: AppColors.surface,
                          fontSize: 14.5,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        payload.secondaryAction,
                        style: AppTypography.meta.copyWith(
                          color: const Color(0xFFC9D4CE),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  payload.footerNotice,
                  style: AppTypography.meta.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
