import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../core/rules/scam_analyzer.dart';
import '../theme/app_tokens.dart';
import '../widgets/bantay_mascot.dart';
import '../widgets/confirm_modal.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';
import 'sms_thread_screen.dart';

enum _HistoryFilter { all, high, medium, low }

enum _InboxViewMode { manual, sms }

/// Tab 1: Unified History & Live Auto-Flagged SMS Inbox screen.
/// - `Manual` mode shows locally saved manual/shared scans with filter & delete.
/// - `SMS Inbox` mode reads live Android SMS threads offline, marks every thread
///   with High Risk / Suspicious / Clean badges, supports Default SMS (`ROLE_SMS`),
///   and opens full conversation threads with inline X-Ray + reply.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.history,
    required this.settings,
    required this.onOpenResult,
    required this.onDeleteHistoryItem,
    required this.onClearHistory,
    required this.onGoToCheckTab,
    this.analyzer,
    this.androidBridge,
  });

  final List<AnalysisResult> history;
  final AppSettings settings;
  final ValueChanged<AnalysisResult> onOpenResult;
  final ValueChanged<String> onDeleteHistoryItem;
  final VoidCallback onClearHistory;
  final VoidCallback onGoToCheckTab;
  final ScamAnalyzer? analyzer;
  final AndroidBridge? androidBridge;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  _InboxViewMode _mode = _InboxViewMode.manual;
  _HistoryFilter _filter = _HistoryFilter.all;

  SmsGuardStatus _smsStatus = const SmsGuardStatus();
  List<({SmsThreadSummary thread, AnalysisResult analysis})> _smsThreads =
      const [];
  bool _loadingSms = false;
  StreamSubscription<LiveSmsAlert>? _liveSmsSub;

  @override
  void initState() {
    super.initState();
    _refreshSmsState(autoSwitchIfPermitted: true);
    _liveSmsSub = widget.androidBridge?.liveSmsEventStream.listen((_) {
      _refreshSmsState(autoSwitchIfPermitted: false);
    });
  }

  @override
  void didUpdateWidget(covariant HistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.analyzer == null && widget.analyzer != null) {
      _refreshSmsState(autoSwitchIfPermitted: false);
    }
  }

  @override
  void dispose() {
    _liveSmsSub?.cancel();
    super.dispose();
  }

  Future<void> _refreshSmsState({required bool autoSwitchIfPermitted}) async {
    final bridge = widget.androidBridge;
    if (bridge == null) return;
    final status = await bridge.getSmsStatus();
    if (!mounted) return;
    setState(() => _smsStatus = status);

    if (status.hasSmsPermissions) {
      await _loadSmsThreads();
      if (mounted &&
          autoSwitchIfPermitted &&
          _smsThreads.isNotEmpty &&
          widget.history.isEmpty) {
        setState(() => _mode = _InboxViewMode.sms);
      }
    }
  }

  Future<void> _loadSmsThreads() async {
    final bridge = widget.androidBridge;
    final analyzer = widget.analyzer;
    if (bridge == null || analyzer == null) return;
    setState(() => _loadingSms = true);
    final rawThreads = await bridge.loadSmsThreads();
    if (!mounted) return;
    final analyzed = rawThreads
        .map(
          (t) => (
            thread: t,
            analysis: analyzer.analyze(
              t.body,
              source: 'sms',
              now: t.timestamp,
            ),
          ),
        )
        .toList();
    setState(() {
      _smsThreads = analyzed;
      _loadingSms = false;
    });
  }

  Future<void> _enableSmsPermissions() async {
    final bridge = widget.androidBridge;
    if (bridge == null) return;
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();
    final updated = await bridge.requestSmsPermissions();
    if (!mounted) return;
    setState(() => _smsStatus = updated);
    if (updated.hasSmsPermissions) {
      await _loadSmsThreads();
    }
  }

  Future<void> _setAsDefaultSms() async {
    final bridge = widget.androidBridge;
    if (bridge == null) return;
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();
    final updated = await bridge.requestDefaultSmsRole();
    if (!mounted) return;
    setState(() => _smsStatus = updated);
    if (updated.hasSmsPermissions) {
      await _loadSmsThreads();
    }
  }

  Future<void> _showComposeModal() async {
    final bridge = widget.androidBridge;
    final analyzer = widget.analyzer;
    if (bridge == null || analyzer == null) return;
    final recipientCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    final palette = context.palette;
    final isTl = widget.settings.language == AppLanguage.taglish;

    final sentTo = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.viewInsetsOf(sheetCtx).bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isTl ? 'Bagong SMS' : 'New SMS',
                style: AppTypography.h2.copyWith(color: palette.ink),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: recipientCtrl,
                keyboardType: TextInputType.phone,
                style: AppTypography.body.copyWith(color: palette.ink),
                decoration: InputDecoration(
                  hintText: isTl
                      ? 'Number ng padadalhan (+639...)'
                      : 'Recipient number (+639...)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bodyCtrl,
                minLines: 2,
                maxLines: 4,
                style: AppTypography.body.copyWith(color: palette.ink),
                decoration: InputDecoration(
                  hintText: isTl ? 'Mensahe...' : 'Message...',
                ),
              ),
              const SizedBox(height: 14),
              PrimaryButton(
                label: isTl ? 'Ipadala ang SMS' : 'Send SMS',
                trailingIcon: 'arrow-right',
                minHeight: 50,
                onPressed: () async {
                  final addr = recipientCtrl.text.trim();
                  final msg = bodyCtrl.text.trim();
                  if (addr.isEmpty || msg.isEmpty) return;
                  final ok = await bridge.sendSms(address: addr, body: msg);
                  if (sheetCtx.mounted) {
                    Navigator.of(sheetCtx).pop(ok ? addr : null);
                  }
                },
              ),
            ],
          ),
        );
      },
    );
    recipientCtrl.dispose();
    bodyCtrl.dispose();
    if (sentTo != null && mounted) {
      await _loadSmsThreads();
      if (mounted) _openSmsThread(sentTo);
    }
  }

  void _openSmsThread(String address) {
    final bridge = widget.androidBridge;
    final analyzer = widget.analyzer;
    if (bridge == null || analyzer == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SmsThreadScreen(
          address: address,
          settings: widget.settings,
          analyzer: analyzer,
          androidBridge: bridge,
          onInspectAnalysis: widget.onOpenResult,
        ),
      ),
    );
  }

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

  List<({SmsThreadSummary thread, AnalysisResult analysis})>
      get _filteredSmsThreads {
    return switch (_filter) {
      _HistoryFilter.all => _smsThreads,
      _HistoryFilter.high => _smsThreads
          .where((e) => e.analysis.riskLevel == RiskLevel.high)
          .toList(),
      _HistoryFilter.medium => _smsThreads
          .where((e) => e.analysis.riskLevel == RiskLevel.medium)
          .toList(),
      _HistoryFilter.low => _smsThreads
          .where((e) => e.analysis.riskLevel == RiskLevel.low)
          .toList(),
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
    final isTl = strings.isTaglish;
    final haptics = widget.settings.hapticsEnabled;
    final flaggedSmsCount = _smsThreads
        .where((e) => e.analysis.riskLevel != RiskLevel.low)
        .length;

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
                      // Header
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _mode == _InboxViewMode.sms
                                      ? 'SMS Inbox'
                                      : strings.historyTitle,
                                  style: AppTypography.h1.copyWith(
                                    color: palette.ink,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _mode == _InboxViewMode.sms
                                      ? (isTl
                                          ? 'Awtomatikong sinisiyasat offline'
                                          : 'Live offline SMS scam scanner')
                                      : strings.historySubtitle,
                                  style: AppTypography.meta.copyWith(
                                    color: palette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_mode == _InboxViewMode.manual &&
                              widget.history.isNotEmpty)
                            GhostButton(
                              label: strings.clearAll,
                              destructive: true,
                              onPressed: () => _confirmClearAll(strings),
                            )
                          else if (_mode == _InboxViewMode.sms &&
                              _smsStatus.hasSmsPermissions)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SpringButton(
                                  onPressed: _loadSmsThreads,
                                  borderRadius: AppRadius.borderPill,
                                  semanticLabel: 'Refresh SMS inbox',
                                  child: Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: palette.surface,
                                      shape: BoxShape.circle,
                                      boxShadow: palette.cardShadows,
                                    ),
                                    alignment: Alignment.center,
                                    child: PixelIcon(
                                      'refresh-cw',
                                      size: 17,
                                      color: palette.ink,
                                    ),
                                  ),
                                ),
                                if (_smsStatus.canSendSms) ...[
                                  const SizedBox(width: 8),
                                  SpringButton(
                                    onPressed: _showComposeModal,
                                    borderRadius: AppRadius.borderPill,
                                    semanticLabel: 'Compose SMS',
                                    child: Container(
                                      height: 42,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        color: palette.ctaFill,
                                        borderRadius: AppRadius.borderPill,
                                      ),
                                      alignment: Alignment.center,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          PixelIcon(
                                            'message-square',
                                            size: 15,
                                            color: palette.ctaInk,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'New',
                                            style: AppTypography.label.copyWith(
                                              fontSize: 13,
                                              color: palette.ctaInk,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Clean 2-way segmented switcher: Manual Checks | SMS Inbox
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: palette.tint,
                          borderRadius: AppRadius.borderPill,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _ModeTab(
                                label: isTl ? 'Manual' : 'Manual Scans',
                                count: widget.history.length,
                                selected: _mode == _InboxViewMode.manual,
                                onTap: () {
                                  if (haptics) HapticFeedback.selectionClick();
                                  setState(() {
                                    _mode = _InboxViewMode.manual;
                                    _filter = _HistoryFilter.all;
                                  });
                                },
                              ),
                            ),
                            Expanded(
                              child: _ModeTab(
                                label: 'SMS Inbox',
                                count: flaggedSmsCount > 0
                                    ? flaggedSmsCount
                                    : _smsThreads.length,
                                alertDot: flaggedSmsCount > 0,
                                selected: _mode == _InboxViewMode.sms,
                                onTap: () {
                                  if (haptics) HapticFeedback.selectionClick();
                                  setState(() {
                                    _mode = _InboxViewMode.sms;
                                    _filter = _HistoryFilter.all;
                                  });
                                  _refreshSmsState(
                                    autoSwitchIfPermitted: false,
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Filter pills
                      if ((_mode == _InboxViewMode.manual &&
                              widget.history.isNotEmpty) ||
                          (_mode == _InboxViewMode.sms &&
                              _smsStatus.hasSmsPermissions &&
                              _smsThreads.isNotEmpty)) ...[
                        const SizedBox(height: 14),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          child: Row(
                            children: [
                              _FilterPill(
                                label: strings.filterAll,
                                selected: _filter == _HistoryFilter.all,
                                onTap: () =>
                                    setState(() => _filter = _HistoryFilter.all),
                              ),
                              const SizedBox(width: 8),
                              _FilterPill(
                                label: strings.filterHigh,
                                dotColor: palette.riskHigh,
                                selected: _filter == _HistoryFilter.high,
                                onTap: () => setState(
                                  () => _filter = _HistoryFilter.high,
                                ),
                              ),
                              const SizedBox(width: 8),
                              _FilterPill(
                                label: strings.filterMedium,
                                dotColor: palette.riskMedium,
                                selected: _filter == _HistoryFilter.medium,
                                onTap: () => setState(
                                  () => _filter = _HistoryFilter.medium,
                                ),
                              ),
                              const SizedBox(width: 8),
                              _FilterPill(
                                label: strings.filterLow,
                                dotColor: palette.riskLow,
                                selected: _filter == _HistoryFilter.low,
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

          // Active tab body
          if (_mode == _InboxViewMode.sms)
            ..._buildSmsInboxSlivers(palette, isTl)
          else
            ..._buildManualHistorySlivers(palette, strings),

          const SliverToBoxAdapter(child: SizedBox(height: 28)),
        ],
      ),
    );
  }

  List<Widget> _buildSmsInboxSlivers(AppPalette palette, bool isTl) {
    if (!_smsStatus.hasSmsPermissions) {
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: SurfaceCard(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    children: [
                      if (widget.settings.showMascot) ...[
                        const BantayMascot(mood: BantayMood.idle, size: 96),
                        const SizedBox(height: 12),
                      ],
                      Text(
                        isTl
                            ? 'Awtomatikong Bantay sa SMS'
                            : 'Auto-Scan Incoming SMS',
                        textAlign: TextAlign.center,
                        style: AppTypography.h2.copyWith(color: palette.ink),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isTl
                            ? 'Payagan ang Hinto Muna na basahin ang SMS mo offline para mamarkahan agad ang scam texts at magpadala ng babala.'
                            : 'Allow Hinto Muna to scan incoming texts 100% offline, mark suspicious threads automatically, and alert you immediately.',
                        textAlign: TextAlign.center,
                        style:
                            AppTypography.bodySoft.copyWith(color: palette.muted),
                      ),
                      const SizedBox(height: 18),
                      PrimaryButton(
                        label: isTl
                            ? 'I-on ang SMS Listener'
                            : 'Enable Live SMS Listener',
                        leadingIcon: 'shield-check',
                        minHeight: 52,
                        onPressed: _enableSmsPermissions,
                      ),
                      const SizedBox(height: 10),
                      SecondaryButton(
                        label: isTl
                            ? 'Gawing Default SMS App'
                            : 'Set as Default SMS App',
                        leadingIcon: 'message-square',
                        minHeight: 48,
                        onPressed: _setAsDefaultSms,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ];
    }

    final threads = _filteredSmsThreads;
    return [
      // Status strip showing Default SMS Role option if not yet set
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        sliver: SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: SurfaceCard(
                color: palette.brandTint,
                borderColor: palette.brandBorder,
                shadows: const [],
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    PixelIcon(
                      'shield-check',
                      size: 18,
                      color: palette.brandDark,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _smsStatus.isDefaultSms
                            ? (isTl
                                ? 'Default SMS App active · Auto-scan offline'
                                : 'Default SMS App active · Auto-scanning offline')
                            : (isTl
                                ? 'Live SMS listener active'
                                : 'Live SMS listener active (offline)'),
                        style: AppTypography.label.copyWith(
                          fontSize: 13,
                          color: palette.brandDark,
                        ),
                      ),
                    ),
                    if (!_smsStatus.isDefaultSms) ...[
                      const SizedBox(width: 8),
                      SpringButton(
                        onPressed: _setAsDefaultSms,
                        borderRadius: AppRadius.borderPill,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: AppRadius.borderPill,
                          ),
                          child: Text(
                            'Set Default',
                            style: AppTypography.label.copyWith(
                              fontSize: 12,
                              color: palette.brand,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      if (_loadingSms && threads.isEmpty)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          ),
        )
      else if (threads.isEmpty)
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          sliver: SliverToBoxAdapter(
            child: Center(
              child: Text(
                isTl
                    ? 'Walang tugmang SMS sa filter na ito.'
                    : 'No SMS messages match this filter.',
                style: AppTypography.bodyMuted.copyWith(color: palette.muted),
              ),
            ),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverList.builder(
            itemCount: threads.length,
            itemBuilder: (context, index) {
              final entry = threads[index];
              final risk = entry.analysis.riskLevel;
              final rp = RiskPalette.of(risk, palette);
              final flagged = risk != RiskLevel.low;

              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SurfaceCard(
                      padding: EdgeInsets.zero,
                      borderColor: flagged ? rp.border : null,
                      child: InkWell(
                        borderRadius: AppRadius.borderLg,
                        onTap: () => _openSmsThread(entry.thread.address),
                        child: Padding(
                          padding: const EdgeInsets.all(15),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: flagged ? rp.tint : palette.tint,
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: PixelIcon(
                                      flagged
                                          ? rp.iconName
                                          : 'message-square',
                                      size: 18,
                                      color: flagged
                                          ? rp.accent
                                          : palette.muted,
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          entry.thread.address,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.title.copyWith(
                                            fontSize: 15.5,
                                            color: palette.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _formatRelative(
                                            entry.thread.timestamp,
                                          ),
                                          style: AppTypography.meta.copyWith(
                                            fontSize: 12,
                                            color: palette.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: flagged
                                          ? rp.tint
                                          : palette.brandTint,
                                      borderRadius: AppRadius.borderPill,
                                    ),
                                    child: Text(
                                      flagged
                                          ? '${risk == RiskLevel.high ? 'SCAM' : 'SUSPECT'} · ${entry.analysis.score}'
                                          : 'CLEAN',
                                      style: AppTypography.monoSmall.copyWith(
                                        fontSize: 10.5,
                                        color: flagged
                                            ? rp.accent
                                            : palette.brandDark,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 9),
                              Text(
                                entry.thread.body,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodySoft.copyWith(
                                  fontSize: 14,
                                  color: palette.inkSoft,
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
            },
          ),
        ),
    ];
  }

  List<Widget> _buildManualHistorySlivers(
    AppPalette palette,
    AppStrings strings,
  ) {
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

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.alertDot = false,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final bool alertDot;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: Colors.transparent,
      borderRadius: AppRadius.borderPill,
      child: InkWell(
        borderRadius: AppRadius.borderPill,
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppDurations.selection,
          constraints: const BoxConstraints(minHeight: 42),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                    fontSize: 13.5,
                    color: selected ? palette.ink : palette.muted,
                  ),
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: alertDot ? palette.riskHighTint : palette.brandTint,
                    borderRadius: AppRadius.borderPill,
                  ),
                  child: Text(
                    '$count',
                    style: AppTypography.monoSmall.copyWith(
                      fontSize: 10.5,
                      color: alertDot ? palette.riskHigh : palette.brandDark,
                    ),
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

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.dotColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: Colors.transparent,
      borderRadius: AppRadius.borderPill,
      child: InkWell(
        borderRadius: AppRadius.borderPill,
        onTap: onTap,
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
