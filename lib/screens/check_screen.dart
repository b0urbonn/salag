// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/learn_content.dart';
import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import '../widgets/bantay_mascot.dart';
import '../widgets/big_text_toggle_pill.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Tab 0: Clean modern Home / Message Scanner screen.
/// Features an airy open-canvas hero with floating Bantay companion,
/// a single borderless composer card, 1-tap PH scam sample chips,
/// and a Wise/Cash App-style recent activity peek.
class CheckScreen extends StatefulWidget {
  const CheckScreen({
    super.key,
    required this.textController,
    required this.senderImpersonationConfirmed,
    required this.onSenderImpersonationChanged,
    required this.settings,
    required this.recentHistory,
    required this.onToggleBigText,
    required this.onAnalyze,
    required this.onRunSample,
    required this.onClearInput,
    required this.onOpenResult,
    this.onViewAllHistory,
    this.onOpenHistory,
    this.historyCount = 0,
    this.onOpenEmergencyRescue,
  });

  final TextEditingController textController;
  final bool senderImpersonationConfirmed;
  final ValueChanged<bool> onSenderImpersonationChanged;
  final AppSettings settings;
  final List<AnalysisResult> recentHistory;
  final VoidCallback onToggleBigText;
  final VoidCallback onAnalyze;
  final ValueChanged<SampleScamItem> onRunSample;
  final VoidCallback onClearInput;
  final ValueChanged<AnalysisResult> onOpenResult;
  final VoidCallback? onViewAllHistory;
  final VoidCallback? onOpenHistory;
  final int historyCount;
  final VoidCallback? onOpenEmergencyRescue;

  @override
  State<CheckScreen> createState() => _CheckScreenState();
}

class _CheckScreenState extends State<CheckScreen> {
  int _tipIndex = -1;

  void _cycleMascotTip(AppStrings strings) {
    final tips = strings.mascotTips;
    if (tips.isEmpty) return;
    setState(() {
      _tipIndex = (_tipIndex + 1) % tips.length;
    });
  }

