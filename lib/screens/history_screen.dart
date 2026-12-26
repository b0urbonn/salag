import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import '../widgets/confirm_modal.dart';
import '../widgets/face_region_overlay.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Top-level filter categories for Unified History (Text checks + Call/Photo scans).
enum HistoryFilter { all, texts, calls }

sealed class _UnifiedHistoryEntry {
  const _UnifiedHistoryEntry();
  DateTime get sortTime;
  String get selectionKey;
}

class _TextHistoryItem extends _UnifiedHistoryEntry {
  const _TextHistoryItem(this.result);
  final AnalysisResult result;
  @override
  DateTime get sortTime => result.analyzedAt;
  @override
  String get selectionKey => 'text:${result.id}';
}

class _CallGuardHistoryItem extends _UnifiedHistoryEntry {
  const _CallGuardHistoryItem(this.entry);
  final CallGuardHistoryEntry entry;
  @override
  DateTime get sortTime => entry.timestamp;
  @override
  String get selectionKey => 'cg:${entry.id}';
}

/// Unified History screen merging Text Scans (`AnalysisResult`) and Video Call
/// Guard / Photo Scans (`CallGuardHistoryEntry`) into one clean, airy
/// chronological timeline with a concise summary count line, instant
/// [GuardiaSearchPill] search, single-row category filters, single delete,
/// multi-select, Select All, and bulk delete.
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
    this.onDeleteBulkHistory,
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
  final Future<void> Function({
    required List<String> textIds,
    required List<CallGuardHistoryEntry> callGuardEntries,
  })? onDeleteBulkHistory;
  final VoidCallback onClearHistory;
  final VoidCallback? onClearAllHistory;
  final VoidCallback onGoToCheckTab;
  final bool showBackButton;
  final HistoryFilter initialFilter;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  late HistoryFilter _filter;
  String _searchQuery = '';
  bool _selectionMode = false;
  final Set<String> _selectedKeys = <String>{};
  bool _busyDeleting = false;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant HistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectionMode) {
      final validKeys = <String>{
        ...widget.history.map((e) => 'text:${e.id}'),
        ...widget.callGuardHistory.map((e) => 'cg:${e.id}'),
      };
      _selectedKeys.removeWhere((k) => !validKeys.contains(k));
      if (validKeys.isEmpty) {
        _selectionMode = false;
        _selectedKeys.clear();
      }
    }
  }

  int get _totalCount =>
      widget.history.length + widget.callGuardHistory.length;

  int get _highRiskCount {
    final highTexts =
        widget.history.where((e) => e.riskLevel == RiskLevel.high).length;
    final deepfakeCalls = widget.callGuardHistory
        .where((e) => e.verdict == 'deepfake_alert')
        .length;
    return highTexts + deepfakeCalls;
  }

  bool _matchesQuery(
    _UnifiedHistoryEntry item,
    String query,
    AppStrings strings,
    AppPalette palette,
  ) {
    if (query.isEmpty) return true;
    final q = query.toLowerCase();

    return switch (item) {
      _TextHistoryItem(:final result) =>
        result.originalText.toLowerCase().contains(q) ||
            (result.detectedBrand?.toLowerCase().contains(q) ?? false) ||
            strings.riskTitle(result.riskLevel).toLowerCase().contains(q) ||
            strings.riskEyebrow(result.riskLevel).toLowerCase().contains(q) ||
            result.detectedUrls.any((u) => u.toLowerCase().contains(q)) ||
            result.flags.any(
              (f) =>
                  f.title.toLowerCase().contains(q) ||
                  (f.matchedSnippet?.toLowerCase().contains(q) ?? false),
            ),
      _CallGuardHistoryItem(:final entry) => () {
          final meta = CallGuardVerdictMeta.resolve(
            verdict: entry.verdict,
            palette: palette,
            isTaglish: strings.isTaglish,
            isLiveRunning: false,
          );
          return entry.verdict.toLowerCase().contains(q) ||
              entry.captureScope.toLowerCase().contains(q) ||
              entry.regionLabel.toLowerCase().contains(q) ||
              entry.source.toLowerCase().contains(q) ||
              meta.label.toLowerCase().contains(q) ||
              meta.shortBadge.toLowerCase().contains(q) ||
              formatCallGuardSourceTitle(
                entry,
                isTaglish: strings.isTaglish,
              ).toLowerCase().contains(q);
        }(),
    };
  }

  List<_UnifiedHistoryEntry> _computeFilteredEntries(
    AppStrings strings,
    AppPalette palette,
  ) {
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

    final query = _searchQuery.trim();
    final filtered = query.isEmpty
        ? List<_UnifiedHistoryEntry>.from(combined)
        : combined
            .where((entry) => _matchesQuery(entry, query, strings, palette))
            .toList(growable: true);

    filtered.sort((a, b) => b.sortTime.compareTo(a.sortTime));
    return filtered;
  }

  void _clearSearch() {
    _searchController.clear();
    if (_searchQuery.isNotEmpty) {
      setState(() => _searchQuery = '');
    }
  }

  void _enterSelectionMode({String? initialKey}) {
    if (_totalCount == 0) return;
    if (widget.settings.hapticsEnabled) HapticFeedback.mediumImpact();
    setState(() {
      _selectionMode = true;
      if (initialKey != null) {
        _selectedKeys.add(initialKey);
      }
    });
  }

  void _exitSelectionMode() {
    if (!_selectionMode && _selectedKeys.isEmpty) return;
    setState(() {
      _selectionMode = false;
      _selectedKeys.clear();
    });
  }

  void _toggleSelection(String key) {
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    setState(() {
      if (!_selectedKeys.add(key)) {
        _selectedKeys.remove(key);
      }
    });
  }

  void _toggleSelectAllVisible(List<_UnifiedHistoryEntry> visible) {
    if (visible.isEmpty) return;
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    final visibleKeys =
        visible.map((e) => e.selectionKey).toList(growable: false);
    final allSelected =
        visibleKeys.every((key) => _selectedKeys.contains(key));
    setState(() {
      if (allSelected) {
        _selectedKeys.removeAll(visibleKeys);
      } else {
        _selectedKeys.addAll(visibleKeys);
      }
    });
  }

  Future<void> _confirmBulkDelete(AppStrings strings) async {
    if (_busyDeleting || _selectedKeys.isEmpty) return;
    final textIds = widget.history
        .where((e) => _selectedKeys.contains('text:${e.id}'))
        .map((e) => e.id)
        .toList(growable: false);
    final callEntries = widget.callGuardHistory
        .where((e) => _selectedKeys.contains('cg:${e.id}'))
        .toList(growable: false);
    final count = textIds.length + callEntries.length;
    if (count == 0) return;

    final isTl = strings.isTaglish;
    final confirmed = await showConfirmModal(
      context: context,
      title: count == 1
          ? (isTl ? 'Burahin ang scan na ito?' : 'Delete scan?')
          : (isTl ? 'Burahin ang $count scan?' : 'Delete $count scans?'),
      message: count == 1
          ? (isTl
              ? 'Mabubura ito kasama ang lokal na preview sa phone mo.'
              : 'This scan and any local preview will be removed from this device.')
          : (isTl
              ? 'Mabubura ang $count napiling scan at lokal na preview sa phone mo.'
              : '$count selected scans and any local previews will be permanently removed from this device.'),
      confirmLabel: count == 1
          ? (isTl ? 'Burahin' : 'Delete')
          : (isTl ? 'Burahin ($count)' : 'Delete ($count)'),
      cancelLabel: isTl ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    if (widget.settings.hapticsEnabled) HapticFeedback.mediumImpact();
    setState(() => _busyDeleting = true);
    try {
      if (widget.onDeleteBulkHistory != null) {
        await widget.onDeleteBulkHistory!(
          textIds: textIds,
          callGuardEntries: callEntries,
        );
      } else {
        for (final id in textIds) {
          widget.onDeleteHistoryItem(id);
        }
        for (final entry in callEntries) {
          widget.onDeleteCallGuardItem?.call(entry);
        }
      }
      if (!mounted) return;
      setState(() {
        _selectionMode = false;
        _selectedKeys.clear();
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              count == 1
                  ? (isTl ? 'Nabura ang scan.' : 'Scan deleted.')
                  : (isTl ? 'Nabura ang $count scan.' : 'Deleted $count scans.'),
            ),
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _busyDeleting = false);
      }
    }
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
      _searchController.clear();
      if (mounted) {
        setState(() {
          _filter = HistoryFilter.all;
          _searchQuery = '';
          _selectionMode = false;
          _selectedKeys.clear();
        });
      }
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

  String _summarySubtitle(AppStrings strings) {
    final total = _totalCount;
    if (total == 0) return strings.historySubtitle;
    final high = _highRiskCount;
    final isTl = strings.isTaglish;
    if (high > 0) {
      return isTl
          ? '$total lokal na scan · $high mataas ang panganib'
          : '$total on-device scan${total == 1 ? '' : 's'} · $high high risk';
    }
    return isTl
        ? '$total lokal na scan sa device mo lang'
        : '$total scan${total == 1 ? '' : 's'} · stored on this device only';
  }

  Widget _buildSelectionToolbar(
    AppPalette palette,
    AppStrings strings,
    List<_UnifiedHistoryEntry> visibleEntries,
  ) {
    final isTl = strings.isTaglish;
    final haptics = widget.settings.hapticsEnabled;
    final selectedCount = _selectedKeys.length;
    final allVisibleSelected = visibleEntries.isNotEmpty &&
        visibleEntries.every((e) => _selectedKeys.contains(e.selectionKey));
    final selectedBrandInk =
        palette.isDark ? palette.brandLight : palette.brandDark;

    return SurfaceCard(
      padding: const EdgeInsets.all(12),
      radius: AppRadius.lg,
      borderColor: palette.brandBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SpringButton(
                    onPressed: _exitSelectionMode,
                    borderRadius: AppRadius.borderPill,
                    haptic: haptics,
                    semanticLabel:
                        isTl ? 'Isara ang pagpili' : 'Exit selection mode',
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: palette.tint,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: PixelIcon(
                        'x-circle',
                        size: 17,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    selectedCount == 0
                        ? (isTl ? 'Pumili ng scan' : 'Select scans')
                        : (isTl
                            ? '$selectedCount napili'
                            : '$selectedCount selected'),
                    style: AppTypography.title.copyWith(
                      fontSize: 16,
                      color: palette.ink,
                    ),
                  ),
                ],
              ),
              SpringButton(
                onPressed: visibleEntries.isEmpty
                    ? null
                    : () => _toggleSelectAllVisible(visibleEntries),
                enabled: visibleEntries.isNotEmpty,
                borderRadius: AppRadius.borderPill,
                haptic: haptics,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 36),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: allVisibleSelected
                        ? palette.brandTint
                        : palette.tint,
                    borderRadius: AppRadius.borderPill,
                    border: Border.all(
                      color: allVisibleSelected
                          ? palette.brandBorder
                          : palette.line,
                      width: palette.cardBorderWidth,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PixelIcon(
                        allVisibleSelected ? 'check-circle' : 'list-checks',
                        size: 14,
                        color: allVisibleSelected
                            ? selectedBrandInk
                            : palette.inkSoft,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        allVisibleSelected
                            ? (isTl ? 'Alisin lahat' : 'Deselect all')
                            : (isTl ? 'Piliin lahat' : 'Select all'),
                        style: AppTypography.label.copyWith(
                          fontSize: 12.5,
                          color: allVisibleSelected
                              ? selectedBrandInk
                              : palette.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(height: 1, color: palette.line),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: SpringButton(
              onPressed: (selectedCount > 0 && !_busyDeleting)
                  ? () => _confirmBulkDelete(strings)
                  : null,
              enabled: selectedCount > 0 && !_busyDeleting,
              borderRadius: AppRadius.borderPill,
              haptic: haptics,
              child: Container(
                constraints: const BoxConstraints(minHeight: 40),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: selectedCount > 0
                      ? palette.riskHighTint
                      : palette.disabledFill,
                  borderRadius: AppRadius.borderPill,
                  border: selectedCount > 0
                      ? Border.all(
                          color: palette.riskHighBorder,
                          width: palette.cardBorderWidth,
                        )
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PixelIcon(
                      'trash',
                      size: 14,
                      color: selectedCount > 0
                          ? palette.riskHigh
                          : palette.disabledInk,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      selectedCount > 0
                          ? (isTl
                              ? 'Burahin ($selectedCount)'
                              : 'Delete ($selectedCount)')
                          : (isTl ? 'Burahin' : 'Delete'),
                      style: AppTypography.label.copyWith(
                        fontSize: 13,
                        color: selectedCount > 0
                            ? palette.riskHigh
                            : palette.disabledInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(widget.settings.language);
    final isTl = strings.isTaglish;
    final haptics = widget.settings.hapticsEnabled;
    final totalCount = _totalCount;
    final callCount = widget.callGuardHistory.length;
    final visibleEntries = _computeFilteredEntries(strings, palette);
    final hasSearchQuery = _searchQuery.trim().isNotEmpty;
    final summaryText = _summarySubtitle(strings);

    final selectPillButton = totalCount > 0
        ? SpringButton(
            onPressed: () => _enterSelectionMode(),
            borderRadius: AppRadius.borderPill,
            haptic: haptics,
            semanticLabel: isTl ? 'Pumili ng history' : 'Select',
            child: Container(
              constraints: const BoxConstraints(minHeight: 36),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: AppRadius.borderPill,
                border: Border.all(
                  color: palette.line,
                  width: palette.cardBorderWidth,
                ),
                boxShadow: palette.cardShadows,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PixelIcon('list-checks', size: 14, color: palette.inkSoft),
                  const SizedBox(width: 6),
                  Text(
                    isTl ? 'Piliin' : 'Select',
                    style: AppTypography.label.copyWith(
                      fontSize: 12.5,
                      color: palette.ink,
                    ),
                  ),
                ],
              ),
            ),
          )
        : null;

    final scrollContent = CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            20,
            widget.showBackButton ? 4 : 14,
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
                    if (_selectionMode)
                      _buildSelectionToolbar(palette, strings, visibleEntries)
                    else if (widget.showBackButton)
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Text(
                            summaryText,
                            style: AppTypography.meta.copyWith(
                              color: palette.muted,
                            ),
                          ),
                          if (totalCount > 0)
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                ?selectPillButton,
                                GhostButton(
                                  label: strings.clearAll,
                                  destructive: true,
                                  minHeight: 40,
                                  onPressed: () => _confirmClearAll(strings),
                                ),
                              ],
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
                                  summaryText,
                                  style: AppTypography.meta.copyWith(
                                    color: palette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (totalCount > 0) ...[
                            ?selectPillButton,
                            const SizedBox(width: 6),
                            GhostButton(
                              label: strings.clearAll,
                              destructive: true,
                              onPressed: () => _confirmClearAll(strings),
                            ),
                          ],
                        ],
                      ),

                    // Instant Search + Single-Row Category Filters
                    if (totalCount > 0) ...[
                      if (!_selectionMode) ...[
                        const SizedBox(height: 12),
                        GuardiaSearchPill(
                          controller: _searchController,
                          hintText: isTl
                              ? 'Hanapin ang text, link, o scan...'
                              : 'Search messages, links, or scans...',
                          clearSemanticLabel:
                              isTl ? 'I-clear ang search' : 'Clear search',
                          hapticsEnabled: haptics,
                          onChanged: (value) {
                            if (value != _searchQuery) {
                              setState(() => _searchQuery = value);
                            }
                          },
                          onClear: _clearSearch,
                        ),
                      ],
                      const SizedBox(height: 12),
                      GuardiaSegmentedControl<HistoryFilter>(
                        selected: _filter,
                        darkActivePill: false,
                        hapticsEnabled: haptics,
                        onChanged: (next) => setState(() => _filter = next),
                        segments: [
                          GuardiaSegment<HistoryFilter>(
                            value: HistoryFilter.all,
                            label: strings.filterAll,
                            badgeCount: totalCount,
                          ),
                          GuardiaSegment<HistoryFilter>(
                            value: HistoryFilter.texts,
                            label: isTl ? 'Mga Text' : 'Texts',
                            badgeCount: widget.history.length,
                          ),
                          GuardiaSegment<HistoryFilter>(
                            value: HistoryFilter.calls,
                            label: isTl ? 'Call at Photo' : 'Call & Photo',
                            badgeCount: callCount,
                          ),
                        ],
                      ),
                      if (hasSearchQuery) ...[
                        const SizedBox(height: 10),
                        EditorialSectionHeader(
                          title: isTl ? 'Resulta ng paghahanap' : 'Search results',
                          countLabel: '${visibleEntries.length}/$totalCount',
                          actionLabel: isTl ? 'Burahin' : 'Reset',
                          onAction: _clearSearch,
                        ),
                      ],
                    ],
                    const SizedBox(height: 14),
                  ],
                ),
              ),
            ),
          ),
        ),
        ..._buildBodySlivers(palette, strings, visibleEntries),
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
      return PopScope(
        canPop: !_selectionMode,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _selectionMode) _exitSelectionMode();
        },
        child: SafeArea(
          bottom: false,
          child: scrollContent,
        ),
      );
    }

    return PopScope(
      canPop: !_selectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectionMode) _exitSelectionMode();
      },
      child: Scaffold(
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
                          onPressed: () {
                            if (_selectionMode) {
                              _exitSelectionMode();
                            } else {
                              Navigator.of(context).maybePop();
                            }
                          },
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
      ),
    );
  }

  List<Widget> _buildBodySlivers(
    AppPalette palette,
    AppStrings strings,
    List<_UnifiedHistoryEntry> filtered,
  ) {
    final isTl = strings.isTaglish;

    if (_totalCount == 0) {
      return [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          sliver: SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: GuardiaEmptyState(
                  iconName: 'history',
                  title: strings.historyEmptyTitle,
                  description: strings.historyEmptyBody,
                  tone: GuardiaTone.brand,
                  actionLabel: strings.historyEmptyCta,
                  actionIcon: 'arrow-right',
                  onAction: widget.onGoToCheckTab,
                ),
              ),
            ),
          ),
        ),
      ];
    }

    if (filtered.isEmpty) {
      final hasQuery = _searchQuery.trim().isNotEmpty;
      final emptyTitle = hasQuery
          ? (isTl ? 'Walang nahanap na tugma' : 'No matching scans')
          : switch (_filter) {
              HistoryFilter.texts =>
                isTl ? 'Wala pang na-check na text' : 'No text checks yet',
              HistoryFilter.calls => isTl
                  ? 'Wala pang call o photo scan'
                  : 'No call or photo scans yet',
              HistoryFilter.all =>
                isTl ? 'Walang tugmang scan' : 'No matching scans',
            };
      final emptyDesc = hasQuery
          ? (isTl
              ? 'Walang tumugma sa "${_searchQuery.trim()}". Subukan ang ibang keyword o filter.'
              : 'Nothing matched "${_searchQuery.trim()}". Try another keyword or clear your search.')
          : switch (_filter) {
              HistoryFilter.texts => isTl
                  ? 'Ang mga text message na susuriin mo sa Scam Check ay lalabas dito.'
                  : 'Suspicious texts you inspect in Scam Check will appear here.',
              HistoryFilter.calls => isTl
                  ? 'Ang mga live video call guard at photo deepfake scan ay lalabas dito.'
                  : 'Live video-call guard sessions and photo deepfake scans will appear here.',
              HistoryFilter.all => isTl
                  ? 'Subukan ang ibang filter para makita ang mga naka-save na scan.'
                  : 'Switch filters to view your saved offline scans.',
            };

      return [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          sliver: SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: GuardiaEmptyState(
                  iconName: hasQuery
                      ? 'info'
                      : (_filter == HistoryFilter.calls
                          ? 'video'
                          : 'message-square'),
                  title: emptyTitle,
                  description: emptyDesc,
                  tone: GuardiaTone.neutral,
                  compact: true,
                  actionLabel: hasQuery
                      ? (isTl ? 'I-clear ang search' : 'Clear search')
                      : (isTl ? 'Ipakita lahat' : 'Show all scans'),
                  onAction: hasQuery
                      ? _clearSearch
                      : () => setState(() => _filter = HistoryFilter.all),
                ),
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
            final selected = _selectedKeys.contains(entry.selectionKey);
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: StaggeredBlurReveal(
                    index: index,
                    maxStaggerIndex: 6,
                    child: switch (entry) {
                      _TextHistoryItem(:final result) => _buildTextCard(
                          result,
                          palette,
                          strings,
                          selectionKey: entry.selectionKey,
                          selected: selected,
                        ),
                      _CallGuardHistoryItem(:final entry) =>
                        _buildCallGuardCard(
                          entry,
                          palette,
                          strings,
                          selectionKey: 'cg:${entry.id}',
                          selected: selected,
                        ),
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

  Widget _selectionCircle(AppPalette palette, bool selected) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: selected ? palette.brand : palette.surface,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? palette.brand : palette.lineStrong,
          width: 1.6,
        ),
      ),
      alignment: Alignment.center,
      child: selected
          ? PixelIcon('check', size: 14, color: palette.onBrand)
          : null,
    );
  }

  Widget _buildTextCard(
    AnalysisResult item,
    AppPalette palette,
    AppStrings strings, {
    required String selectionKey,
    required bool selected,
  }) {
    final rp = RiskPalette.of(item.riskLevel, palette);
    final riskTone = switch (item.riskLevel) {
      RiskLevel.high => GuardiaTone.danger,
      RiskLevel.medium => GuardiaTone.warning,
      RiskLevel.low => GuardiaTone.success,
    };

    return SurfaceCard(
      padding: EdgeInsets.zero,
      color: selected
          ? palette.brandTint.withValues(alpha: palette.isDark ? 0.45 : 0.65)
          : null,
      borderColor: selected ? palette.brand : null,
      child: InkWell(
        borderRadius: AppRadius.borderLg,
        onTap: () {
          if (_selectionMode) {
            _toggleSelection(selectionKey);
          } else {
            widget.onOpenResult(item);
          }
        },
        onLongPress: () {
          if (_selectionMode) {
            _toggleSelection(selectionKey);
          } else {
            _enterSelectionMode(initialKey: selectionKey);
          }
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: TintedIconBadge(
                  iconName: rp.iconName,
                  size: 38,
                  iconSize: 18,
                  radius: 11,
                  tone: riskTone,
                ),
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
                            color: rp.tint,
                            borderRadius: AppRadius.borderPill,
                            border: palette.showDefaultCardBorder
                                ? Border.all(
                                    color: rp.border,
                                    width: palette.cardBorderWidth,
                                  )
                                : null,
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
                    const SizedBox(height: 6),
                    Text(
                      item.previewSnippet,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySoft.copyWith(
                        fontSize: 14.5,
                        color: palette.ink,
                      ),
                    ),
                    if (item.detectedUrls.isNotEmpty ||
                        item.flags.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (item.flags.isNotEmpty)
                            _CardMetaTag(
                              iconName: 'shield-alert',
                              label: strings.isTaglish
                                  ? '${item.flags.length} red flag${item.flags.length == 1 ? '' : 's'}'
                                  : '${item.flags.length} flag${item.flags.length == 1 ? '' : 's'}',
                            ),
                          if (item.detectedUrls.isNotEmpty)
                            _CardMetaTag(
                              iconName: 'link',
                              label: item.detectedUrls.length == 1
                                  ? '1 link'
                                  : '${item.detectedUrls.length} links',
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (_selectionMode)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 8, 0),
                  child: _selectionCircle(palette, selected),
                )
              else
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
        ),
      ),
    );
  }

  Widget _buildCallGuardCard(
    CallGuardHistoryEntry entry,
    AppPalette palette,
    AppStrings strings, {
    required String selectionKey,
    required bool selected,
  }) {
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
      color: selected
          ? palette.brandTint.withValues(alpha: palette.isDark ? 0.45 : 0.65)
          : null,
      borderColor: selected ? palette.brand : null,
      child: InkWell(
        borderRadius: AppRadius.borderLg,
        onTap: () {
          if (_selectionMode) {
            _toggleSelection(selectionKey);
          } else {
            _openCallGuardDetail(entry, strings);
          }
        },
        onLongPress: () {
          if (_selectionMode) {
            _toggleSelection(selectionKey);
          } else {
            _enterSelectionMode(initialKey: selectionKey);
          }
        },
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
                            border: palette.showDefaultCardBorder
                                ? Border.all(
                                    color: meta.border,
                                    width: palette.cardBorderWidth,
                                  )
                                : null,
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
                          color: palette.surfaceMuted,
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
              if (_selectionMode)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 10, 8, 0),
                  child: _selectionCircle(palette, selected),
                )
              else if (widget.onDeleteCallGuardItem != null)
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

class _CardMetaTag extends StatelessWidget {
  const _CardMetaTag({
    required this.iconName,
    required this.label,
  });

  final String iconName;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: AppRadius.borderPill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PixelIcon(iconName, size: 11, color: palette.muted),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTypography.meta.copyWith(
              fontSize: 11.5,
              color: palette.inkSoft,
            ),
          ),
        ],
      ),
    );
  }
}
