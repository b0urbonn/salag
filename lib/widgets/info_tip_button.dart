// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_tokens.dart';
import 'guardia_ui_kit.dart';
import 'pixel_icon.dart';
import 'spring_button.dart';

/// Opens a clean, calm bottom sheet explaining a feature only when the user
/// taps its `info` icon — keeping main screens uncluttered and scannable.
Future<void> showGuardiaInfoSheet({
  required BuildContext context,
  required String title,
  required List<String> details,
  String iconName = 'info',
  GuardiaTone tone = GuardiaTone.brand,
  bool isTaglish = false,
  String? monoSubtitle,
}) async {
  final palette = context.palette;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      final bottomPad = MediaQuery.paddingOf(ctx).bottom;
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 14, 20, bottomPad + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.lineStrong,
                    borderRadius: AppRadius.borderPill,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TintedIconBadge(
                    iconName: iconName,
                    size: 36,
                    iconSize: 17,
                    radius: 10,
                    tone: tone,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AppTypography.h2.copyWith(
                            fontSize: 17.5,
                            color: palette.ink,
                          ),
                        ),
                        if (monoSubtitle != null &&
                            monoSubtitle.trim().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            monoSubtitle,
                            style: AppTypography.monoSmall.copyWith(
                              fontSize: 11.5,
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < details.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.canvas,
                    borderRadius: AppRadius.borderMd,
                    border: Border.all(color: palette.line, width: 0.85),
                  ),
                  child: Text(
                    details[i],
                    style: AppTypography.bodySoft.copyWith(
                      fontSize: 13.5,
                      height: 1.48,
                      color: palette.inkSoft,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              PrimaryButton(
                label: isTaglish ? 'Sige, naintindihan' : 'Got it',
                minHeight: 44,
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Compact `i` info button that reveals extra details in [showGuardiaInfoSheet].
class GuardiaInfoIconButton extends StatelessWidget {
  const GuardiaInfoIconButton({
    super.key,
    required this.title,
    required this.details,
    this.iconName = 'info',
    this.tone = GuardiaTone.brand,
    this.isTaglish = false,
    this.hapticsEnabled = true,
    this.monoSubtitle,
    this.color,
    this.size = 16,
  });

  final String title;
  final List<String> details;
  final String iconName;
  final GuardiaTone tone;
  final bool isTaglish;
  final bool hapticsEnabled;
  final String? monoSubtitle;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Tooltip(
      message: isTaglish ? 'Detalye' : 'More info',
      child: InkWell(
        onTap: () {
          if (hapticsEnabled) HapticFeedback.selectionClick();
          showGuardiaInfoSheet(
            context: context,
            title: title,
            details: details,
            iconName: iconName,
            tone: tone,
            isTaglish: isTaglish,
            monoSubtitle: monoSubtitle,
          );
        },
        borderRadius: AppRadius.borderPill,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: PixelIcon(
            'info',
            size: size,
            color: color ?? palette.muted,
          ),
        ),
      ),
    );
  }
}