  Future<void> _pasteFromClipboard(
    BuildContext context,
    AppStrings strings,
  ) async {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final pasted = data?.text?.trim() ?? '';
    if (!context.mounted) return;
    if (pasted.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(strings.clipboardEmpty)),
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
    final strings = AppStrings.of(widget.settings.language);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final haptics = widget.settings.hapticsEnabled;
    final tips = strings.mascotTips;
    final activeTip =
        _tipIndex >= 0 && tips.isNotEmpty ? tips[_tipIndex % tips.length] : null;
    final latestTwo = widget.recentHistory.take(2).toList(growable: false);
    final openHistory = widget.onOpenHistory ?? widget.onViewAllHistory;

    return SafeArea(
      bottom: false,
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: widget.textController,
        builder: (context, textValue, _) {
          final hasText = textValue.text.trim().isNotEmpty;
          final bantayMood = (hasText || widget.senderImpersonationConfirmed)
              ? BantayMood.listening
              : BantayMood.idle;

          return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              20,
              10,
              20,
              FloatingPillNav.bottomClearance(context),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Minimal, airy top bar
                    _CheckTopBar(
                      bigTextMode: widget.settings.bigTextMode,
                      onToggleBigText: widget.onToggleBigText,
                      onOpenHistory: openHistory,
                      historyCount: widget.historyCount,
                      historyLabel: strings.tabHistory,
                      hapticsEnabled: haptics,
                    ),
                    const SizedBox(height: 18),

                    // 2. Open-canvas hero row (no boxed container)
                    StaggeredBlurReveal(
                      index: 0,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.checkHeroTitle,
                                  style: AppTypography.display.copyWith(
                                    fontSize: 30,
                                    height: 1.08,
                                    color: palette.ink,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  strings.checkHeroSubtitle,
                                  style: AppTypography.bodyMuted.copyWith(
                                    fontSize: 15,
                                    color: palette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (widget.settings.showMascot) ...[
                            const SizedBox(width: 12),
                            BantayMascot(
                              mood: bantayMood,
                              size: 72,
                              interactive: true,
                              hapticsEnabled: haptics,
                              onTap: () => _cycleMascotTip(strings),
                              semanticLabel: strings.isTaglish
                                  ? 'Si Bantay. Pindutin para sa anti-scam tip.'
                                  : 'Bantay guardian mascot. Tap for a quick safety tip.',
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Subtle inline tip line revealed when tapping Bantay
                    Builder(
                      builder: (context) {
                        final tipChild = (activeTip != null &&
                                widget.settings.showMascot)
                            ? Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: GestureDetector(
                                  onTap: () {
                                    if (haptics) HapticFeedback.lightImpact();
                                    _cycleMascotTip(strings);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.brandTint,
                                      borderRadius: AppRadius.borderMd,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 4),
                                          child: Container(
                                            width: 6,
                                            height: 6,
                                            decoration: BoxDecoration(
                                              color: palette.brand,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: AnimatedSwitcher(
                                            duration: disableAnimations
                                                ? Duration.zero
                                                : const Duration(
                                                    milliseconds: 180,
                                                  ),
                                            child: Align(
                                              key: ValueKey<String>(activeTip),
                                              alignment: Alignment.centerLeft,
                                              child: Text(
                                                activeTip,
                                                style: AppTypography.meta
                                                    .copyWith(
                                                  fontSize: 13,
                                                  color: palette.brandDark,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink();
                        if (disableAnimations) return tipChild;
                        return AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topLeft,
                          child: tipChild,
                        );
                      },
                    ),
                    const SizedBox(height: 18),

                    // 3. Single sleek, borderless white Composer SurfaceCard
                    StaggeredBlurReveal(
                      index: 1,
                      child: SurfaceCard(
                        radius: 22,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: widget.textController,
                              minLines: 4,
                              maxLines: 7,
                              keyboardType: TextInputType.multiline,
                              textInputAction: TextInputAction.newline,
                              style: AppTypography.body.copyWith(
                                fontSize: 16,
                                height: 1.48,
                                color: palette.ink,
                              ),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: palette.canvas,
                                hintText: strings.pasteHint,
                                hintStyle: AppTypography.bodyMuted.copyWith(
                                  fontSize: 15.5,
                                  color: palette.muted,
                                ),
                                contentPadding: const EdgeInsets.all(14),
                                border: OutlineInputBorder(
                                  borderRadius: AppRadius.borderMd,
                                  borderSide: palette.showDefaultCardBorder
                                      ? BorderSide(
                                          color: palette.line,
                                          width: palette.cardBorderWidth,
                                        )
                                      : BorderSide.none,
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: AppRadius.borderMd,
                                  borderSide: palette.showDefaultCardBorder
                                      ? BorderSide(
                                          color: palette.line,
                                          width: palette.cardBorderWidth,
                                        )
                                      : BorderSide.none,
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: AppRadius.borderMd,
                                  borderSide: BorderSide(
                                    color: palette.brand,
                                    width: 1.8,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Compact inline utility action row
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                _ComposerPill(
                                  iconName: 'clipboard-paste',
                                  label: strings.pasteButton,
                                  hapticsEnabled: haptics,
                                  onTap: () =>
                                      _pasteFromClipboard(context, strings),
                                ),
                                if (hasText)
                                  _ComposerPill(
                                    iconName: 'x-circle',
                                    label: strings.clearButton,
                                    muted: true,
                                    hapticsEnabled: haptics,
                                    onTap: widget.onClearInput,
                                  ),
                                _SenderChipToggle(
                                  label: strings.isTaglish
                                      ? 'Kahina-hinalang sender'
                                      : 'Suspicious sender',
                                  semanticHint: strings.spoofedSenderSubtitle,
                                  selected: widget.senderImpersonationConfirmed,
                                  hapticsEnabled: haptics,
                                  onTap: () =>
                                      widget.onSenderImpersonationChanged(
                                    !widget.senderImpersonationConfirmed,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // Dominant full-width Scan CTA
                            PrimaryButton(
                              label: strings.scanButton,
                              trailingIcon: 'arrow-right',
                              minHeight: 54,
                              onPressed: hasText ? widget.onAnalyze : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),

                    // 4. "Try a sample" quick 1-tap chips
                    StaggeredBlurReveal(
                      index: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.quickSamplesLabel.toUpperCase(),
                            style: AppTypography.eyebrow.copyWith(
                              color: palette.muted,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: LearnContent.quickChips
                                .map(
                                  (sample) => _QuickSamplePill(
                                    sample: sample,
                                    hapticsEnabled: haptics,
                                    onTap: () => widget.onRunSample(sample),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                    ),

                    // 4b. Compact Emergency Rescue entry row
                    if (widget.onOpenEmergencyRescue != null) ...[
                      const SizedBox(height: 18),
                      StaggeredBlurReveal(
                        index: 3,
                        child: _EmergencyRescueEntryRow(
                          isTaglish: strings.isTaglish,
                          hapticsEnabled: haptics,
                          onTap: widget.onOpenEmergencyRescue!,
                        ),
                      ),
                    ],

                    // 5. "Recent checks" peek (only when history is non-empty)
                    if (latestTwo.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      StaggeredBlurReveal(
                        index: 4,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    strings.recentChecksLabel.toUpperCase(),
                                    style: AppTypography.eyebrow.copyWith(
                                      color: palette.muted,
                                    ),
                                  ),
                                ),
                                SpringButton(
                                  onPressed: openHistory,
                                  haptic: haptics,
                                  borderRadius: AppRadius.borderPill,
                                  semanticLabel: strings.viewAll,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          strings.viewAll,
                                          style: AppTypography.label.copyWith(
                                            fontSize: 13.5,
                                            color: palette.brand,
                                          ),
                                        ),
                                        const SizedBox(width: 2),
                                        PixelIcon(
                                          'chevron-right',
                                          size: 15,
                                          color: palette.brand,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            SurfaceCard(
                              padding: EdgeInsets.zero,
                              radius: AppRadius.lg,
                              child: ClipRRect(
                                borderRadius: AppRadius.borderLg,
                                child: Column(
                                  children: [
                                    for (var i = 0;
                                        i < latestTwo.length;
                                        i++) ...[
                                      if (i > 0)
                                        Divider(
                                          height: 1,
                                          indent: 56,
                                          color: palette.line,
                                        ),
                                      _RecentPeekRow(
                                        item: latestTwo[i],
                                        strings: strings,
                                        hapticsEnabled: haptics,
                                        onTap: () =>
                                            widget.onOpenResult(latestTwo[i]),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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

class _CheckTopBar extends StatelessWidget {
  const _CheckTopBar({
    required this.bigTextMode,
    required this.onToggleBigText,
    required this.historyCount,
    required this.historyLabel,
    required this.hapticsEnabled,
    this.onOpenHistory,
  });

  final bool bigTextMode;
  final VoidCallback onToggleBigText;
  final int historyCount;
  final String historyLabel;
  final bool hapticsEnabled;
  final VoidCallback? onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SalagLogo(size: 24),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Salag',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.title.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: palette.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (onOpenHistory != null) ...[
          _HistoryTopBarButton(
            historyCount: historyCount,
            label: historyLabel,
            hapticsEnabled: hapticsEnabled,
            onPressed: onOpenHistory!,
          ),
          const SizedBox(width: 8),
        ],
        BigTextTogglePill(
          enabled: bigTextMode,
          onPressed: onToggleBigText,
        ),
      ],
    );
  }
}

class _HistoryTopBarButton extends StatelessWidget {
  const _HistoryTopBarButton({
    required this.historyCount,
    required this.label,
    required this.hapticsEnabled,
    required this.onPressed,
  });

  final int historyCount;
  final String label;
  final bool hapticsEnabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: SpringButton(
          onPressed: onPressed,
          haptic: hapticsEnabled,
          borderRadius: AppRadius.borderPill,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Center(
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: AppRadius.borderPill,
                  border: Border.all(
                    color: palette.lineStrong,
                    width: palette.cardBorderWidth,
                  ),
                ),
                alignment: Alignment.center,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    PixelIcon(
                      'clock',
                      size: 18,
                      color: palette.ink,
                    ),
                    if (historyCount > 0)
                      Positioned(
                        right: -3,
                        top: -3,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: palette.brand,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: palette.surface,
                              width: 1.5,
                            ),
                          ),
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
  }
}

class _ComposerPill extends StatelessWidget {
  const _ComposerPill({
    required this.iconName,
    required this.label,
    required this.onTap,
    required this.hapticsEnabled,
    this.muted = false,
  });

  final String iconName;
  final String label;
  final VoidCallback onTap;
  final bool hapticsEnabled;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = muted ? palette.muted : palette.ink;

    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderPill,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: palette.tint,
          borderRadius: AppRadius.borderPill,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelIcon(iconName, size: 15, color: fg),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.label.copyWith(
                  fontSize: 13.5,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SenderChipToggle extends StatelessWidget {
  const _SenderChipToggle({
    required this.label,
    required this.semanticHint,
    required this.selected,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final String label;
  final String semanticHint;
  final bool selected;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Tooltip(
      message: semanticHint,
      child: Semantics(
        toggled: selected,
        button: true,
        label: label,
        hint: semanticHint,
        child: SpringButton(
          onPressed: () {
            if (hapticsEnabled) HapticFeedback.selectionClick();
            onTap();
          },
          haptic: false,
          borderRadius: AppRadius.borderPill,
          child: AnimatedContainer(
            duration:
                disableAnimations ? Duration.zero : AppDurations.selection,
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? palette.brandTint : palette.tint,
              borderRadius: AppRadius.borderPill,
              border: Border.all(
                color: selected ? palette.brand : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PixelIcon(
                  selected ? 'check' : 'user-x',
                  size: 15,
                  color: selected ? palette.brand : palette.muted,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label.copyWith(
                      fontSize: 13.5,
                      color: selected ? palette.brandDark : palette.inkSoft,
                    ),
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

class _QuickSamplePill extends StatelessWidget {
  const _QuickSamplePill({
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
      semanticLabel: sample.chipLabel,
      child: SurfaceCard(
        radius: AppRadius.pill,
        padding: const EdgeInsets.fromLTRB(8, 7, 14, 7),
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
                size: 15,
                color: palette.brand,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                sample.chipLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.label.copyWith(
                  fontSize: 13.5,
                  color: palette.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmergencyRescueEntryRow extends StatelessWidget {
  const _EmergencyRescueEntryRow({
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final bool isTaglish;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final title = isTaglish
        ? 'Na-click o nakapagbayad na?'
        : 'Already clicked or sent money?';
    final subtitle = isTaglish
        ? 'Hakbang-hakbang na agarang tulong'
        : 'Get step-by-step emergency rescue';

    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderLg,
      semanticLabel: '$title $subtitle',
      child: SurfaceCard(
        color: palette.riskHighTint,
        noBorder: !palette.showDefaultCardBorder,
        borderColor:
            palette.showDefaultCardBorder ? palette.riskHighBorder : null,
        shadows: const [],
        radius: AppRadius.lg,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: palette.surface,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: PixelIcon(
                'shield-alert',
                size: 18,
                color: palette.riskHigh,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.label.copyWith(
                      fontSize: 14.5,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppTypography.meta.copyWith(
                      fontSize: 12.5,
                      color: palette.inkSoft,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PixelIcon(
              'chevron-right',
              size: 16,
              color: palette.riskHigh,
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentPeekRow extends StatelessWidget {
  const _RecentPeekRow({
    required this.item,
    required this.strings,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final AnalysisResult item;
  final AppStrings strings;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final riskPalette = RiskPalette.of(item.riskLevel, palette);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          if (hapticsEnabled) HapticFeedback.lightImpact();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: riskPalette.tint,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: PixelIcon(
                  riskPalette.iconName,
                  size: 16,
                  color: riskPalette.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.previewSnippet,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label.copyWith(
                        fontSize: 14.5,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${strings.riskTitle(item.riskLevel)} · ${_formatRelativeTime(item.analyzedAt, strings.isTaglish)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.meta.copyWith(
                        fontSize: 12.5,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: riskPalette.tint,
                  borderRadius: AppRadius.borderPill,
                ),
                child: Text(
                  '${item.score}',
                  style: AppTypography.monoSmall.copyWith(
                    color: riskPalette.accent,
                    fontWeight: FontWeight.w700,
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
      ),
    );
  }
}

String _formatRelativeTime(DateTime dateTime, bool isTaglish) {
  final diff = DateTime.now().difference(dateTime);
  if (diff.inMinutes < 1) return isTaglish ? 'Ngayon lang' : 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays == 1) return isTaglish ? 'Kahapon' : 'Yesterday';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[dateTime.month - 1]} ${dateTime.day}';
}
