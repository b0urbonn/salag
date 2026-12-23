// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/learn_content.dart';
import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import '../widgets/bantay_mascot.dart';
import '../widgets/big_text_toggle_pill.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Screen 1: Paste / Share intake screen with interactive Bantay companion,
/// instant sample chips, and senior-friendly Big-Text toggle.
class CheckScreen extends StatefulWidget {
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
    this.hapticsEnabled = true,
  });

  final TextEditingController textController;
  final bool senderImpersonationConfirmed;
  final ValueChanged<bool> onSenderImpersonationChanged;
  final bool bigTextMode;
  final VoidCallback onToggleBigText;
  final VoidCallback onAnalyze;
  final ValueChanged<SampleScamItem> onRunSample;
  final VoidCallback onClearInput;
  final bool hapticsEnabled;

  @override
  State<CheckScreen> createState() => _CheckScreenState();
}

class _CheckScreenState extends State<CheckScreen> {
  static const List<String> _bantayTips = [
    'Tip: Hindi humihingi ng OTP ang GCash o bangko!',
    'Tip: I-check muna ang website link bago mag-click.',
    "Tip: Tawagan muna sa lumang number ang 'bagong number' na kamag-anak.",
    '100% offline ako — walang text na umaalis sa phone mo.',
  ];

  int _tipIndex = -1;

