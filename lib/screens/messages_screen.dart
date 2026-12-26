import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../core/rules/scam_analyzer.dart';
import '../theme/app_tokens.dart';
import '../widgets/confirm_modal.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/prominent_disclosure_dialog.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/spring_button.dart';
import '../widgets/surface_card.dart';
import 'new_message_screen.dart';
import 'sms_thread_screen.dart';

enum _InboxFilter { all, unread, alerts, otps }

class _IndexedThread {
  _IndexedThread({
    required this.thread,
    required this.analysis,
  })  : key = _threadSelectionKey(thread),
        lowerName = thread.displayName.toLowerCase(),
        lowerAddr = thread.address.toLowerCase(),
        addrDigits = _digitsOnly(thread.address),
        lowerBody = thread.body.toLowerCase(),
        safeOtpCode = thread.isIncoming
            ? extractSafeOtpCode(thread.body, analysis)
            : null;

  final SmsThreadSummary thread;
  final AnalysisResult analysis;
  final String key;
  final String lowerName;
  final String lowerAddr;
  final String addrDigits;
  final String lowerBody;

  /// Strictly non-null ONLY for verified-clean (`RiskLevel.low`, zero flags)
  /// incoming OTP texts. Never populated for flagged or suspicious threads.
  final String? safeOtpCode;
}

String _threadSelectionKey(SmsThreadSummary thread) {
  if (thread.threadId > 0) return 'tid:${thread.threadId}';
  return 'addr:${thread.address.trim()}';
}

