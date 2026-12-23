// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/learn_content.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/bantay_mascot.dart';
import '../widgets/confirm_modal.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Screen 3: Combined History ("Mga Na-check") and Learn / Hotlines / Settings
/// ("Matuto") with zero-reload segmented switching and 4-theme reactivity.
class LearnHistoryScreen extends StatefulWidget {
  const LearnHistoryScreen({
    super.key,
    required this.history,
    required this.settings,
    required this.onBigTextChanged,
    required this.onOpenResult,
    required this.onDeleteHistoryItem,
    required this.onClearHistory,
    required this.onGoToCheckTab,
    required this.onTrySampleScam,
    required this.androidBridge,
  });

  final List<AnalysisResult> history;
  final AppSettings settings;
  final ValueChanged<bool> onBigTextChanged;
  final ValueChanged<AnalysisResult> onOpenResult;
  final ValueChanged<String> onDeleteHistoryItem;
  final VoidCallback onClearHistory;
  final VoidCallback onGoToCheckTab;
  final ValueChanged<SampleScamItem> onTrySampleScam;
  final AndroidBridge androidBridge;

  @override
  State<LearnHistoryScreen> createState() => _LearnHistoryScreenState();
}

class _LearnHistoryScreenState extends State<LearnHistoryScreen> {
  int _selectedSegment = 0;

  Future<void> _confirmDeleteSingle(AnalysisResult item) async {
    final confirmed = await showConfirmModal(
      context: context,
      title: 'Burahin ang check na ito?',
      message:
          'Mawawala ito sa history mo sa phone. Hindi na ito maibabalik kapag nabura.',
      confirmLabel: 'Burahin',
      iconName: 'trash',
      destructive: true,
    );
    if (confirmed) {
      widget.onDeleteHistoryItem(item.id);
    }
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showConfirmModal(
      context: context,
      title: 'Burahin lahat ng history?',
      message:
          'Mabubura ang lahat ng ${widget.history.length} na-check na mensahe sa device na ito.',
      confirmLabel: 'Burahin Lahat',
      iconName: 'trash',
      destructive: true,
    );
    if (confirmed) {
      widget.onClearHistory();
    }
  }

