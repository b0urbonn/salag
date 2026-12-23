// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/learn_content.dart';
import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import '../widgets/big_text_toggle_pill.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Screen 1: Paste / Share intake screen with instant sample chips and
/// senior-friendly Big-Text toggle.
class CheckScreen extends StatelessWidget {
  const CheckScreen({
    super.key,
    required this.textController,
    required this.senderImpersonationConfirmed,
    required this.onSenderImpersonationChanged,
    required this.bigTextMode,
    required this.onToggleBigText,
    required this.onAnalyze,
    required this.onRunSample,
    required this.onClearInput,
  });

  final TextEditingController textController;
  final bool senderImpersonationConfirmed;
  final ValueChanged<bool> onSenderImpersonationChanged;
  final bool bigTextMode;
  final VoidCallback onToggleBigText;
  final VoidCallback onAnalyze;
  final ValueChanged<SampleScamItem> onRunSample;
  final VoidCallback onClearInput;

  Future<void> _pasteFromClipboard(BuildContext context) async {
    HapticFeedback.lightImpact();
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final pasted = data?.text?.trim() ?? '';
    if (!context.mounted) return;
    if (pasted.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Walang text na naka-copy sa clipboard mo ngayon.',
            ),
          ),
        );
      return;
    }
    textController.value = TextEditingValue(
      text: pasted,
      selection: TextSelection.collapsed(offset: pasted.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return SafeArea(
      bottom: false,
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: textController,
        builder: (context, textValue, _) {
          final hasText = textValue.text.trim().isNotEmpty;

          return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 116),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top Bar: Brand mark + title + Offline pill + Aa+ toggle
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const HintoLogo(size: 28),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      'Hinto Muna',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.h2.copyWith(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.brandTint,
                                  borderRadius: AppRadius.borderPill,
                                  border: Border.all(
                                    color: AppColors.brandBorder,
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const PixelIcon(
                                      'wifi-off',
                                      size: 13,
                                      color: AppColors.brandDark,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        'Offline',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.label.copyWith(
                                          fontSize: 12,
                                          color: AppColors.brandDark,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        BigTextTogglePill(
                          enabled: bigTextMode,
                          onPressed: onToggleBigText,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Tight editorial hero
                    StaggeredBlurReveal(
                      index: 0,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Hinto muna.',
                            style: AppTypography.display,
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Bago mag-click, bago magbayad.',
                            style: AppTypography.bodyMuted,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Designed Shield Empty State Card (collapses once user types/pastes)
                    AnimatedSize(
                      duration: disableAnimations
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: hasText
                          ? const SizedBox.shrink()
                          : Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: StaggeredBlurReveal(
                                index: 1,
                                child: SurfaceCard(
                                  color: AppColors.brandTint,
                                  borderColor: AppColors.brandBorder,
                                  shadows: const [],
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Container(
                                        width: 56,
                                        height: 56,
                                        decoration: const BoxDecoration(
                                          color: AppColors.surface,
                                          shape: BoxShape.circle,
                                        ),
                                        alignment: Alignment.center,
                                        child: const HintoLogo(size: 30),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Text(
                                          'I-paste o i-share dito ang kahina-hinalang text. 100% offline, walang data na umaalis sa phone.',
                                          style: AppTypography.bodySoft
                                              .copyWith(
                                            fontSize: 14.5,
                                            height: 1.48,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                    ),

                    // Main Paste Surface Card
                    StaggeredBlurReveal(
                      index: 2,
                      child: SurfaceCard(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'MENSAHE NA SUSURIIN',
                                    style: AppTypography.eyebrow,
                                  ),
                                ),
                                if (hasText)
                                  Tooltip(
                                    message: 'Burahin ang text',
                                    child: SpringButton(
                                      onPressed: onClearInput,
                                      borderRadius: AppRadius.borderPill,
                                      semanticLabel: 'Burahin ang text',
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minWidth: 48,
                                          minHeight: 48,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const PixelIcon(
                                              'x-circle',
                                              size: 18,
                                              color: AppColors.muted,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              'Burahin',
                                              style:
                                                  AppTypography.meta.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            SizedBox(height: hasText ? 6 : 12),

                            // Multiline paste TextField
                            TextField(
                              controller: textController,
                              minLines: 4,
                              maxLines: 8,
                              keyboardType: TextInputType.multiline,
                              textInputAction: TextInputAction.newline,
                              style: AppTypography.body.copyWith(
                                fontSize: 16,
                                height: 1.5,
                              ),
                              decoration: const InputDecoration(
                                hintText:
                                    'I-paste dito ang text o chat na gusto mong i-check...',
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Optional Sender Impersonation Toggle Row (Rule #10)
                            _SenderImpersonationTile(
                              value: senderImpersonationConfirmed,
                              onChanged: onSenderImpersonationChanged,
                            ),
                            const SizedBox(height: 16),

                            // Secondary Paste + Dominant Near-Black Primary CTA
                            SecondaryButton(
                              label: 'I-paste',
                              leadingIcon: 'clipboard-paste',
                              minHeight: 48,
                              onPressed: () => _pasteFromClipboard(context),
                            ),
                            const SizedBox(height: 10),
                            PrimaryButton(
                              label: 'Suriin ang Text',
                              trailingIcon: 'arrow-right',
                              minHeight: 56,
                              onPressed: hasText ? onAnalyze : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Quick Example Chips ("Subukan agad")
                    StaggeredBlurReveal(
                      index: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'SUBUKAN AGAD',
                            style: AppTypography.eyebrow,
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Pindutin ang sample para makita agad kung paano sumuri:',
                            style: AppTypography.meta,
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: LearnContent.quickChips
                                .map(
                                  (sample) => _QuickSampleChip(
                                    sample: sample,
                                    onTap: () => onRunSample(sample),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SenderImpersonationTile extends StatelessWidget {
  const _SenderImpersonationTile({
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      toggled: value,
      label: 'Hindi tugma ang sender o random number',
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.borderMd,
        child: InkWell(
          borderRadius: AppRadius.borderMd,
          onTap: () {
            HapticFeedback.selectionClick();
            onChanged(!value);
          },
          child: AnimatedContainer(
            duration:
                disableAnimations ? Duration.zero : AppDurations.selection,
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: value ? AppColors.brandTint : AppColors.canvas,
              borderRadius: AppRadius.borderMd,
              border: Border.all(
                color: value ? AppColors.brand : AppColors.line,
                width: value ? 1.5 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: value ? AppColors.surface : AppColors.tint,
                    borderRadius: AppRadius.borderSm,
                  ),
                  alignment: Alignment.center,
                  child: PixelIcon(
                    'user-x',
                    size: 18,
                    color: value ? AppColors.brand : AppColors.muted,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hindi tugma ang sender / random number',
                        style: AppTypography.label.copyWith(
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'I-on kung nagpapanggap na GCash, bangko, o kamag-anak pero kahina-hinala ang number.',
                        style: AppTypography.meta.copyWith(
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ExcludeSemantics(
                  child: Switch.adaptive(
                    value: value,
                    onChanged: (next) {
                      HapticFeedback.selectionClick();
                      onChanged(next);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickSampleChip extends StatelessWidget {
  const _QuickSampleChip({
    required this.sample,
    required this.onTap,
  });

  final SampleScamItem sample;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SpringButton(
      onPressed: onTap,
      borderRadius: AppRadius.borderPill,
      semanticLabel: 'Subukan ang sample: ${sample.chipLabel}',
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.borderPill,
          border: Border.all(color: AppColors.lineStrong, width: 1),
          boxShadow: AppShadows.card,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: const BoxDecoration(
                color: AppColors.brandTint,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: PixelIcon(
                sample.iconName,
                size: 16,
                color: AppColors.brand,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                sample.chipLabel,
                style: AppTypography.label.copyWith(fontSize: 14),
              ),
            ),
            const SizedBox(width: 4),
            const PixelIcon(
              'chevron-right',
              size: 15,
              color: AppColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}
