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

enum _HistoryFilter { all, high, medium, low }

/// Dedicated Manual & Shared Scan History screen.
/// Live SMS messaging lives in its own dedicated `Messages` tab (`MessagesScreen`).
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.history,
    required this.settings,
    required this.onOpenResult,
    required this.onDeleteHistoryItem,
    required this.onClearHistory,
    required this.onGoToCheckTab,
    this.showBackButton = false,
  });

  final List<AnalysisResult> history;
  final AppSettings settings;
  final ValueChanged<AnalysisResult> onOpenResult;
  final ValueChanged<String> onDeleteHistoryItem;
  final VoidCallback onClearHistory;
  final VoidCallback onGoToCheckTab;
  final bool showBackButton;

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
      title: strings.isTaglish ? 'Burahin ang check na ito?' : 'Delete scan?',
      message: strings.isTaglish
          ? 'Mawawala ito sa history mo sa phone.'
          : 'This scan will be removed from this device.',
      confirmLabel: strings.isTaglish ? 'Burahin' : 'Delete',
      cancelLabel: strings.isTaglish ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (confirmed) widget.onDeleteHistoryItem(item.id);
  }

  Future<void> _confirmClearAll(AppStrings strings) async {
    final count = widget.history.length;
    final confirmed = await showConfirmModal(
      context: context,
      title: strings.isTaglish ? 'Burahin lahat ng history?' : 'Clear all?',
      message: strings.isTaglish
          ? 'Mabubura ang lahat ng $count na-check na mensahe.'
          : 'All $count saved scan${count == 1 ? '' : 's'} will be removed.',
      confirmLabel: strings.clearAll,
      cancelLabel: strings.isTaglish ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (confirmed) {
      widget.onClearHistory();
      if (mounted) setState(() => _filter = _HistoryFilter.all);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(widget.settings.language);
    final haptics = widget.settings.hapticsEnabled;

    final scrollContent = CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            20,
            widget.showBackButton ? 6 : 14,
            20,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.showBackButton)
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Text(
                            strings.historySubtitle,
                            style: AppTypography.meta.copyWith(
                              color: palette.muted,
                            ),
                          ),
                          if (widget.history.isNotEmpty)
                            GhostButton(
                              label: strings.clearAll,
                              destructive: true,
                              minHeight: 44,
                              onPressed: () => _confirmClearAll(strings),
                            ),
                        ],
                      )
                    else
                      Row(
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
                          if (widget.history.isNotEmpty)
                            GhostButton(
                              label: strings.clearAll,
                              destructive: true,
                              onPressed: () => _confirmClearAll(strings),
                            ),
                        ],
                      ),
                    if (widget.history.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        child: Row(
                          children: [
                            _FilterPill(
                              label: strings.filterAll,
                              selected: _filter == _HistoryFilter.all,
                              hapticsEnabled: haptics,
                              onTap: () =>
                                  setState(() => _filter = _HistoryFilter.all),
                            ),
                            const SizedBox(width: 8),
                            _FilterPill(
                              label: strings.filterHigh,
                              dotColor: palette.riskHigh,
                              selected: _filter == _HistoryFilter.high,
                              hapticsEnabled: haptics,
                              onTap: () => setState(
                                () => _filter = _HistoryFilter.high,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _FilterPill(
                              label: strings.filterMedium,
                              dotColor: palette.riskMedium,
                              selected: _filter == _HistoryFilter.medium,
                              hapticsEnabled: haptics,
                              onTap: () => setState(
                                () => _filter = _HistoryFilter.medium,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _FilterPill(
                              label: strings.filterLow,
                              dotColor: palette.riskLow,
                              selected: _filter == _HistoryFilter.low,
                              hapticsEnabled: haptics,
                              onTap: () =>
                                  setState(() => _filter = _HistoryFilter.low),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
        ),
        ..._buildBodySlivers(palette, strings),
        SliverToBoxAdapter(
          child: SizedBox(height: widget.showBackButton ? 36 : 112),
        ),
      ],
    );

    if (!widget.showBackButton) {
      return SafeArea(
        bottom: false,
        child: scrollContent,
      );
    }

    return Scaffold(
      backgroundColor: palette.canvas,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 16, 4),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Row(
                    children: [
                      SpringButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        haptic: haptics,
                        borderRadius: AppRadius.borderPill,
                        semanticLabel: strings.back,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: 48,
                            minWidth: 48,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                PixelIcon(
                                  'arrow-right',
                                  size: 18,
                                  color: palette.ink,
                                  flipX: true,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  strings.back,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.label.copyWith(
                                    fontSize: 14.5,
                                    color: palette.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          strings.historyTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.title.copyWith(
                            fontSize: 17,
                            color: palette.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(child: scrollContent),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBodySlivers(AppPalette palette, AppStrings strings) {
    if (widget.history.isEmpty) {
      return [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          sliver: SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  children: [
                    if (widget.settings.showMascot) ...[
                      const BantayMascot(mood: BantayMood.idle, size: 108),
                      const SizedBox(height: 16),
                    ],
                    Text(
                      strings.historyEmptyTitle,
                      textAlign: TextAlign.center,
                      style: AppTypography.h2.copyWith(color: palette.ink),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      strings.historyEmptyBody,
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMuted.copyWith(
                        color: palette.muted,
                      ),
                    ),
                    const SizedBox(height: 22),
                    PrimaryButton(
                      label: strings.historyEmptyCta,
                      trailingIcon: 'arrow-right',
                      minHeight: 52,
                      onPressed: widget.onGoToCheckTab,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ];
    }

    final filtered = _filteredHistory;
    if (filtered.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                strings.isTaglish
                    ? 'Walang tugmang check sa filter na ito.'
                    : 'No scans match this filter.',
                style: AppTypography.bodyMuted.copyWith(color: palette.muted),
              ),
            ),
          ),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverList.builder(
          itemCount: filtered.length,
          itemBuilder: (context, index) {
            final item = filtered[index];
            final rp = RiskPalette.of(item.riskLevel, palette);
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: StaggeredBlurReveal(
                    index: index,
                    child: SurfaceCard(
                      padding: EdgeInsets.zero,
                      child: InkWell(
                        borderRadius: AppRadius.borderLg,
                        onTap: () => widget.onOpenResult(item),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: rp.tint,
                                            borderRadius: AppRadius.borderPill,
                                          ),
                                          child: Text(
                                            '${strings.riskEyebrow(item.riskLevel)} · ${item.score}/100',
                                            style:
                                                AppTypography.monoSmall.copyWith(
                                              color: rp.accent,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          _formatRelative(item.analyzedAt),
                                          style: AppTypography.meta.copyWith(
                                            fontSize: 12,
                                            color: palette.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SpringButton(
                                    onPressed: () =>
                                        _confirmDeleteSingle(item, strings),
                                    borderRadius: AppRadius.borderPill,
                                    semanticLabel: 'Delete scan',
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
                                ],
                              ),
                              const SizedBox(height: 6),
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Text(
                                  item.previewSnippet,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodySoft.copyWith(
                                    fontSize: 14.5,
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
                ),
              ),
            );
          },
        ),
      ),
    ];
  }

  String _formatRelative(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.hapticsEnabled,
    this.dotColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool hapticsEnabled;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: Colors.transparent,
      borderRadius: AppRadius.borderPill,
      child: InkWell(
        borderRadius: AppRadius.borderPill,
        onTap: () {
          if (hapticsEnabled) HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: AppDurations.selection,
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? palette.ctaFill : palette.surface,
            borderRadius: AppRadius.borderPill,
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
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: AppTypography.label.copyWith(
                  fontSize: 13,
                  color: selected ? palette.ctaInk : palette.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