  Future<void> _copyText(String text, String toastMessage) async {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(toastMessage)));
  }

  Future<void> _dialHotline(OfficialHotline hotline) async {
    final dialNumber = hotline.dialNumber;
    if (dialNumber == null || dialNumber.isEmpty) {
      await _copyText(
        hotline.contactDisplay,
        'Nakopya ang ${hotline.agency}: ${hotline.contactDisplay}',
      );
      return;
    }
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    final opened = await widget.androidBridge.openDialer(dialNumber);
    if (!mounted) return;
    if (!opened) {
      await _copyText(
        dialNumber,
        'Hindi mabuksan ang dialer. Nakopya ang $dialNumber.',
      );
    }
  }

  Future<void> _openExternalLink(String url, String fallbackCopyLabel) async {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    final opened = await widget.androidBridge.openExternalUrl(url);
    if (!mounted) return;
    if (!opened) {
      await _copyText(
        url,
        'Nakopya ang link: $fallbackCopyLabel',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final hapticsEnabled = widget.settings.hapticsEnabled;

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 116),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'History at Matuto',
                  style: AppTypography.h1.copyWith(color: palette.ink),
                ),
                const SizedBox(height: 14),

                // Pill Segmented Control
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: palette.tint,
                    borderRadius: AppRadius.borderPill,
                    border: Border.all(
                      color: palette.line,
                      width: palette.cardBorderWidth,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _SegmentPill(
                          label: 'Mga Na-check',
                          count: widget.history.length,
                          selected: _selectedSegment == 0,
                          hapticsEnabled: hapticsEnabled,
                          onTap: () => setState(() => _selectedSegment = 0),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: _SegmentPill(
                          label: 'Matuto',
                          selected: _selectedSegment == 1,
                          hapticsEnabled: hapticsEnabled,
                          onTap: () => setState(() => _selectedSegment = 1),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Zero-reload animated tab content
                AnimatedSwitcher(
                  duration: disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    if (disableAnimations) return child;
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.02),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: _selectedSegment == 0
                      ? _HistoryTab(
                          key: const ValueKey('history_tab'),
                          history: widget.history,
                          hapticsEnabled: hapticsEnabled,
                          onOpenResult: widget.onOpenResult,
                          onDeleteItem: _confirmDeleteSingle,
                          onClearAll: _confirmClearAll,
                          onGoToCheckTab: widget.onGoToCheckTab,
                        )
                      : _MatutoTab(
                          key: const ValueKey('matuto_tab'),
                          settings: widget.settings,
                          onBigTextChanged: widget.onBigTextChanged,
                          onTrySampleScam: widget.onTrySampleScam,
                          onCopyText: _copyText,
                          onDialHotline: _dialHotline,
                          onOpenExternalLink: _openExternalLink,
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

class _SegmentPill extends StatelessWidget {
  const _SegmentPill({
    required this.label,
    required this.selected,
    required this.hapticsEnabled,
    required this.onTap,
    this.count,
  });

  final String label;
  final bool selected;
  final bool hapticsEnabled;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.borderPill,
        child: InkWell(
          borderRadius: AppRadius.borderPill,
          onTap: () {
            if (!selected) {
              if (hapticsEnabled) {
                HapticFeedback.selectionClick();
              }
              onTap();
            }
          },
          child: AnimatedContainer(
            duration: disableAnimations ? Duration.zero : AppDurations.nav,
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? palette.surface : Colors.transparent,
              borderRadius: AppRadius.borderPill,
              boxShadow: selected ? palette.cardShadows : const [],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label.copyWith(
                      color: selected ? palette.ink : palette.muted,
                    ),
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color:
                          selected ? palette.brandTint : palette.tintStrong,
                      borderRadius: AppRadius.borderPill,
                    ),
                    child: Text(
                      '$count',
                      style: AppTypography.monoSmall.copyWith(
                        fontSize: 11,
                        color: selected ? palette.brandDark : palette.muted,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryTab extends StatelessWidget {
  const _HistoryTab({
    super.key,
    required this.history,
    required this.hapticsEnabled,
    required this.onOpenResult,
    required this.onDeleteItem,
    required this.onClearAll,
    required this.onGoToCheckTab,
  });

  final List<AnalysisResult> history;
  final bool hapticsEnabled;
  final ValueChanged<AnalysisResult> onOpenResult;
  final ValueChanged<AnalysisResult> onDeleteItem;
  final VoidCallback onClearAll;
  final VoidCallback onGoToCheckTab;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    if (history.isEmpty) {
      return StaggeredBlurReveal(
        index: 0,
        child: SurfaceCard(
          radius: AppRadius.xl,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BantayMascot(
                mood: BantayMood.idle,
                size: 96,
                interactive: true,
                hapticsEnabled: hapticsEnabled,
              ),
              const SizedBox(height: 16),
              Text(
                'Wala pang na-check na text',
                textAlign: TextAlign.center,
                style: AppTypography.title.copyWith(color: palette.ink),
              ),
              const SizedBox(height: 8),
              Text(
                'Ang mga sinuri mong mensahe ay mananatili lang dito sa phone mo para madaling balikan o burahin.',
                textAlign: TextAlign.center,
                style: AppTypography.bodyMuted.copyWith(color: palette.muted),
              ),
              const SizedBox(height: 22),
              PrimaryButton(
                label: 'Mag-check ng Text',
                trailingIcon: 'arrow-right',
                minHeight: 52,
                onPressed: onGoToCheckTab,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              '${history.length} na-save sa device mo',
              style: AppTypography.meta.copyWith(color: palette.muted),
            ),
            GhostButton(
              label: 'Burahin Lahat',
              leadingIcon: 'trash',
              destructive: true,
              onPressed: onClearAll,
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...List.generate(history.length, (index) {
          final item = history[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: StaggeredBlurReveal(
              index: index,
              child: _HistoryItemCard(
                item: item,
                hapticsEnabled: hapticsEnabled,
                onOpen: () => onOpenResult(item),
                onDelete: () => onDeleteItem(item),
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _HistoryItemCard extends StatelessWidget {
  const _HistoryItemCard({
    required this.item,
    required this.hapticsEnabled,
    required this.onOpen,
    required this.onDelete,
  });

  final AnalysisResult item;
  final bool hapticsEnabled;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final appPalette = context.palette;
    final riskPalette = RiskPalette.of(item.riskLevel, appPalette);
    final flagText = item.flags.isEmpty
        ? 'Walang red flag'
        : '${item.flags.length} red flag${item.flags.length > 1 ? 's' : ''}';

    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.borderLg,
        child: InkWell(
          onTap: () {
            if (hapticsEnabled) {
              HapticFeedback.lightImpact();
            }
            onOpen();
          },
          borderRadius: AppRadius.borderLg,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: riskPalette.tint,
                              borderRadius: AppRadius.borderPill,
                              border: Border.all(
                                color: riskPalette.border,
                                width: appPalette.cardBorderWidth,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: riskPalette.accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${item.riskLevel.shortLabel} · ${item.score}/100',
                                  style: AppTypography.monoSmall.copyWith(
                                    color: riskPalette.accent,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            _formatRelativeDate(item.analyzedAt),
                            style: AppTypography.meta.copyWith(
                              fontSize: 12.5,
                              color: appPalette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Tooltip(
                      message: 'Burahin',
                      child: SpringButton(
                        onPressed: onDelete,
                        haptic: hapticsEnabled,
                        borderRadius: AppRadius.borderPill,
                        semanticLabel: 'Burahin ang mensaheng ito',
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(
                            child: PixelIcon(
                              'trash',
                              size: 18,
                              color: appPalette.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    item.previewSnippet,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body.copyWith(
                      fontSize: 15,
                      height: 1.45,
                      color: appPalette.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$flagText · ${item.source == 'share' ? 'Share' : 'Paste'}',
                          style: AppTypography.meta.copyWith(
                            fontSize: 12.5,
                            color: appPalette.muted,
                          ),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Buksan',
                            style: AppTypography.label.copyWith(
                              fontSize: 13,
                              color: appPalette.brand,
                            ),
                          ),
                          const SizedBox(width: 2),
                          PixelIcon(
                            'chevron-right',
                            size: 15,
                            color: appPalette.brand,
                          ),
                        ],
                      ),
                    ],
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

class _MatutoTab extends StatelessWidget {
  const _MatutoTab({
    super.key,
    required this.settings,
    required this.onBigTextChanged,
    required this.onTrySampleScam,
    required this.onCopyText,
    required this.onDialHotline,
    required this.onOpenExternalLink,
  });

  final AppSettings settings;
  final ValueChanged<bool> onBigTextChanged;
  final ValueChanged<SampleScamItem> onTrySampleScam;
  final Future<void> Function(String text, String toastMessage) onCopyText;
  final Future<void> Function(OfficialHotline hotline) onDialHotline;
  final Future<void> Function(String url, String fallbackCopyLabel)
      onOpenExternalLink;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Big-Text Mode Settings Card
        StaggeredBlurReveal(
          index: 0,
          child: SurfaceCard(
            padding: const EdgeInsets.all(16),
            child: Semantics(
              toggled: settings.bigTextMode,
              label: 'Malaking Letra Big-Text Mode',
              child: Material(
                color: Colors.transparent,
                borderRadius: AppRadius.borderMd,
                child: InkWell(
                  borderRadius: AppRadius.borderMd,
                  onTap: () {
                    if (settings.hapticsEnabled) {
                      HapticFeedback.selectionClick();
                    }
                    onBigTextChanged(!settings.bigTextMode);
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: palette.brandTint,
                            borderRadius: AppRadius.borderSm,
                          ),
                          alignment: Alignment.center,
                          child: PixelIcon(
                            'type',
                            size: 20,
                            color: palette.brand,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Malaking Letra (Big-Text Mode)',
                                style: AppTypography.title.copyWith(
                                  color: palette.ink,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Mas malalaking text para madaling basahin ng magulang o senior',
                                style: AppTypography.meta.copyWith(
                                  fontSize: 13,
                                  color: palette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        ExcludeSemantics(
                          child: Switch.adaptive(
                            value: settings.bigTextMode,
                            onChanged: (next) {
                              if (settings.hapticsEnabled) {
                                HapticFeedback.selectionClick();
                              }
                              onBigTextChanged(next);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),

        // 2. Mga Karaniwang Scam sa Pilipinas
        Text(
          'Mga Karaniwang Scam sa Pilipinas',
          style: AppTypography.h2.copyWith(color: palette.ink),
        ),
        const SizedBox(height: 4),
        Text(
          'Alamin ang mga modus at subukan agad sa offline checker:',
          style: AppTypography.meta.copyWith(color: palette.muted),
        ),
        const SizedBox(height: 12),

        ...List.generate(LearnContent.sampleScams.length, (i) {
          final item = LearnContent.sampleScams[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: StaggeredBlurReveal(
              index: i + 1,
              child: SurfaceCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: palette.brandTint,
                            borderRadius: AppRadius.borderSm,
                          ),
                          alignment: Alignment.center,
                          child: PixelIcon(
                            item.iconName,
                            size: 20,
                            color: palette.brand,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: palette.tint,
                                borderRadius: AppRadius.borderPill,
                              ),
                              child: Text(
                                item.category.toUpperCase(),
                                style: AppTypography.eyebrow.copyWith(
                                  fontSize: 10.5,
                                  color: palette.muted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      item.title,
                      style: AppTypography.title.copyWith(color: palette.ink),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: palette.canvas,
                        borderRadius: AppRadius.borderSm,
                        border: Border.all(
                          color: palette.line,
                          width: palette.cardBorderWidth,
                        ),
                      ),
                      child: Text(
                        '"${item.message}"',
                        style: AppTypography.meta.copyWith(
                          color: palette.inkSoft,
                          fontSize: 13.5,
                          height: 1.45,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      item.lessonTaglish,
                      style: AppTypography.bodySoft.copyWith(
                        color: palette.inkSoft,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SecondaryButton(
                      label: 'Subukan sa Checker',
                      trailingIcon: 'arrow-right',
                      minHeight: 48,
                      onPressed: () => onTrySampleScam(item),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 14),

        // 3. 4 Gintong Paalala
        SurfaceCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: palette.brandTint,
                      borderRadius: AppRadius.borderSm,
                    ),
                    alignment: Alignment.center,
                    child: PixelIcon(
                      'shield-check',
                      size: 20,
                      color: palette.brand,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '4 Gintong Paalala',
                      style: AppTypography.h2.copyWith(color: palette.ink),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ...List.generate(LearnContent.goldenRules.length, (i) {
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: i < LearnContent.goldenRules.length - 1 ? 14 : 0,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: PixelIcon(
                          'check-circle',
                          size: 18,
                          color: palette.brand,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          LearnContent.goldenRules[i],
                          style: AppTypography.bodySoft.copyWith(
                            color: palette.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // 4. Mga Opisyal na Hotline (Offline)
        Text(
          'Mga Opisyal na Hotline',
          style: AppTypography.h2.copyWith(color: palette.ink),
        ),
        const SizedBox(height: 4),
        Text(
          'Naka-save offline sa app. I-tap para tumawag o kopyahin.',
          style: AppTypography.meta.copyWith(color: palette.muted),
        ),
        const SizedBox(height: 12),

        ...LearnContent.officialHotlines.map(
          (hotline) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SurfaceCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hotline.agency,
                    style: AppTypography.title.copyWith(color: palette.ink),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    hotline.role,
                    style: AppTypography.meta.copyWith(color: palette.muted),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: palette.canvas,
                      borderRadius: AppRadius.borderSm,
                      border: Border.all(
                        color: palette.line,
                        width: palette.cardBorderWidth,
                      ),
                    ),
                    child: Text(
                      hotline.contactDisplay,
                      style: AppTypography.mono.copyWith(
                        color: palette.brandDark,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      SecondaryButton(
                        label: 'Kopyahin',
                        leadingIcon: 'clipboard-copy',
                        minHeight: 48,
                        fullWidth: false,
                        onPressed: () => onCopyText(
                          hotline.dialNumber ?? hotline.contactDisplay,
                          'Nakopya ang ${hotline.agency}.',
                        ),
                      ),
                      if (hotline.dialNumber != null)
                        SecondaryButton(
                          label: 'Tawagan',
                          leadingIcon: 'phone-call',
                          minHeight: 48,
                          fullWidth: false,
                          borderColor: palette.brandBorder,
                          backgroundColor: palette.brandTint,
                          foregroundColor: palette.brandDark,
                          onPressed: () => onDialHotline(hotline),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 5. 100% Offline Privacy Promise Card
        SurfaceCard(
          color: palette.brandTint,
          borderColor: palette.brandBorder,
          shadows: const [],
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _PrivacyBadge(iconName: 'wifi-off', label: '100% Offline'),
                  _PrivacyBadge(iconName: 'lock', label: 'Zero Data Collection'),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Pribado at Ligtas sa Phone Mo Lang',
                style: AppTypography.h2.copyWith(color: palette.ink),
              ),
              const SizedBox(height: 8),
              Text(
                'Walang internet permission ang Hinto Muna. Walang server, walang account, walang ads, at walang tracker. Lahat ng sinusuring mensahe at history ay nananatili lang sa sarili mong device.',
                style: AppTypography.bodySoft.copyWith(color: palette.ink),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 6. Creator & Feedback Footer
        SurfaceCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'TUNGKOL SA APP',
                style: AppTypography.eyebrow.copyWith(color: palette.muted),
              ),
              const SizedBox(height: 6),
              Text(
                'Gawa ni Raphael Dale Ogbac · Pixel6',
                style: AppTypography.title.copyWith(color: palette.ink),
              ),
              const SizedBox(height: 6),
              Text(
                'May nakitang bagong scam text pattern sa Pilipinas na gusto mong maidagdag? Mag-send lang ng feedback o mensahe.',
                style: AppTypography.bodyMuted.copyWith(color: palette.muted),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SecondaryButton(
                    label: 'b0urbonn.github.io',
                    leadingIcon: 'globe',
                    minHeight: 48,
                    fullWidth: false,
                    onPressed: () => onOpenExternalLink(
                      'https://b0urbonn.github.io',
                      'b0urbonn.github.io',
                    ),
                  ),
                  SecondaryButton(
                    label: 'infotech.dale03@gmail.com',
                    leadingIcon: 'clipboard-copy',
                    minHeight: 48,
                    fullWidth: false,
                    onPressed: () => onCopyText(
                      'infotech.dale03@gmail.com',
                      'Nakopya ang email: infotech.dale03@gmail.com',
                    ),
                  ),
                  SecondaryButton(
                    label: 'Facebook',
                    leadingIcon: 'external-link',
                    minHeight: 48,
                    fullWidth: false,
                    onPressed: () => onOpenExternalLink(
                      'https://www.facebook.com/deyllee',
                      'facebook.com/deyllee',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PrivacyBadge extends StatelessWidget {
  const _PrivacyBadge({
    required this.iconName,
    required this.label,
  });

  final String iconName;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadius.borderPill,
        border: Border.all(
          color: palette.brandBorder,
          width: palette.cardBorderWidth,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PixelIcon(iconName, size: 14, color: palette.brandDark),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTypography.label.copyWith(
              fontSize: 12.5,
              color: palette.brandDark,
            ),
          ),
        ],
      ),
    );
  }
}

String _formatRelativeDate(DateTime dateTime) {
  final now = DateTime.now();
  final diff = now.difference(dateTime);
  if (diff.inMinutes < 1) return 'Ngayon lang';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays == 1) return 'Kahapon';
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