  void _cycleTip({bool triggerHaptic = false}) {
    if (triggerHaptic && widget.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    setState(() {
      _tipIndex = (_tipIndex + 1) % _bantayTips.length;
    });
  }

  Future<void> _pasteFromClipboard(BuildContext context) async {
    if (widget.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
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
    widget.textController.value = TextEditingValue(
      text: pasted,
      selection: TextSelection.collapsed(offset: pasted.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return SafeArea(
      bottom: false,
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: widget.textController,
        builder: (context, textValue, _) {
          final hasText = textValue.text.trim().isNotEmpty;
          final isListening = hasText || widget.senderImpersonationConfirmed;
          final bantayMood =
              isListening ? BantayMood.listening : BantayMood.idle;

          final bantayMessage = _tipIndex >= 0
              ? _bantayTips[_tipIndex]
              : hasText
                  ? 'Nakikinig si Bantay — handa nang suriin offline ang mensahe mo.'
                  : 'I-paste o i-share dito ang kahina-hinalang text. 100% offline, walang data na umaalis sa phone.';

          final bantayEyebrow = _tipIndex >= 0
              ? 'SI BANTAY · TIP ${_tipIndex + 1}/${_bantayTips.length}'
              : isListening
                  ? 'SI BANTAY · NAKIKINIG'
                  : 'SI BANTAY · PINDUTIN PARA SA TIP';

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
                                        color: palette.ink,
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
                                  color: palette.brandTint,
                                  borderRadius: AppRadius.borderPill,
                                  border: Border.all(
                                    color: palette.brandBorder,
                                    width: palette.cardBorderWidth,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    PixelIcon(
                                      'wifi-off',
                                      size: 13,
                                      color: palette.brandDark,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        'Offline',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.label.copyWith(
                                          fontSize: 12,
                                          color: palette.brandDark,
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
                          enabled: widget.bigTextMode,
                          onPressed: widget.onToggleBigText,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Tight editorial hero
                    StaggeredBlurReveal(
                      index: 0,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hinto muna.',
                            style: AppTypography.display.copyWith(
                              color: palette.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Bago mag-click, bago magbayad.',
                            style: AppTypography.bodyMuted.copyWith(
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Live Interactive Bantay Companion Bar (stays compact while typing)
                    StaggeredBlurReveal(
                      index: 1,
                      child: AnimatedContainer(
                        duration: disableAnimations
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        padding: hasText
                            ? const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              )
                            : const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.brandTint,
                          borderRadius: AppRadius.borderLg,
                          border: Border.all(
                            color: palette.brandBorder,
                            width: palette.cardBorderWidth,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            BantayMascot(
                              mood: bantayMood,
                              size: hasText ? 58 : 76,
                              interactive: true,
                              hapticsEnabled: widget.hapticsEnabled,
                              onTap: _cycleTip,
                              semanticLabel:
                                  'Si Bantay. Pindutin para makakita ng anti-scam tip.',
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Material(
                                color: Colors.transparent,
                                borderRadius: AppRadius.borderSm,
                                child: InkWell(
                                  borderRadius: AppRadius.borderSm,
                                  onTap: () =>
                                      _cycleTip(triggerHaptic: true),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          bantayEyebrow,
                                          style:
                                              AppTypography.monoSmall.copyWith(
                                            fontSize: 10.5,
                                            color: palette.brandDark,
                                            letterSpacing: 0.7,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        AnimatedSwitcher(
                                          duration: disableAnimations
                                              ? Duration.zero
                                              : const Duration(
                                                  milliseconds: 200,
                                                ),
                                          switchInCurve: Curves.easeOutCubic,
                                          switchOutCurve: Curves.easeInCubic,
                                          layoutBuilder:
                                              (currentChild, previousChildren) {
                                            return Stack(
                                              alignment: Alignment.centerLeft,
                                              children: [
                                                ...previousChildren,
                                                ?currentChild,
                                              ],
                                            );
                                          },
                                          child: Text(
                                            bantayMessage,
                                            key: ValueKey<String>(
                                              '$_tipIndex-$hasText',
                                            ),
                                            style: AppTypography.bodySoft
                                                .copyWith(
                                              fontSize: hasText ? 13.5 : 14.5,
                                              height: 1.45,
                                              color: palette.ink,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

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
                                Expanded(
                                  child: Text(
                                    'MENSAHE NA SUSURIIN',
                                    style: AppTypography.eyebrow.copyWith(
                                      color: palette.muted,
                                    ),
                                  ),
                                ),
                                if (hasText)
                                  Tooltip(
                                    message: 'Burahin ang text',
                                    child: SpringButton(
                                      onPressed: widget.onClearInput,
                                      haptic: widget.hapticsEnabled,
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
                                            PixelIcon(
                                              'x-circle',
                                              size: 18,
                                              color: palette.muted,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              'Burahin',
                                              style:
                                                  AppTypography.meta.copyWith(
                                                fontWeight: FontWeight.w600,
                                                color: palette.muted,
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
                              controller: widget.textController,
                              minLines: 4,
                              maxLines: 8,
                              keyboardType: TextInputType.multiline,
                              textInputAction: TextInputAction.newline,
                              style: AppTypography.body.copyWith(
                                fontSize: 16,
                                height: 1.5,
                                color: palette.ink,
                              ),
                              decoration: InputDecoration(
                                hintText:
                                    'I-paste dito ang text o chat na gusto mong i-check...',
                                hintStyle: AppTypography.bodyMuted.copyWith(
                                  fontSize: 15.5,
                                  color: palette.muted,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Optional Sender Impersonation Toggle Row (Rule #10)
                            _SenderImpersonationTile(
                              value: widget.senderImpersonationConfirmed,
                              hapticsEnabled: widget.hapticsEnabled,
                              onChanged: widget.onSenderImpersonationChanged,
                            ),
                            const SizedBox(height: 16),

                            // Secondary Paste + Dominant Primary CTA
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
                              onPressed: hasText ? widget.onAnalyze : null,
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
                          Text(
                            'SUBUKAN AGAD',
                            style: AppTypography.eyebrow.copyWith(
                              color: palette.muted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Pindutin ang sample para makita agad kung paano sumuri:',
                            style: AppTypography.meta.copyWith(
                              color: palette.muted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: LearnContent.quickChips
                                .map(
                                  (sample) => _QuickSampleChip(
                                    sample: sample,
                                    hapticsEnabled: widget.hapticsEnabled,
                                    onTap: () => widget.onRunSample(sample),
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
    required this.hapticsEnabled,
    required this.onChanged,
  });

  final bool value;
  final bool hapticsEnabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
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
            if (hapticsEnabled) {
              HapticFeedback.selectionClick();
            }
            onChanged(!value);
          },
          child: AnimatedContainer(
            duration:
                disableAnimations ? Duration.zero : AppDurations.selection,
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: value ? palette.brandTint : palette.canvas,
              borderRadius: AppRadius.borderMd,
              border: Border.all(
                color: value ? palette.brand : palette.line,
                width: value ? 1.5 : palette.cardBorderWidth,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: value ? palette.surface : palette.tint,
                    borderRadius: AppRadius.borderSm,
                  ),
                  alignment: Alignment.center,
                  child: PixelIcon(
                    'user-x',
                    size: 18,
                    color: value ? palette.brand : palette.muted,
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
                          color: palette.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'I-on kung nagpapanggap na GCash, bangko, o kamag-anak pero kahina-hinala ang number.',
                        style: AppTypography.meta.copyWith(
                          fontSize: 12.5,
                          height: 1.4,
                          color: palette.muted,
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
                      if (hapticsEnabled) {
                        HapticFeedback.selectionClick();
                      }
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
    required this.hapticsEnabled,
    required this.onTap,
  });

  final SampleScamItem sample;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderPill,
      semanticLabel: 'Subukan ang sample: ${sample.chipLabel}',
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: AppRadius.borderPill,
          border: Border.all(
            color: palette.lineStrong,
            width: palette.cardBorderWidth,
          ),
          boxShadow: palette.cardShadows,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: palette.brandTint,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: PixelIcon(
                sample.iconName,
                size: 16,
                color: palette.brand,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                sample.chipLabel,
                style: AppTypography.label.copyWith(
                  fontSize: 14,
                  color: palette.ink,
                ),
              ),
            ),
            const SizedBox(width: 4),
            PixelIcon(
              'chevron-right',
              size: 15,
              color: palette.muted,
            ),
          ],
        ),
      ),
    );
  }
}