/// Standalone Flagship Messages Inbox (`Messages` tab).
/// Combines Signal / Apple Messages craft with offline Philippine SMS scam
/// warnings, 1-tap clean OTP copy, OTP quick filter, multi-select, Select All,
/// bulk Mark Read, and bulk Delete.
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({
    super.key,
    required this.settings,
    required this.analyzer,
    required this.androidBridge,
    required this.onInspectAnalysis,
    this.onUnreadOrFlaggedCountChanged,
  });

  final AppSettings settings;
  final ScamAnalyzer? analyzer;
  final AndroidBridge androidBridge;
  final ValueChanged<AnalysisResult> onInspectAnalysis;
  final ValueChanged<int>? onUnreadOrFlaggedCountChanged;

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen>
    with WidgetsBindingObserver {
  static const int _maxAnalysisCacheEntries = 300;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final Map<String, AnalysisResult> _analysisCache = <String, AnalysisResult>{};

  SmsGuardStatus _status = const SmsGuardStatus();
  List<_IndexedThread> _threads = const [];
  _InboxFilter _filter = _InboxFilter.all;
  bool _loading = false;
  String _query = '';
  bool _selectionMode = false;
  final Set<String> _selectedKeys = <String>{};
  bool _busyBulkAction = false;
  String? _copiedOtpThreadKey;
  Timer? _copiedOtpTimer;
  int _loadGeneration = 0;
  StreamSubscription<LiveSmsAlert>? _liveSmsSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _subscribeLiveSms();
    _refreshAll();
  }

  void _subscribeLiveSms() {
    _liveSmsSub?.cancel();
    _liveSmsSub = widget.androidBridge.liveSmsEventStream.listen((_) {
      _refreshAll();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAll();
    }
  }

  @override
  void didUpdateWidget(covariant MessagesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.androidBridge != widget.androidBridge) {
      _analysisCache.clear();
      _subscribeLiveSms();
      _refreshAll();
    } else if (oldWidget.analyzer != widget.analyzer &&
        widget.analyzer != null) {
      _analysisCache.clear();
      _refreshAll();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _liveSmsSub?.cancel();
    _copiedOtpTimer?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  AnalysisResult _analyzeCached(ScamAnalyzer analyzer, SmsThreadSummary t) {
    final cacheKey =
        '${t.threadId}|${t.timestamp.millisecondsSinceEpoch}|${t.body.length}|${t.body.hashCode}';
    final cached = _analysisCache[cacheKey];
    if (cached != null && cached.originalText == t.body) {
      return cached;
    }
    final result = analyzer.analyze(
      t.body,
      source: 'sms',
      now: t.timestamp,
    );
    if (_analysisCache.length >= _maxAnalysisCacheEntries) {
      _analysisCache.clear();
    }
    _analysisCache[cacheKey] = result;
    return result;
  }

  Future<void> _refreshAll() async {
    final status = await widget.androidBridge.getSmsStatus();
    if (!mounted) return;
    setState(() => _status = status);
    if (status.hasSmsPermissions) {
      await _loadThreads();
    } else if (_selectionMode) {
      _exitSelectionMode();
    }
  }

  Future<void> _loadThreads() async {
    final analyzer = widget.analyzer;
    if (analyzer == null) return;
    final gen = ++_loadGeneration;
    if (_threads.isEmpty) {
      setState(() => _loading = true);
    }
    final raw = await widget.androidBridge.loadSmsThreads();
    if (!mounted || gen != _loadGeneration) return;

    final analyzed = raw
        .map(
          (t) => _IndexedThread(
            thread: t,
            analysis: _analyzeCached(analyzer, t),
          ),
        )
        .toList(growable: false);

    final validKeys = analyzed.map((e) => e.key).toSet();
    _selectedKeys.removeWhere((k) => !validKeys.contains(k));
    if (analyzed.isEmpty && _selectionMode) {
      _selectionMode = false;
      _selectedKeys.clear();
    }

    _notifyBadgeCount(analyzed);

    setState(() {
      _threads = analyzed;
      _loading = false;
    });
  }

  void _notifyBadgeCount(List<_IndexedThread> list) {
    final badgeCount = list
        .where(
          (e) =>
              e.thread.unreadCount > 0 ||
              e.analysis.riskLevel != RiskLevel.low,
        )
        .length;
    widget.onUnreadOrFlaggedCountChanged?.call(badgeCount);
  }

  Future<void> _copyInboxOtp(String threadKey, String otpCode) async {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    _copiedOtpTimer?.cancel();
    setState(() => _copiedOtpThreadKey = threadKey);
    _copiedOtpTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted && _copiedOtpThreadKey == threadKey) {
        setState(() => _copiedOtpThreadKey = null);
      }
    });
    final isTl = widget.settings.language == AppLanguage.taglish;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            isTl ? 'Nakopya ang OTP: $otpCode' : 'Copied OTP: $otpCode',
          ),
        ),
      );
    await Clipboard.setData(ClipboardData(text: otpCode));
  }

  void _enterSelectionMode({String? initialKey}) {
    if (_threads.isEmpty) return;
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
    _searchFocus.unfocus();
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
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      if (!_selectedKeys.add(key)) {
        _selectedKeys.remove(key);
      }
    });
  }

  void _toggleSelectAllVisible(List<_IndexedThread> visible) {
    if (visible.isEmpty) return;
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    final visibleKeys = visible.map((e) => e.key).toList(growable: false);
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

  Future<void> _bulkMarkSelectedRead() async {
    if (_busyBulkAction || _selectedKeys.isEmpty) return;
    final selectedEntries = _threads
        .where(
          (e) => _selectedKeys.contains(e.key) && e.thread.unreadCount > 0,
        )
        .toList(growable: false);
    if (selectedEntries.isEmpty) return;

    final isTl = widget.settings.language == AppLanguage.taglish;
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();

    setState(() => _busyBulkAction = true);
    try {
      final threadIds = selectedEntries
          .map((e) => e.thread.threadId)
          .where((id) => id > 0)
          .toList(growable: false);
      final addressesWithoutId = selectedEntries
          .where((e) => e.thread.threadId <= 0)
          .map((e) => e.thread.address)
          .toList(growable: false);
      final allAddresses =
          selectedEntries.map((e) => e.thread.address).toList(growable: false);

      if (selectedEntries.length == 1) {
        await widget.androidBridge.markThreadRead(
          selectedEntries.first.thread.address,
          threadId: selectedEntries.first.thread.threadId > 0
              ? selectedEntries.first.thread.threadId
              : null,
        );
      } else {
        await widget.androidBridge.markThreadsRead(
          threadIds: threadIds,
          addresses: threadIds.isEmpty ? allAddresses : addressesWithoutId,
        );
      }
      if (!mounted) return;

      _loadGeneration++;
      final markedSet = selectedEntries.map((e) => e.key).toSet();
      final next = _threads.map((entry) {
        if (!markedSet.contains(entry.key)) return entry;
        final t = entry.thread;
        return _IndexedThread(
          thread: SmsThreadSummary(
            threadId: t.threadId,
            address: t.address,
            contactName: t.contactName,
            body: t.body,
            timestamp: t.timestamp,
            isIncoming: t.isIncoming,
            isRead: true,
            messageCount: t.messageCount,
            unreadCount: 0,
          ),
          analysis: entry.analysis,
        );
      }).toList(growable: false);
      _notifyBadgeCount(next);

      setState(() {
        _threads = next;
        _selectionMode = false;
        _selectedKeys.clear();
      });

      final count = selectedEntries.length;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isTl
                  ? 'Minarkahang nabasa ang $count usapan.'
                  : 'Marked $count ${count == 1 ? 'conversation' : 'conversations'} as read.',
            ),
          ),
        );
      unawaited(_loadThreads());
    } finally {
      if (mounted) {
        setState(() => _busyBulkAction = false);
      }
    }
  }

  Future<void> _bulkDeleteSelected() async {
    if (_busyBulkAction || _selectedKeys.isEmpty) return;
    final selectedEntries = _threads
        .where((e) => _selectedKeys.contains(e.key))
        .toList(growable: false);
    if (selectedEntries.isEmpty) return;

    final isTl = widget.settings.language == AppLanguage.taglish;
    final count = selectedEntries.length;
    final singleLabel = selectedEntries.first.thread.displayName;
    final confirmed = await showConfirmModal(
      context: context,
      title: count == 1
          ? (isTl ? 'Burahin ang usapang ito?' : 'Delete conversation?')
          : (isTl ? 'Burahin ang $count usapan?' : 'Delete $count conversations?'),
      message: count == 1
          ? (isTl
              ? 'Mabubura ang lahat ng SMS mula kay $singleLabel.'
              : 'All SMS messages with $singleLabel will be permanently deleted.')
          : (isTl
              ? 'Tuluyang mabubura ang lahat ng SMS sa $count napiling usapan sa phone mo.'
              : 'All SMS messages across $count selected conversations will be permanently deleted.'),
      confirmLabel: count == 1
          ? (isTl ? 'Burahin' : 'Delete')
          : (isTl ? 'Burahin ($count)' : 'Delete ($count)'),
      cancelLabel: isTl ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    if (widget.settings.hapticsEnabled) HapticFeedback.mediumImpact();
    setState(() => _busyBulkAction = true);

    try {
      bool deletedAny = false;
      if (count == 1) {
        final t = selectedEntries.first.thread;
        deletedAny = await widget.androidBridge.deleteSmsThread(
          t.address,
          threadId: t.threadId > 0 ? t.threadId : null,
        );
      } else {
        final threadIds = selectedEntries
            .map((e) => e.thread.threadId)
            .where((id) => id > 0)
            .toList(growable: false);
        final addressesWithoutId = selectedEntries
            .where((e) => e.thread.threadId <= 0)
            .map((e) => e.thread.address)
            .toList(growable: false);
        final allAddresses = selectedEntries
            .map((e) => e.thread.address)
            .toList(growable: false);

        final deletedRows = await widget.androidBridge.deleteSmsThreads(
          threadIds: threadIds,
          addresses: threadIds.isEmpty ? allAddresses : addressesWithoutId,
        );
        deletedAny = deletedRows > 0;
      }

      if (!mounted) return;
      if (!deletedAny) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                isTl
                    ? 'Gawing Default SMS App muna ang Guardia para makabura ng SMS.'
                    : 'Set Guardia as Default SMS App to delete SMS conversations.',
              ),
            ),
          );
        return;
      }

      _loadGeneration++;
      final removedKeys = selectedEntries.map((e) => e.key).toSet();
      final next = _threads
          .where((e) => !removedKeys.contains(e.key))
          .toList(growable: false);
      _notifyBadgeCount(next);
      setState(() {
        _threads = next;
        _selectionMode = false;
        _selectedKeys.clear();
      });

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              count == 1
                  ? (isTl ? 'Nabura ang usapan.' : 'Conversation deleted.')
                  : (isTl
                      ? 'Nabura ang $count usapan.'
                      : 'Deleted $count conversations.'),
            ),
          ),
        );
      unawaited(_loadThreads());
    } finally {
      if (mounted) {
        setState(() => _busyBulkAction = false);
      }
    }
  }

  Future<void> _setDefaultSms() async {
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();
    final isTl = widget.settings.language == AppLanguage.taglish;
    if (!_status.isDefaultSms) {
      final consented = await showProminentDisclosureDialog(
        context: context,
        isTaglish: isTl,
      );
      if (!consented || !mounted) return;
    }
    var updated = await widget.androidBridge.requestDefaultSmsRole();
    if (!mounted) return;
    if (updated.isDefaultSms &&
        (!updated.hasSmsPermissions ||
            !updated.hasNotificationPermission ||
            !updated.hasContactsPermission)) {
      updated = await widget.androidBridge.requestSmsPermissions();
      if (!mounted) return;
    }
    setState(() => _status = updated);
    if (updated.hasSmsPermissions) {
      await _loadThreads();
    }
  }

  Future<void> _openThread(
    String address, {
    int? threadId,
    String? contactName,
  }) async {
    final analyzer = widget.analyzer;
    if (analyzer == null) return;
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SmsThreadScreen(
          address: address,
          threadId: (threadId != null && threadId > 0) ? threadId : null,
          contactName: contactName,
          settings: widget.settings,
          analyzer: analyzer,
          androidBridge: widget.androidBridge,
          isDefaultSms: _status.isDefaultSms,
          onInspectAnalysis: widget.onInspectAnalysis,
          onThreadMutated: _loadThreads,
        ),
      ),
    );
    if (mounted) await _loadThreads();
  }

  Future<void> _openNewMessage() async {
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();
    final created = await Navigator.of(context)
        .push<({String address, String? contactName})>(
      MaterialPageRoute<({String address, String? contactName})>(
        builder: (_) => NewMessageScreen(
          settings: widget.settings,
          androidBridge: widget.androidBridge,
        ),
      ),
    );
    if (!mounted || created == null) return;
    await _loadThreads();
    if (!mounted) return;
    await _openThread(created.address, contactName: created.contactName);
  }

  Future<bool> _confirmAndDeleteThread(SmsThreadSummary thread) async {
    final isTl = widget.settings.language == AppLanguage.taglish;
    final label = thread.displayName;
    final confirmed = await showConfirmModal(
      context: context,
      title: isTl ? 'Burahin ang usapang ito?' : 'Delete conversation?',
      message: isTl
          ? 'Mabubura ang lahat ng SMS mula kay $label.'
          : 'All SMS messages with $label will be permanently deleted.',
      confirmLabel: isTl ? 'Burahin' : 'Delete',
      cancelLabel: isTl ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (!confirmed || !mounted) return false;

    final deleted = await widget.androidBridge.deleteSmsThread(
      thread.address,
      threadId: thread.threadId > 0 ? thread.threadId : null,
    );
    if (!mounted) return false;
    if (!deleted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isTl
                  ? 'Gawing Default SMS App muna ang Guardia para makabura ng SMS.'
                  : 'Set Guardia as Default SMS App to delete SMS conversations.',
            ),
          ),
        );
      return false;
    }
    return true;
  }

  void _removeThreadLocally(SmsThreadSummary thread) {
    _loadGeneration++;
    final key = _threadSelectionKey(thread);
    final next = _threads.where((e) => e.key != key).toList(growable: false);
    _selectedKeys.remove(key);
    _notifyBadgeCount(next);
    setState(() => _threads = next);
  }

  List<_IndexedThread> get _filteredThreads {
    final q = _query.trim().toLowerCase();
    final qDigits = _digitsOnly(q);
    return _threads.where((entry) {
      if (q.isNotEmpty) {
        final matchName = entry.lowerName.contains(q);
        final matchAddr = entry.lowerAddr.contains(q);
        final matchDigits =
            qDigits.isNotEmpty && entry.addrDigits.contains(qDigits);
        final matchBody = entry.lowerBody.contains(q);
        if (!matchName && !matchAddr && !matchDigits && !matchBody) {
          return false;
        }
      }
      return switch (_filter) {
        _InboxFilter.all => true,
        _InboxFilter.unread => entry.thread.unreadCount > 0,
        _InboxFilter.alerts => entry.analysis.riskLevel != RiskLevel.low,
        _InboxFilter.otps => entry.safeOtpCode != null,
      };
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isTl = widget.settings.language == AppLanguage.taglish;
    final flaggedCount = _threads
        .where((e) => e.analysis.riskLevel != RiskLevel.low)
        .length;
    final unreadCount =
        _threads.where((e) => e.thread.unreadCount > 0).length;
    final otpCount = _threads.where((e) => e.safeOtpCode != null).length;
    final visibleThreads = _filteredThreads;
    final selectedUnreadCount = _threads
        .where(
          (e) => _selectedKeys.contains(e.key) && e.thread.unreadCount > 0,
        )
        .length;

    return PopScope(
      canPop: !_selectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectionMode) {
          _exitSelectionMode();
        }
      },
      child: Scaffold(
        backgroundColor:
            _status.hasSmsPermissions ? palette.canvas : palette.surface,
        floatingActionButton: (_status.hasSmsPermissions && !_selectionMode)
            ? Padding(
                padding: EdgeInsets.only(
                  bottom: FloatingPillNav.fabBottomOffset(context),
                ),
                child: FloatingActionButton.extended(
                  heroTag: 'compose_sms_fab',
                  onPressed: _openNewMessage,
                  backgroundColor: palette.ctaFill,
                  foregroundColor: palette.ctaInk,
                  elevation: 3,
                  shape: const StadiumBorder(),
                  icon: PixelIcon(
                    'message-square',
                    size: 19,
                    color: palette.ctaInk,
                  ),
                  label: Text(
                    isTl ? 'Bagong Mensahe' : 'New Message',
                    style: AppTypography.label.copyWith(color: palette.ctaInk),
                  ),
                ),
              )
            : null,
        body: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _refreshAll,
            color: palette.brand,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                if (!_status.hasSmsPermissions)
                  _buildPermissionSetupSliver(palette, isTl)
                else ...[
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    sliver: SliverToBoxAdapter(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 680),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_selectionMode) ...[
                                _buildSelectionBar(
                                  palette,
                                  isTl,
                                  visibleThreads: visibleThreads,
                                  selectedUnreadCount: selectedUnreadCount,
                                ),
                                const SizedBox(height: 12),
                              ] else
                                _buildHeader(palette, isTl),
                              if (!_selectionMode) ...[
                                const SizedBox(height: 14),
                                GuardiaSearchPill(
                                  controller: _searchController,
                                  focusNode: _searchFocus,
                                  hintText: isTl
                                      ? 'Maghanap ng usapan o numero'
                                      : 'Search conversations or numbers',
                                  clearSemanticLabel: isTl
                                      ? 'I-clear ang search'
                                      : 'Clear search',
                                  hapticsEnabled:
                                      widget.settings.hapticsEnabled,
                                  onChanged: (v) => setState(() => _query = v),
                                  onClear: () => setState(() => _query = ''),
                                ),
                              ],
                              const SizedBox(height: 12),
                              _buildFilterRow(
                                palette,
                                isTl,
                                unreadCount: unreadCount,
                                flaggedCount: flaggedCount,
                                otpCount: otpCount,
                              ),
                              const SizedBox(height: 14),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_loading && _threads.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: CircularProgressIndicator(color: palette.brand),
                      ),
                    )
                  else
                    _buildThreadsSliver(palette, isTl, visibleThreads),
                ],
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: FloatingPillNav.bottomClearance(context, extra: 84),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AppPalette palette, bool isTl) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const GuardiaBrandMark(),
                  const SizedBox(width: 9),
                  Flexible(
                    child: Text(
                      isTl ? 'Mga Mensahe' : 'Messages',
                      style: AppTypography.h1.copyWith(color: palette.ink),
                    ),
                  ),
                ],
              ),
              if (_status.hasSmsPermissions && !_status.isDefaultSms) ...[
                const SizedBox(height: 6),
                ProtectionStatusPill(
                  label: isTl ? 'Gawing Default SMS' : 'Set as Default SMS',
                  iconName: 'shield-alert',
                  tone: GuardiaTone.warning,
                  showDot: false,
                  compact: true,
                  onTap: _setDefaultSms,
                  semanticLabel:
                      isTl ? 'Gawing Default SMS' : 'Set as Default SMS',
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSelectionBar(
    AppPalette palette,
    bool isTl, {
    required List<_IndexedThread> visibleThreads,
    required int selectedUnreadCount,
  }) {
    final selectedCount = _selectedKeys.length;
    final allVisibleSelected = visibleThreads.isNotEmpty &&
        visibleThreads.every((e) => _selectedKeys.contains(e.key));
    final haptics = widget.settings.hapticsEnabled;
    final brandTextInk =
        palette.isDark ? palette.brandLight : palette.brandDark;

    return SurfaceCard(
      elevated: true,
      padding: const EdgeInsets.all(14),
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
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: palette.tint,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: PixelIcon(
                        'x-circle',
                        size: 18,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      selectedCount == 0
                          ? (isTl ? 'Pumili ng usapan' : 'Select chats')
                          : (isTl
                              ? '$selectedCount napili'
                              : '$selectedCount selected'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.title.copyWith(
                        fontSize: 16.5,
                        color: palette.ink,
                      ),
                    ),
                  ),
                ],
              ),
              SpringButton(
                onPressed: visibleThreads.isEmpty
                    ? null
                    : () => _toggleSelectAllVisible(visibleThreads),
                enabled: visibleThreads.isNotEmpty,
                borderRadius: AppRadius.borderPill,
                haptic: haptics,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 38),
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
                            ? brandTextInk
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
                              ? brandTextInk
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
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (selectedUnreadCount > 0)
                SpringButton(
                  onPressed: _busyBulkAction ? null : _bulkMarkSelectedRead,
                  enabled: !_busyBulkAction,
                  borderRadius: AppRadius.borderPill,
                  haptic: haptics,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 8,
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
                          'check',
                          size: 14,
                          color: brandTextInk,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isTl ? 'Markahang nabasa' : 'Mark read',
                          style: AppTypography.label.copyWith(
                            fontSize: 13,
                            color: brandTextInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              SpringButton(
                onPressed: (selectedCount > 0 && !_busyBulkAction)
                    ? _bulkDeleteSelected
                    : null,
                enabled: selectedCount > 0 && !_busyBulkAction,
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
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterRow(
    AppPalette palette,
    bool isTl, {
    required int unreadCount,
    required int flaggedCount,
    required int otpCount,
  }) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          GuardiaFilterChip(
            iconName: 'message-square',
            label: isTl ? 'Lahat' : 'All',
            count: _threads.length,
            selected: _filter == _InboxFilter.all,
            hapticsEnabled: widget.settings.hapticsEnabled,
            onTap: () => setState(() => _filter = _InboxFilter.all),
          ),
          const SizedBox(width: 8),
          GuardiaFilterChip(
            iconName: 'clock',
            label: isTl ? 'Hindi Nabasa' : 'Unread',
            count: unreadCount,
            selected: _filter == _InboxFilter.unread,
            hapticsEnabled: widget.settings.hapticsEnabled,
            onTap: () => setState(() => _filter = _InboxFilter.unread),
          ),
          const SizedBox(width: 8),
          GuardiaFilterChip(
            iconName: 'shield-alert',
            label: 'Scam Alerts',
            count: flaggedCount,
            alert: true,
            selected: _filter == _InboxFilter.alerts,
            hapticsEnabled: widget.settings.hapticsEnabled,
            onTap: () => setState(() => _filter = _InboxFilter.alerts),
          ),
          const SizedBox(width: 8),
          GuardiaFilterChip(
            iconName: 'smartphone-otp',
            label: 'OTPs',
            count: otpCount,
            selected: _filter == _InboxFilter.otps,
            hapticsEnabled: widget.settings.hapticsEnabled,
            onTap: () => setState(() => _filter = _InboxFilter.otps),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionSetupSliver(AppPalette palette, bool isTl) {
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
            decoration: BoxDecoration(
              color: palette.surface,
              border: Border(
                bottom: BorderSide(
                  color: palette.line,
                  width: palette.cardBorderWidth,
                ),
              ),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Row(
                  children: [
                    const GuardiaBrandMark(),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isTl ? 'Mga Mensahe' : 'Messages',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.h2.copyWith(
                          fontSize: 19,
                          color: palette.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 14),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isTl
                          ? 'Tukuyin ang scam at phishing texts'
                          : 'Spot scam & phishing texts',
                      style: AppTypography.h1.copyWith(
                        fontSize: 22.5,
                        letterSpacing: -0.55,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      isTl
                          ? 'Nakikita ng Guardia ang fake bank, GCash, at link scams — 100% offline.'
                          : 'Guardia spots fake bank, GCash, and phishing link texts — 100% offline.',
                      style: AppTypography.bodySoft.copyWith(
                        fontSize: 14,
                        height: 1.4,
                        color: palette.muted,
                      ),
                    ),
                    const SizedBox(height: 13),
                    Text(
                      isTl
                          ? 'Ginagamit ng Guardia ang permissions na ito nang lokal sa phone mo:'
                          : 'Guardia uses these permissions locally on your phone:',
                      style: AppTypography.label.copyWith(
                        fontSize: 13.5,
                        color: palette.inkSoft,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _PermissionPrimerRow(
                      title: isTl
                          ? 'Magpadala at magbasa ng SMS'
                          : 'Send and view SMS messages',
                      reason: isTl
                          ? 'Para mabantayan ang scam texts at makopya ang clean OTPs.'
                          : 'Spots scam texts and offers safe 1-tap OTP copy.',
                    ),
                    const SizedBox(height: 9),
                    _PermissionPrimerRow(
                      title: isTl
                          ? 'I-access ang contacts (opsyonal)'
                          : 'Access your contacts (optional)',
                      reason: isTl
                          ? 'Para ipakita ang pangalan ng kilalang nagte-text.'
                          : 'Shows saved contact names beside phone numbers.',
                    ),
                    const SizedBox(height: 9),
                    _PermissionPrimerRow(
                      title: isTl
                          ? 'Offline-First · Pribadong SMS Guard'
                          : 'Offline-First · Private SMS Guard',
                      reason: isTl
                          ? 'Nananatili sa phone mo ang SMS; bumalik sa dating app anytime.'
                          : 'Texts stay on-device; switch back to your old app anytime.',
                    ),
                    const SizedBox(height: 18),
                    PrimaryButton(
                      label: isTl
                          ? 'Gawing Default SMS App'
                          : 'Set as Default SMS App',
                      backgroundColor: palette.brand,
                      foregroundColor: palette.onBrand,
                      borderRadius: AppRadius.borderPill,
                      minHeight: 50,
                      onPressed: _setDefaultSms,
                    ),
                    const SizedBox(height: 9),
                    Text(
                      isTl
                          ? 'Opsyonal ito — gumagana pa rin ang Scam Check kahit wala ito.'
                          : 'Optional — Scam Check always works without SMS access.',
                      textAlign: TextAlign.center,
                      style: AppTypography.meta.copyWith(
                        fontSize: 12,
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
    );
  }

  Widget _buildThreadsSliver(
    AppPalette palette,
    bool isTl,
    List<_IndexedThread> list,
  ) {
    if (list.isEmpty) {
      return _buildEmptyListSliver(palette, isTl);
    }

    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPad = screenWidth > 720 ? 20.0 : 14.0;

    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPad),
      sliver: SliverList.builder(
        itemCount: list.length,
        itemBuilder: (context, index) {
          final entry = list[index];
          final isFirst = index == 0;
          final isLast = index == list.length - 1;
          final isSelected = _selectedKeys.contains(entry.key);
          final borderRadius = BorderRadius.vertical(
            top: isFirst ? const Radius.circular(AppRadius.lg) : Radius.zero,
            bottom: isLast ? const Radius.circular(AppRadius.lg) : Radius.zero,
          );
          final borderSide = BorderSide(
            color: palette.showDefaultCardBorder
                ? palette.line
                : palette.line.withValues(alpha: 0.75),
            width:
                palette.showDefaultCardBorder ? palette.cardBorderWidth : 0.75,
          );

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Container(
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: borderRadius,
                  border: Border(
                    top: isFirst ? borderSide : BorderSide.none,
                    bottom: isLast ? borderSide : BorderSide.none,
                    left: borderSide,
                    right: borderSide,
                  ),
                  boxShadow: (isFirst || isLast) ? palette.cardShadows : null,
                ),
                child: ClipRRect(
                  borderRadius: borderRadius,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Dismissible(
                        key: ValueKey('sms_thread_${entry.key}'),
                        direction: _selectionMode
                            ? DismissDirection.none
                            : DismissDirection.endToStart,
                        confirmDismiss: (_) =>
                            _confirmAndDeleteThread(entry.thread),
                        onDismissed: (_) {
                          _removeThreadLocally(entry.thread);
                          unawaited(_loadThreads());
                        },
                        background: Container(
                          color: palette.riskHigh,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const PixelIcon(
                                'trash',
                                size: 19,
                                color: Color(0xFFFFFFFF),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  isTl ? 'Burahin' : 'Delete',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.label.copyWith(
                                    color: const Color(0xFFFFFFFF),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        child: _ConversationRow(
                          thread: entry.thread,
                          analysis: entry.analysis,
                          safeOtpCode: entry.safeOtpCode,
                          otpCopied: _copiedOtpThreadKey == entry.key,
                          isTaglish: isTl,
                          hapticsEnabled: widget.settings.hapticsEnabled,
                          selectionMode: _selectionMode,
                          selected: isSelected,
                          onCopyOtp: entry.safeOtpCode == null
                              ? null
                              : () => _copyInboxOtp(
                                    entry.key,
                                    entry.safeOtpCode!,
                                  ),
                          onTap: () {
                            if (_selectionMode) {
                              _toggleSelection(entry.key);
                            } else {
                              _openThread(
                                entry.thread.address,
                                threadId: entry.thread.threadId,
                                contactName: entry.thread.contactName,
                              );
                            }
                          },
                          onLongPress: () {
                            if (_selectionMode) {
                              _toggleSelection(entry.key);
                            } else {
                              _enterSelectionMode(initialKey: entry.key);
                            }
                          },
                        ),
                      ),
                      if (!isLast)
                        Divider(
                          height: 1,
                          thickness: 1,
                          indent: 72,
                          endIndent: 16,
                          color: palette.line,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyListSliver(AppPalette palette, bool isTl) {
    final String iconName;
    final GuardiaTone tone;
    final String title;
    final String description;
    final String? actionLabel;
    final VoidCallback? onAction;

    if (_query.isNotEmpty) {
      iconName = 'message-square';
      tone = GuardiaTone.neutral;
      title = isTl ? 'Walang nahanap na usapan' : 'No matching conversations';
      description = isTl
          ? 'Subukan ang ibang pangalan, numero, o salita.'
          : 'Try a different name, number, or keyword.';
      actionLabel = isTl ? 'I-clear ang search' : 'Clear search';
      onAction = () {
        _searchController.clear();
        setState(() => _query = '');
      };
    } else if (_filter == _InboxFilter.alerts) {
      iconName = 'shield-check';
      tone = GuardiaTone.success;
      title = isTl ? 'Walang scam alert' : 'No scam alerts';
      description = isTl
          ? 'Walang naka-flag na usapan ngayon.'
          : 'No flagged conversations right now.';
      actionLabel = null;
      onAction = null;
    } else if (_filter == _InboxFilter.unread) {
      iconName = 'check-circle';
      tone = GuardiaTone.brand;
      title = isTl ? 'Nabasa na lahat' : 'All caught up';
      description = isTl
          ? 'Walang hindi pa nababasang mensahe.'
          : 'No unread conversations right now.';
      actionLabel = null;
      onAction = null;
    } else if (_filter == _InboxFilter.otps) {
      iconName = 'smartphone-otp';
      tone = GuardiaTone.brand;
      title = isTl ? 'Walang clean OTP ngayon' : 'No clean OTPs yet';
      description = isTl
          ? 'Lalabas dito ang verified-clean OTP codes mula sa bangko o apps.'
          : 'Verified-clean OTP codes from banks and apps appear here for 1-tap copy.';
      actionLabel = null;
      onAction = null;
    } else {
      iconName = 'message-square';
      tone = GuardiaTone.brand;
      title = isTl ? 'Wala pang mensahe' : 'No conversations yet';
      description = isTl
          ? 'Pindutin ang "Bagong Mensahe" sa ibaba para mag-text.'
          : 'Tap "New Message" below to send a text.';
      actionLabel = null;
      onAction = null;
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      sliver: SliverToBoxAdapter(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: GuardiaEmptyState(
              iconName: iconName,
              tone: tone,
              title: title,
              description: description,
              secondaryActionLabel: actionLabel,
              onSecondaryAction: onAction,
              framed: true,
            ),
          ),
        ),
      ),
    );
  }
}

class _PermissionPrimerRow extends StatelessWidget {
  const _PermissionPrimerRow({
    required this.title,
    required this.reason,
  });

  final String title;
  final String reason;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: PixelIcon(
            'check',
            size: 17,
            color: palette.brand,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: AppTypography.title.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                reason,
                style: AppTypography.meta.copyWith(
                  fontSize: 13,
                  height: 1.32,
                  color: palette.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ConversationRow extends StatelessWidget {
  const _ConversationRow({
    required this.thread,
    required this.analysis,
    required this.safeOtpCode,
    required this.otpCopied,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.selectionMode,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
    this.onCopyOtp,
  });

  final SmsThreadSummary thread;
  final AnalysisResult analysis;
  final String? safeOtpCode;
  final bool otpCopied;
  final bool isTaglish;
  final bool hapticsEnabled;
  final bool selectionMode;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback? onCopyOtp;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final risk = analysis.riskLevel;
    final flagged = risk != RiskLevel.low;
    final rp = RiskPalette.of(risk, palette);
    final unread = thread.unreadCount > 0;
    final avatarColors = _avatarPaletteFor(thread.displayName, palette);
    final badgeInk = palette.onBrand;
    final brandTextInk =
        palette.isDark ? palette.brandLight : palette.brandDark;
    final preview = thread.isIncoming
        ? thread.body
        : '${isTaglish ? 'Ikaw' : 'You'}: ${thread.body}';
    final rowBg = selected
        ? palette.brandTint.withValues(alpha: palette.isDark ? 0.45 : 0.65)
        : palette.surface;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final showInlineOtpPill =
        !selectionMode && !flagged && safeOtpCode != null && onCopyOtp != null;

    Widget buildNormalAvatar() {
      final circle = Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: avatarColors.bg,
          shape: BoxShape.circle,
          border: palette.id == AppThemeId.araw
              ? Border.all(
                  color: avatarColors.fg.withValues(alpha: 0.38),
                  width: 1.2,
                )
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          _initialsFor(thread.displayName),
          style: AppTypography.title.copyWith(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            color: avatarColors.fg,
          ),
        ),
      );

      if (safeOtpCode == null) return circle;

      return Stack(
        clipBehavior: Clip.none,
        children: [
          circle,
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: 17,
              height: 17,
              decoration: BoxDecoration(
                color: palette.brand,
                shape: BoxShape.circle,
                border: Border.all(color: rowBg, width: 2),
              ),
              alignment: Alignment.center,
              child: PixelIcon(
                'shield-check',
                size: 9.5,
                color: palette.onBrand,
              ),
            ),
          ),
        ],
      );
    }

    return Material(
      color: rowBg,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 74),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              crossAxisAlignment: showInlineOtpPill
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: [
                // 46x46 Contact / Risk Avatar or Selection Checkbox
                Padding(
                  padding: EdgeInsets.only(top: showInlineOtpPill ? 2 : 0),
                  child: AnimatedSwitcher(
                    duration: disableAnimations
                        ? Duration.zero
                        : const Duration(milliseconds: 160),
                    child: selectionMode
                        ? Container(
                            key: ValueKey('sel_${selected ? 'on' : 'off'}'),
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: selected ? palette.brand : palette.tint,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected
                                    ? palette.brand
                                    : palette.lineStrong,
                                width: 1.6,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: selected
                                ? PixelIcon('check', size: 20, color: badgeInk)
                                : null,
                          )
                        : KeyedSubtree(
                            key: ValueKey('avatar_${risk.name}'),
                            child: flagged
                                ? TintedIconBadge(
                                    iconName: risk == RiskLevel.high
                                        ? 'shield-ban'
                                        : 'shield-alert',
                                    size: 46,
                                    iconSize: 21,
                                    tone: risk == RiskLevel.high
                                        ? GuardiaTone.danger
                                        : GuardiaTone.warning,
                                    borderColor: rp.border,
                                    circular: true,
                                  )
                                : buildNormalAvatar(),
                          ),
                  ),
                ),
                const SizedBox(width: 12),

                // Center Name + Semantic Pill + Preview + 1-Tap Clean OTP Pill
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final textScale =
                          MediaQuery.textScalerOf(context).scale(1.0);
                      final stackHeaderMeta =
                          textScale >= 1.5 || constraints.maxWidth < 200;
                      final timeText = _formatRelativeTime(
                        thread.timestamp,
                        isTaglish: isTaglish,
                      );
                      final timeWidget = Text(
                        timeText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.meta.copyWith(
                          fontSize: 12,
                          color: unread ? palette.brand : palette.muted,
                          fontWeight:
                              unread ? FontWeight.w700 : FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      );
                      final riskPill = flagged
                          ? Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6.5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: rp.tint,
                                borderRadius: AppRadius.borderPill,
                                border: Border.all(
                                  color: rp.border,
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                risk == RiskLevel.high ? 'SCAM' : 'CAUTION',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.monoSmall.copyWith(
                                  fontSize: 10,
                                  letterSpacing: 0.4,
                                  fontWeight: FontWeight.w700,
                                  color: rp.accent,
                                ),
                              ),
                            )
                          : null;

                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (stackHeaderMeta) ...[
                            Text(
                              thread.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.title.copyWith(
                                fontSize: 16,
                                fontWeight:
                                    unread ? FontWeight.w700 : FontWeight.w600,
                                color: palette.ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                ?riskPill,
                                timeWidget,
                              ],
                            ),
                          ] else
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          thread.displayName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.title.copyWith(
                                            fontSize: 16,
                                            fontWeight: unread
                                                ? FontWeight.w700
                                                : FontWeight.w600,
                                            color: palette.ink,
                                          ),
                                        ),
                                      ),
                                      if (riskPill != null) ...[
                                        const SizedBox(width: 6),
                                        riskPill,
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                timeWidget,
                              ],
                            ),
                          const SizedBox(height: 3),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  preview,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodySoft.copyWith(
                                    fontSize: 14,
                                    height: 1.38,
                                    fontWeight: unread
                                        ? FontWeight.w500
                                        : FontWeight.w400,
                                    color: unread ? palette.ink : palette.muted,
                                  ),
                                ),
                              ),
                              if (unread) ...[
                                const SizedBox(width: 10),
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minWidth: 22,
                                      minHeight: 22,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.brand,
                                      borderRadius: AppRadius.borderPill,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      thread.unreadCount > 99
                                          ? '99+'
                                          : '${thread.unreadCount}',
                                      style: AppTypography.monoSmall.copyWith(
                                        fontSize: 11,
                                        height: 1.1,
                                        letterSpacing: 0,
                                        fontWeight: FontWeight.w700,
                                        color: badgeInk,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (showInlineOtpPill) ...[
                            const SizedBox(height: 8),
                            SpringButton(
                              onPressed: onCopyOtp,
                              borderRadius: AppRadius.borderPill,
                              haptic: hapticsEnabled,
                              semanticLabel: isTaglish
                                  ? 'Kopyahin OTP $safeOtpCode'
                                  : 'Copy OTP $safeOtpCode',
                              child: AnimatedContainer(
                                duration: disableAnimations
                                    ? Duration.zero
                                    : AppDurations.selection,
                                curve: Curves.easeOutCubic,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: otpCopied
                                      ? palette.brand
                                      : palette.brandTint,
                                  borderRadius: AppRadius.borderPill,
                                  border: Border.all(
                                    color: otpCopied
                                        ? palette.brand
                                        : palette.brandBorder,
                                    width: palette.cardBorderWidth,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    PixelIcon(
                                      otpCopied ? 'check' : 'smartphone-otp',
                                      size: 13.5,
                                      color: otpCopied
                                          ? palette.onBrand
                                          : brandTextInk,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        otpCopied
                                            ? (isTaglish
                                                ? 'Nakopya $safeOtpCode'
                                                : 'Copied $safeOtpCode')
                                            : (isTaglish
                                                ? 'Kopyahin OTP $safeOtpCode'
                                                : 'Copy OTP $safeOtpCode'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.monoSmall.copyWith(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: otpCopied
                                              ? palette.onBrand
                                              : brandTextInk,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      );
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

String _digitsOnly(String raw) => raw.replaceAll(RegExp(r'[^0-9]'), '');

String _initialsFor(String name) {
  final words = name
      .trim()
      .split(RegExp(r'[\s\-_]+'))
      .map((w) => w.replaceAll(RegExp(r'[^A-Za-z]'), ''))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.length >= 2) {
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }
  if (words.length == 1) {
    final w = words.first;
    return w.substring(0, w.length >= 2 ? 2 : 1).toUpperCase();
  }
  final digits = _digitsOnly(name);
  if (digits.length >= 2) return digits.substring(digits.length - 2);
  if (digits.length == 1) return digits;
  return '#';
}

({Color bg, Color fg}) _avatarPaletteFor(String seed, AppPalette palette) {
  const lightSwatches = [
    (bg: Color(0xFFDCEEE9), fg: Color(0xFF0A5C4C)), // teal
    (bg: Color(0xFFE2E8F6), fg: Color(0xFF2B417A)), // indigo-slate
    (bg: Color(0xFFF6E3DA), fg: Color(0xFF8C3A1B)), // terracotta
    (bg: Color(0xFFE0EFE4), fg: Color(0xFF235B32)), // forest
    (bg: Color(0xFFF5E9D3), fg: Color(0xFF7B4A0C)), // amber-brown
    (bg: Color(0xFFF0E1EB), fg: Color(0xFF6D2E59)), // plum-slate
  ];
  const darkSwatches = [
    (bg: Color(0xFF173830), fg: Color(0xFF7CE2C8)),
    (bg: Color(0xFF1E2942), fg: Color(0xFFA8BEFA)),
    (bg: Color(0xFF3E2218), fg: Color(0xFFF5AE92)),
    (bg: Color(0xFF1A3521), fg: Color(0xFF8EE0A2)),
    (bg: Color(0xFF3B2B14), fg: Color(0xFFF5CA7A)),
    (bg: Color(0xFF351D2E), fg: Color(0xFFEFA6D5)),
  ];

  var hash = 0;
  for (final code in seed.trim().toLowerCase().codeUnits) {
    hash = (hash * 31 + code) & 0x7FFFFFFF;
  }
  final swatches = palette.isDark ? darkSwatches : lightSwatches;
  return swatches[hash % swatches.length];
}

String _formatRelativeTime(DateTime dt, {required bool isTaglish}) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final date = DateTime(dt.year, dt.month, dt.day);
  final dayDiff = today.difference(date).inDays;

  if (dayDiff == 0) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m ${dt.hour >= 12 ? 'PM' : 'AM'}';
  }
  if (dayDiff == 1) {
    return isTaglish ? 'Kahapon' : 'Yesterday';
  }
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
  final monthLabel = months[(dt.month - 1).clamp(0, 11)];
  if (dt.year == now.year) {
    return '$monthLabel ${dt.day}';
  }
  return '$monthLabel ${dt.day}, ${dt.year}';
}
