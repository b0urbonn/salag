// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import '../widgets/bantay_mascot.dart';
import '../widgets/confirm_modal.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

enum _HistoryFilter {
  all,
  high,
  medium,
  low,
}

/// Tab 1: Dedicated History screen with risk-level filter pills,
/// clean borderless scan cards, and an open-canvas empty state.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.history,
    required this.settings,
    required this.onOpenResult,
    required this.onDeleteHistoryItem,
    required this.onClearHistory,
    required this.onGoToCheckTab,
  });

  final List<AnalysisResult> history;
  final AppSettings settings;
  final ValueChanged<AnalysisResult> onOpenResult;
  final ValueChanged<String> onDeleteHistoryItem;
  final VoidCallback onClearHistory;
  final VoidCallback onGoToCheckTab;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  _HistoryFilter _filter = _HistoryFilter.all;

  List<AnalysisResult> get _filteredHistory {
    return switch (_filter) {
      _HistoryFilter.all => widget.history,
      _HistoryFilter.high =>
        widget.history.where((e) => e.riskLevel == RiskLevel.high).toList(),
      _HistoryFilter.medium =>
        widget.history.where((e) => e.riskLevel == RiskLevel.medium).toList(),
      _HistoryFilter.low =>
        widget.history.where((e) => e.riskLevel == RiskLevel.low).toList(),
    };
  }

  Future<void> _confirmDeleteSingle(
    AnalysisResult item,
    AppStrings strings,
  ) async {
    final confirmed = await showConfirmModal(
      context: context,
      title: strings.isTaglish
          ? 'Burahin ang check na ito?'
          : 'Delete this scan?',
      message: strings.isTaglish
          ? 'Mawawala ito sa history mo sa phone. Hindi na ito maibabalik kapag nabura.'
          : 'This scan will be permanently removed from your device.',
      confirmLabel: strings.isTaglish ? 'Burahin' : 'Delete',
      cancelLabel: strings.isTaglish ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (confirmed) {
      widget.onDeleteHistoryItem(item.id);
    }
  }

  Future<void> _confirmClearAll(AppStrings strings) async {
    final count = widget.history.length;
    final confirmed = await showConfirmModal(
      context: context,
      title: strings.isTaglish
          ? 'Burahin lahat ng history?'
          : 'Clear all history?',
      message: strings.isTaglish
          ? 'Mabubura ang lahat ng $count na-check na mensahe sa device na ito.'
          : 'All $count saved scan${count == 1 ? '' : 's'} will be removed from this device.',
      confirmLabel: strings.clearAll,
      cancelLabel: strings.isTaglish ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (confirmed) {
      widget.onClearHistory();
      if (mounted) {
        setState(() => _filter = _HistoryFilter.all);
      }
    }
  }

  void _selectFilter(_HistoryFilter next) {
    if (_filter == next) return;
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    setState(() => _filter = next);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(widget.settings.language);
    final haptics = widget.settings.hapticsEnabled;
    final hasAnyHistory = widget.history.isNotEmpty;
    final filtered = _filteredHistory;

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header row
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.historyTitle,
                                  style: AppTypography.h1.copyWith(
                                    color: palette.ink,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  strings.historySubtitle,
                                  style: AppTypography.meta.copyWith(
                                    color: palette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (hasAnyHistory) ...[
                            const SizedBox(width: 8),
                            GhostButton(
                              label: strings.clearAll,
                              destructive: true,
                              onPressed: () => _confirmClearAll(strings),
                            ),
                          ],
                        ],
                      ),

                      // Horizontal filter pills (shown when history exists)
                      if (hasAnyHistory) ...[
                        const SizedBox(height: 16),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          child: Row(
                            children: [
                              _FilterPill(
                                label: strings.filterAll,
                                count: widget.history.length,
                                selected: _filter == _HistoryFilter.all,
                                hapticsEnabled: haptics,
                                onTap: () => _selectFilter(_HistoryFilter.all),
                              ),
                              const SizedBox(width: 8),
                              _FilterPill(
                                label: strings.filterHigh,
                                dotColor: palette.riskHigh,
                                selected: _filter == _HistoryFilter.high,
                                hapticsEnabled: haptics,
                                onTap: () => _selectFilter(_HistoryFilter.high),
                              ),
                              const SizedBox(width: 8),
                              _FilterPill(
                                label: strings.filterMedium,
                                dotColor: palette.riskMedium,
                                selected: _filter == _HistoryFilter.medium,
                                hapticsEnabled: haptics,
                                onTap: () =>
                                    _selectFilter(_HistoryFilter.medium),
                              ),
                              const SizedBox(width: 8),
                              _FilterPill(
                                label: strings.filterLow,
                                dotColor: palette.riskLow,
                                selected: _filter == _HistoryFilter.low,
                                hapticsEnabled: haptics,
                                onTap: () => _selectFilter(_HistoryFilter.low),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Body content
          if (!hasAnyHistory)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 24, 28, 36),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: StaggeredBlurReveal(
                      index: 0,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.settings.showMascot)
                            BantayMascot(
                              mood: BantayMood.idle,
                              size: 108,
                              interactive: true,
                              hapticsEnabled: haptics,
                            )
                          else
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: palette.brandTint,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: PixelIcon(
                                'clock',
                                size: 28,
                                color: palette.brand,
                              ),
                            ),
                          const SizedBox(height: 18),
                          Text(
                            strings.historyEmptyTitle,
                            textAlign: TextAlign.center,
                            style: AppTypography.h2.copyWith(
                              color: palette.ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            strings.historyEmptyBody,
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyMuted.copyWith(
                              color: palette.muted,
                            ),
                          ),
                          const SizedBox(height: 24),
                          PrimaryButton(
                            label: strings.historyEmptyCta,
                            trailingIcon: 'arrow-right',
                            minHeight: 52,
                            fullWidth: false,
                            onPressed: widget.onGoToCheckTab,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            )
          else if (filtered.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 32, 28, 36),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: palette.tint,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: PixelIcon(
                            'shield-check',
                            size: 24,
                            color: palette.muted,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          strings.isTaglish
                              ? 'Walang resulta sa filter na ito'
                              : 'No scans in this category',
                          textAlign: TextAlign.center,
                          style: AppTypography.title.copyWith(
                            color: palette.ink,
                          ),
                        ),
                        const SizedBox(height: 14),
                        SecondaryButton(
                          label: strings.isTaglish
                              ? 'Ipakita lahat'
                              : 'Show all scans',
                          fullWidth: false,
                          minHeight: 46,
                          onPressed: () => _selectFilter(_HistoryFilter.all),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              sliver: SliverList.builder(
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final item = filtered[index];
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: StaggeredBlurReveal(
                          index: index,
                          maxStaggerIndex: 5,
                          child: _HistoryCard(
                            item: item,
                            strings: strings,
                            hapticsEnabled: haptics,
                            onOpen: () => widget.onOpenResult(item),
                            onDelete: () =>
                                _confirmDeleteSingle(item, strings),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.hapticsEnabled,
    required this.onTap,
    this.dotColor,
    this.count,
  });

  final String label;
  final bool selected;
  final bool hapticsEnabled;
  final VoidCallback onTap;
  final Color? dotColor;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: SpringButton(
        onPressed: onTap,
        haptic: false,
        borderRadius: AppRadius.borderPill,
        child: AnimatedContainer(
          duration: disableAnimations ? Duration.zero : AppDurations.selection,
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? palette.ctaFill : palette.surface,
            borderRadius: AppRadius.borderPill,
            border: selected
                ? null
                : (palette.showDefaultCardBorder
                    ? Border.all(
                        color: palette.line,
                        width: palette.cardBorderWidth,
                      )
                    : null),
            boxShadow: selected ? const [] : palette.cardShadows,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dotColor != null) ...[
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: selected ? palette.ctaInk : dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
              ],
              Text(
                label,
                style: AppTypography.label.copyWith(
                  fontSize: 13.5,
                  color: selected ? palette.ctaInk : palette.inkSoft,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: AppTypography.monoSmall.copyWith(
                    fontSize: 11.5,
                    color: selected
                        ? palette.ctaInk.withValues(alpha: 0.78)
                        : palette.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.item,
    required this.strings,
    required this.hapticsEnabled,
    required this.onOpen,
    required this.onDelete,
  });

  final AnalysisResult item;
  final AppStrings strings;
  final bool hapticsEnabled;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final riskPalette = RiskPalette.of(item.riskLevel, palette);
    final flagCount = item.flags.length;
    final flagSummary = flagCount == 0
        ? (strings.isTaglish ? 'Walang red flag' : 'No red flags')
        : '$flagCount ${flagCount == 1 ? 'red flag' : 'red flags'}';
    final sourceLabel = switch (item.source) {
      'share' => strings.fromShareChip,
      'sample' => 'Sample',
      _ => strings.isTaglish ? 'Paste' : 'Pasted',
    };

    return SurfaceCard(
      padding: EdgeInsets.zero,
      radius: AppRadius.lg,
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.borderLg,
        child: InkWell(
          borderRadius: AppRadius.borderLg,
          onTap: () {
            if (hapticsEnabled) HapticFeedback.lightImpact();
            onOpen();
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row: colored risk dot + mono score pill + relative time + delete button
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
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: riskPalette.tint,
                              borderRadius: AppRadius.borderPill,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: riskPalette.accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${item.score}/100',
                                  style: AppTypography.monoSmall.copyWith(
                                    color: riskPalette.accent,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            _formatRelativeDate(
                              item.analyzedAt,
                              strings.isTaglish,
                            ),
                            style: AppTypography.meta.copyWith(
                              fontSize: 12.5,
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Tooltip(
                      message: strings.isTaglish ? 'Burahin' : 'Delete',
                      child: SpringButton(
                        onPressed: onDelete,
                        haptic: hapticsEnabled,
                        borderRadius: AppRadius.borderPill,
                        semanticLabel: strings.isTaglish
                            ? 'Burahin ang mensaheng ito'
                            : 'Delete this scan',
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Center(
                            child: PixelIcon(
                              'trash',
                              size: 17,
                              color: palette.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                // 2-line preview + trailing chevron
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          item.previewSnippet,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.body.copyWith(
                            fontSize: 15,
                            height: 1.44,
                            color: palette.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      PixelIcon(
                        'chevron-right',
                        size: 16,
                        color: palette.muted,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Quiet meta line
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    '${strings.riskTitle(item.riskLevel)} · $flagSummary · $sourceLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta.copyWith(
                      fontSize: 12.5,
                      color: palette.muted,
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

String _formatRelativeDate(DateTime dateTime, bool isTaglish) {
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
