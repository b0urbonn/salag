import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import '../widgets/bantay_mascot.dart';
import '../widgets/confirm_modal.dart';
import '../widgets/face_region_overlay.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Top-level filter categories for Unified History (Text checks + Call/Photo scans).
enum HistoryFilter { all, texts, calls }

sealed class _UnifiedHistoryEntry {
  const _UnifiedHistoryEntry();
  DateTime get sortTime;
}

class _TextHistoryItem extends _UnifiedHistoryEntry {
  const _TextHistoryItem(this.result);
  final AnalysisResult result;
  @override
  DateTime get sortTime => result.analyzedAt;
}

class _CallGuardHistoryItem extends _UnifiedHistoryEntry {
  const _CallGuardHistoryItem(this.entry);
  final CallGuardHistoryEntry entry;
  @override
  DateTime get sortTime => entry.timestamp;
}

/// Unified History screen merging Text Scans (`AnalysisResult`) and Video Call
/// Guard / Photo Scans (`CallGuardHistoryEntry`) into one chronological timeline.
/// Live SMS messaging remains 100% separate in the dedicated `Messages` tab.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.history,
    this.callGuardHistory = const [],
    required this.settings,
    required this.onOpenResult,
    required this.onDeleteHistoryItem,
    this.onDeleteCallGuardItem,
    required this.onClearHistory,
    this.onClearAllHistory,
    required this.onGoToCheckTab,
    this.showBackButton = false,
    this.initialFilter = HistoryFilter.all,
  });

  final List<AnalysisResult> history;
  final List<CallGuardHistoryEntry> callGuardHistory;
  final AppSettings settings;
  final ValueChanged<AnalysisResult> onOpenResult;
  final ValueChanged<String> onDeleteHistoryItem;
  final ValueChanged<CallGuardHistoryEntry>? onDeleteCallGuardItem;
  final VoidCallback onClearHistory;
  final VoidCallback? onClearAllHistory;
  final VoidCallback onGoToCheckTab;
  final bool showBackButton;
  final HistoryFilter initialFilter;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late HistoryFilter _filter;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
  }

  int get _totalCount =>
      widget.history.length + widget.callGuardHistory.length;

  List<_UnifiedHistoryEntry> get _filteredEntries {
    final List<_UnifiedHistoryEntry> combined = switch (_filter) {
      HistoryFilter.texts =>
        widget.history.map(_TextHistoryItem.new).toList(growable: false),
      HistoryFilter.calls => widget.callGuardHistory
          .map(_CallGuardHistoryItem.new)
          .toList(growable: false),
      HistoryFilter.all => <_UnifiedHistoryEntry>[
          ...widget.history.map(_TextHistoryItem.new),
          ...widget.callGuardHistory.map(_CallGuardHistoryItem.new),
        ],
    };
    combined.sort((a, b) => b.sortTime.compareTo(a.sortTime));
    return combined;
  }

  Future<void> _confirmDeleteText(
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

  Future<void> _confirmDeleteCallGuard(
    CallGuardHistoryEntry entry,
    AppStrings strings,
  ) async {
    final confirmed = await showConfirmModal(
      context: context,
      title: strings.isTaglish ? 'Burahin ang scan na ito?' : 'Delete scan?',
      message: strings.isTaglish
          ? 'Mabubura ito kasama ang lokal na preview sa phone mo.'
          : 'This scan and its local preview will be removed from this device.',
      confirmLabel: strings.isTaglish ? 'Burahin' : 'Delete',
      cancelLabel: strings.isTaglish ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (confirmed) widget.onDeleteCallGuardItem?.call(entry);
  }

  Future<void> _confirmClearAll(AppStrings strings) async {
    final count = _totalCount;
    final confirmed = await showConfirmModal(
      context: context,
      title: strings.isTaglish ? 'Burahin lahat ng history?' : 'Clear all?',
      message: strings.isTaglish
          ? 'Mabubura ang lahat ng $count na-save na text at call/photo scan.'
          : 'All $count saved scan${count == 1 ? '' : 's'} will be removed.',
      confirmLabel: strings.clearAll,
      cancelLabel: strings.isTaglish ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (confirmed) {
      (widget.onClearAllHistory ?? widget.onClearHistory).call();
      if (mounted) setState(() => _filter = HistoryFilter.all);
    }
  }

  void _openCallGuardDetail(CallGuardHistoryEntry entry, AppStrings strings) {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    unawaited(
      showCallGuardEntryDetailSheet(
        context: context,
        entry: entry,
        isTaglish: strings.isTaglish,
        hapticsEnabled: widget.settings.hapticsEnabled,
        onDelete: widget.onDeleteCallGuardItem,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(widget.settings.language);
    final haptics = widget.settings.hapticsEnabled;
    final totalCount = _totalCount;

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
                          if (totalCount > 0)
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
                          if (totalCount > 0)
                            GhostButton(
                              label: strings.clearAll,
                              destructive: true,
                              onPressed: () => _confirmClearAll(strings),
                            ),
                        ],
                      ),
                    if (totalCount > 0) ...[
                      const SizedBox(height: 16),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        child: Row(
                          children: [
                            _FilterPill(
                              label: strings.filterAll,
                              count: totalCount,
                              selected: _filter == HistoryFilter.all,
                              hapticsEnabled: haptics,
                              onTap: () =>
                                  setState(() => _filter = HistoryFilter.all),
                            ),
                            const SizedBox(width: 8),
                            _FilterPill(
                              label: strings.isTaglish ? 'Mga Text' : 'Texts',
                              count: widget.history.length,
                              iconName: 'message-square',
                              selected: _filter == HistoryFilter.texts,
                              hapticsEnabled: haptics,
                              onTap: () => setState(
                                () => _filter = HistoryFilter.texts,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _FilterPill(
                              label: strings.isTaglish
                                  ? 'Call at Photo'
                                  : 'Call & Photo',
                              count: widget.callGuardHistory.length,
                              iconName: 'video',
                              selected: _filter == HistoryFilter.calls,
                              hapticsEnabled: haptics,
                              onTap: () => setState(
                                () => _filter = HistoryFilter.calls,
                              ),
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
          child: SizedBox(
            height: widget.showBackButton
                ? 36 + MediaQuery.paddingOf(context).bottom
                : FloatingPillNav.bottomClearance(context),
          ),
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
    if (_totalCount == 0) {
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

    final filtered = _filteredEntries;
    if (filtered.isEmpty) {
      final emptyMsg = switch (_filter) {
        HistoryFilter.texts => strings.isTaglish
            ? 'Wala pang na-check na text.'
            : 'No text checks yet.',
        HistoryFilter.calls => strings.isTaglish
            ? 'Wala pang na-scan na video call o larawan.'
            : 'No video call or photo scans yet.',
        HistoryFilter.all => strings.isTaglish
            ? 'Walang tugmang check sa filter na ito.'
            : 'No scans match this filter.',
      };
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                emptyMsg,
                textAlign: TextAlign.center,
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
            final entry = filtered[index];
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: StaggeredBlurReveal(
                    index: index,
                    maxStaggerIndex: 6,
                    child: switch (entry) {
                      _TextHistoryItem(:final result) =>
                        _buildTextCard(result, palette, strings),
                      _CallGuardHistoryItem(:final entry) =>
                        _buildCallGuardCard(entry, palette, strings),
                    },
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ];
  }

  Widget _buildTextCard(
    AnalysisResult item,
    AppPalette palette,
    AppStrings strings,
  ) {
    final rp = RiskPalette.of(item.riskLevel, palette);
    return SurfaceCard(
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
                      crossAxisAlignment: WrapCrossAlignment.center,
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
                            style: AppTypography.monoSmall.copyWith(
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
                    onPressed: () => _confirmDeleteText(item, strings),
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
    );
  }

  Widget _buildCallGuardCard(
    CallGuardHistoryEntry entry,
    AppPalette palette,
    AppStrings strings,
  ) {
    final meta = CallGuardVerdictMeta.resolve(
      verdict: entry.verdict,
      palette: palette,
      isTaglish: strings.isTaglish,
      isLiveRunning: false,
    );
    final verdictBadgeText = meta.hasReading
        ? '${meta.shortBadge} · ${entry.syntheticPercent.clamp(0, 100)}%'
        : meta.shortBadge;
    final regionBadgeText = entry.regionLabel.isNotEmpty
        ? entry.regionLabel
        : entry.captureScope;

    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: AppRadius.borderLg,
        onTap: () => _openCallGuardDetail(entry, strings),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: FaceRegionThumbnail(entry: entry, size: 52),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: meta.tint,
                            borderRadius: AppRadius.borderPill,
                          ),
                          child: Text(
                            verdictBadgeText,
                            style: AppTypography.monoSmall.copyWith(
                              color: meta.accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          _formatRelative(entry.timestamp),
                          style: AppTypography.meta.copyWith(
                            fontSize: 12,
                            color: palette.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      formatCallGuardSourceTitle(
                        entry,
                        isTaglish: strings.isTaglish,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label.copyWith(
                        fontSize: 14.5,
                        color: palette.ink,
                      ),
                    ),
                    if (regionBadgeText.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: palette.tint,
                          borderRadius: AppRadius.borderPill,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PixelIcon(
                              'scan-face',
                              size: 12,
                              color: palette.muted,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                regionBadgeText,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.meta.copyWith(
                                  fontSize: 12,
                                  color: palette.inkSoft,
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
              if (widget.onDeleteCallGuardItem != null)
                SpringButton(
                  onPressed: () => _confirmDeleteCallGuard(entry, strings),
                  borderRadius: AppRadius.borderPill,
                  semanticLabel: 'Delete call guard scan',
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
        ),
      ),
    );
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
    required this.count,
    required this.selected,
    required this.onTap,
    required this.hapticsEnabled,
    this.iconName,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final bool hapticsEnabled;
  final String? iconName;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = selected ? palette.ctaInk : palette.ink;
    final badgeBg = selected
        ? palette.ctaInk.withValues(alpha: 0.16)
        : palette.tint;
    final badgeFg = selected ? palette.ctaInk : palette.muted;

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
              if (iconName != null) ...[
                PixelIcon(
                  iconName!,
                  size: 14,
                  color: selected ? palette.ctaInk : palette.muted,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: AppTypography.label.copyWith(
                  fontSize: 13,
                  color: fg,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: AppRadius.borderPill,
                ),
                child: Text(
                  '$count',
                  style: AppTypography.monoSmall.copyWith(
                    fontSize: 11,
                    color: badgeFg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
