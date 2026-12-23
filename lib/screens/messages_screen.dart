import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../core/rules/scam_analyzer.dart';
import '../theme/app_tokens.dart';
import '../widgets/bantay_mascot.dart';
import '../widgets/confirm_modal.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import 'new_message_screen.dart';
import 'sms_thread_screen.dart';

enum _InboxFilter { all, unread, alerts }

typedef _AnalyzedThread = ({SmsThreadSummary thread, AnalysisResult analysis});

/// Standalone Flagship Messages Inbox (`Messages` tab).
/// Styled like a clean native SMS client (Google Messages / iMessage) while
/// surfacing offline scam risk signals exclusively where danger exists.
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
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  SmsGuardStatus _status = const SmsGuardStatus();
  List<_AnalyzedThread> _threads = const [];
  _InboxFilter _filter = _InboxFilter.all;
  bool _loading = false;
  bool _searchFocused = false;
  String _query = '';
  StreamSubscription<LiveSmsAlert>? _liveSmsSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _searchFocus.addListener(_onSearchFocusChanged);
    _subscribeLiveSms();
    _refreshAll();
  }

  void _onSearchFocusChanged() {
    if (mounted && _searchFocused != _searchFocus.hasFocus) {
      setState(() => _searchFocused = _searchFocus.hasFocus);
    }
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
      _subscribeLiveSms();
      _refreshAll();
    } else if (oldWidget.analyzer == null && widget.analyzer != null) {
      _refreshAll();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchFocus.removeListener(_onSearchFocusChanged);
    _liveSmsSub?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _refreshAll() async {
    final status = await widget.androidBridge.getSmsStatus();
    if (!mounted) return;
    setState(() => _status = status);
    if (status.hasSmsPermissions) {
      await _loadThreads();
    }
  }

  Future<void> _loadThreads() async {
    final analyzer = widget.analyzer;
    if (analyzer == null) return;
    if (_threads.isEmpty) {
      setState(() => _loading = true);
    }
    final raw = await widget.androidBridge.loadSmsThreads();
    if (!mounted) return;

    final analyzed = raw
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

    _notifyBadgeCount(analyzed);

    setState(() {
      _threads = analyzed;
      _loading = false;
    });
  }

  void _notifyBadgeCount(List<_AnalyzedThread> list) {
    final badgeCount = list
        .where(
          (e) =>
              e.thread.unreadCount > 0 ||
              e.analysis.riskLevel != RiskLevel.low,
        )
        .length;
    widget.onUnreadOrFlaggedCountChanged?.call(badgeCount);
  }

  Future<void> _grantSmsAccess() async {
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();
    final updated = await widget.androidBridge.requestSmsPermissions();
    if (!mounted) return;
    setState(() => _status = updated);
    if (updated.hasSmsPermissions) {
      await _loadThreads();
    }
  }

  Future<void> _setDefaultSms() async {
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();
    final updated = await widget.androidBridge.requestDefaultSmsRole();
    if (!mounted) return;
    setState(() => _status = updated);
    if (updated.hasSmsPermissions) {
      await _loadThreads();
    }
  }

  Future<void> _openThread(String address, {String? contactName}) async {
    final analyzer = widget.analyzer;
    if (analyzer == null) return;
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SmsThreadScreen(
          address: address,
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

    final deleted = await widget.androidBridge.deleteSmsThread(thread.address);
    if (!mounted) return false;
    if (!deleted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isTl
                  ? 'Gawing Default SMS App muna ang Salag para makabura ng SMS.'
                  : 'Set Salag as Default SMS App to delete SMS conversations.',
            ),
          ),
        );
      return false;
    }
    return true;
  }

  Future<void> _deleteThreadFromMenu(SmsThreadSummary thread) async {
    final deleted = await _confirmAndDeleteThread(thread);
    if (!deleted || !mounted) return;
    _removeThreadLocally(thread);
    unawaited(_loadThreads());
  }

  void _removeThreadLocally(SmsThreadSummary thread) {
    final next = _threads
        .where(
          (e) =>
              !(e.thread.threadId == thread.threadId &&
                  e.thread.address == thread.address),
        )
        .toList();
    _notifyBadgeCount(next);
    setState(() => _threads = next);
  }

  Future<void> _showThreadMenu(SmsThreadSummary thread) async {
    if (widget.settings.hapticsEnabled) HapticFeedback.mediumImpact();
    final palette = context.palette;
    final isTl = widget.settings.language == AppLanguage.taglish;

    final action = await showModalBottomSheet<_ThreadMenuAction>(
      context: context,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.lineStrong,
                      borderRadius: AppRadius.borderPill,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        thread.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.title.copyWith(color: palette.ink),
                      ),
                      if (thread.contactName != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          thread.address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.meta.copyWith(
                            color: palette.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Divider(height: 1, color: palette.line),
                const SizedBox(height: 6),
                _SheetActionRow(
                  iconName: 'message-square',
                  label: isTl ? 'Buksan' : 'Open',
                  color: palette.ink,
                  onTap: () => Navigator.of(sheetCtx).pop(_ThreadMenuAction.open),
                ),
                _SheetActionRow(
                  iconName: 'phone-call',
                  label: isTl ? 'Tawagan' : 'Call',
                  color: palette.ink,
                  onTap: () => Navigator.of(sheetCtx).pop(_ThreadMenuAction.call),
                ),
                _SheetActionRow(
                  iconName: 'trash',
                  label: isTl ? 'Burahin' : 'Delete',
                  color: palette.riskHigh,
                  onTap: () =>
                      Navigator.of(sheetCtx).pop(_ThreadMenuAction.delete),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || action == null) return;
    switch (action) {
      case _ThreadMenuAction.open:
        await _openThread(thread.address, contactName: thread.contactName);
      case _ThreadMenuAction.call:
        await widget.androidBridge.openDialer(thread.address);
      case _ThreadMenuAction.delete:
        await _deleteThreadFromMenu(thread);
    }
  }

  List<_AnalyzedThread> get _filteredThreads {
    final q = _query.trim().toLowerCase();
    final qDigits = _digitsOnly(q);
    return _threads.where((entry) {
      if (q.isNotEmpty) {
        final matchName = entry.thread.displayName.toLowerCase().contains(q);
        final matchAddr = entry.thread.address.toLowerCase().contains(q);
        final matchDigits = qDigits.isNotEmpty &&
            _digitsOnly(entry.thread.address).contains(qDigits);
        final matchBody = entry.thread.body.toLowerCase().contains(q);
        if (!matchName && !matchAddr && !matchDigits && !matchBody) {
          return false;
        }
      }
      return switch (_filter) {
        _InboxFilter.all => true,
        _InboxFilter.unread => entry.thread.unreadCount > 0,
        _InboxFilter.alerts => entry.analysis.riskLevel != RiskLevel.low,
      };
    }).toList();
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

    return Scaffold(
      backgroundColor: palette.canvas,
      floatingActionButton: _status.hasSmsPermissions
          ? Padding(
              padding: EdgeInsets.only(
                bottom: FloatingPillNav.dockReservedHeight(context) + 6,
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
                  isTl ? 'Bagong SMS' : 'Start chat',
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
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                sliver: SliverToBoxAdapter(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildHeader(palette, isTl),
                          if (_status.hasSmsPermissions) ...[
                            const SizedBox(height: 14),
                            _buildSearchPill(palette, isTl),
                            const SizedBox(height: 12),
                            _buildFilterRow(
                              palette,
                              isTl,
                              unreadCount: unreadCount,
                              flaggedCount: flaggedCount,
                            ),
                            const SizedBox(height: 14),
                          ] else
                            const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (!_status.hasSmsPermissions)
                _buildPermissionSetupSliver(palette, isTl)
              else if (_loading && _threads.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                _buildThreadsSliver(palette, isTl),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: FloatingPillNav.bottomClearance(context, extra: 84),
                ),
              ),
            ],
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
        runSpacing: 8,
        children: [
          Text(
            isTl ? 'Mga Mensahe' : 'Messages',
            style: AppTypography.h1.copyWith(color: palette.ink),
          ),
          if (_status.hasSmsPermissions && !_status.isDefaultSms)
            SpringButton(
              onPressed: _setDefaultSms,
              borderRadius: AppRadius.borderPill,
              haptic: widget.settings.hapticsEnabled,
              semanticLabel: isTl ? 'Gawing Default SMS' : 'Set Default SMS',
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: palette.brandTint,
                  borderRadius: AppRadius.borderPill,
                  border: Border.all(
                    color: palette.brandBorder,
                    width: palette.cardBorderWidth,
                  ),
                ),
                child: Text(
                  'Set Default',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label.copyWith(
                    fontSize: 12.5,
                    color: palette.brandDark,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSearchPill(AppPalette palette, bool isTl) {
    final borderColor = _searchFocused
        ? palette.brand
        : (palette.showDefaultCardBorder ? palette.line : Colors.transparent);

    return AnimatedContainer(
      duration: AppDurations.selection,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadius.borderPill,
        border: Border.all(
          color: borderColor,
          width: _searchFocused ? 1.6 : palette.cardBorderWidth,
        ),
        boxShadow: palette.cardShadows,
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 8),
            child: Icon(
              Icons.search_rounded,
              size: 20,
              color: _searchFocused ? palette.brand : palette.muted,
            ),
          ),
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocus,
              onChanged: (v) => setState(() => _query = v),
              textInputAction: TextInputAction.search,
              style: AppTypography.body.copyWith(
                fontSize: 15.5,
                color: palette.ink,
              ),
              decoration: InputDecoration(
                hintText: isTl
                    ? 'Maghanap ng usapan o numero'
                    : 'Search conversations or numbers',
                hintStyle: AppTypography.bodyMuted.copyWith(
                  fontSize: 15,
                  color: palette.muted,
                ),
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
          if (_query.isNotEmpty)
            SpringButton(
              onPressed: () {
                _searchController.clear();
                setState(() => _query = '');
              },
              borderRadius: AppRadius.borderPill,
              haptic: widget.settings.hapticsEnabled,
              semanticLabel: isTl ? 'Burahin ang search' : 'Clear search',
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: PixelIcon(
                    'x-circle',
                    size: 18,
                    color: palette.muted,
                  ),
                ),
              ),
            )
          else
            const SizedBox(width: 12),
        ],
      ),
    );
  }

  Widget _buildFilterRow(
    AppPalette palette,
    bool isTl, {
    required int unreadCount,
    required int flaggedCount,
  }) {
    final haptics = widget.settings.hapticsEnabled;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          _InboxFilterPill(
            label: isTl ? 'Lahat' : 'All',
            selected: _filter == _InboxFilter.all,
            hapticsEnabled: haptics,
            onTap: () => setState(() => _filter = _InboxFilter.all),
          ),
          const SizedBox(width: 8),
          _InboxFilterPill(
            label: isTl ? 'Hindi pa nabasa' : 'Unread',
            count: unreadCount > 0 ? unreadCount : null,
            selected: _filter == _InboxFilter.unread,
            hapticsEnabled: haptics,
            onTap: () => setState(() => _filter = _InboxFilter.unread),
          ),
          const SizedBox(width: 8),
          _InboxFilterPill(
            label: 'Scam Alerts',
            dotColor: flaggedCount > 0 ? palette.riskHigh : null,
            count: flaggedCount > 0 ? flaggedCount : null,
            selected: _filter == _InboxFilter.alerts,
            hapticsEnabled: haptics,
            onTap: () => setState(() => _filter = _InboxFilter.alerts),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionSetupSliver(AppPalette palette, bool isTl) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      sliver: SliverToBoxAdapter(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              children: [
                if (widget.settings.showMascot) ...[
                  const BantayMascot(mood: BantayMood.idle, size: 110),
                  const SizedBox(height: 18),
                ],
                Text(
                  isTl ? 'I-set up ang Messages' : 'Set up Messages',
                  textAlign: TextAlign.center,
                  style: AppTypography.h2.copyWith(color: palette.ink),
                ),
                const SizedBox(height: 8),
                Text(
                  isTl
                      ? 'Magpadala at tumanggap ng regular na SMS dito, na may awtomatikong babala kapag may kahina-hinalang text.'
                      : 'Send and receive regular texts here, with automatic warnings whenever a suspicious message arrives.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySoft.copyWith(color: palette.muted),
                ),
                const SizedBox(height: 24),
                PrimaryButton(
                  label: isTl
                      ? 'Gawing Default SMS App'
                      : 'Set as Default SMS App',
                  leadingIcon: 'message-square',
                  minHeight: 54,
                  onPressed: _setDefaultSms,
                ),
                const SizedBox(height: 10),
                SecondaryButton(
                  label: isTl
                      ? 'Payagan ang SMS Listener Lang'
                      : 'Allow SMS Listener Only',
                  leadingIcon: 'shield-check',
                  minHeight: 48,
                  onPressed: _grantSmsAccess,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThreadsSliver(AppPalette palette, bool isTl) {
    final list = _filteredThreads;
    if (list.isEmpty) {
      return _buildEmptyListSliver(palette, isTl);
    }

    final isWide = MediaQuery.sizeOf(context).width > 720;

    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: isWide ? 20 : 0),
      sliver: SliverList.builder(
        itemCount: list.length,
        itemBuilder: (context, index) {
          final entry = list[index];
          final isFirst = index == 0;
          final isLast = index == list.length - 1;
          final borderRadius = isWide
              ? BorderRadius.vertical(
                  top: isFirst ? const Radius.circular(20) : Radius.zero,
                  bottom: isLast ? const Radius.circular(20) : Radius.zero,
                )
              : BorderRadius.zero;

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ClipRRect(
                borderRadius: borderRadius,
                child: Container(
                  decoration: BoxDecoration(
                    color: palette.surface,
                    border: Border(
                      top: isFirst
                          ? BorderSide(color: palette.line)
                          : BorderSide.none,
                      bottom: isLast
                          ? BorderSide(color: palette.line)
                          : BorderSide.none,
                      left: isWide
                          ? BorderSide(color: palette.line)
                          : BorderSide.none,
                      right: isWide
                          ? BorderSide(color: palette.line)
                          : BorderSide.none,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Dismissible(
                        key: ValueKey(
                          'sms_thread_${entry.thread.threadId}_${entry.thread.address}',
                        ),
                        direction: DismissDirection.endToStart,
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
                          isTaglish: isTl,
                          onTap: () => _openThread(
                            entry.thread.address,
                            contactName: entry.thread.contactName,
                          ),
                          onLongPress: () => _showThreadMenu(entry.thread),
                        ),
                      ),
                      if (!isLast)
                        Divider(
                          height: 1,
                          thickness: 1,
                          indent: 74,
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
    final String title;
    final String subtitle;
    final BantayMood mood;

    if (_query.isNotEmpty) {
      title = isTl ? 'Walang nahanap na usapan' : 'No matching conversations';
      subtitle = isTl
          ? 'Subukan ang ibang pangalan, numero, o salita.'
          : 'Try a different name, number, or keyword.';
      mood = BantayMood.idle;
    } else if (_filter == _InboxFilter.alerts) {
      title = isTl ? 'Walang scam alert' : 'No scam alerts';
      subtitle = isTl
          ? 'Walang naka-flag na usapan ngayon.'
          : 'No flagged conversations right now.';
      mood = BantayMood.calm;
    } else if (_filter == _InboxFilter.unread) {
      title = isTl ? 'Nabasa na lahat' : 'All caught up';
      subtitle = isTl
          ? 'Walang hindi pa nababasang mensahe.'
          : 'No unread conversations.';
      mood = BantayMood.calm;
    } else {
      title = isTl ? 'Wala pang mensahe' : 'No conversations yet';
      subtitle = isTl
          ? 'Pindutin ang "Bagong SMS" sa ibaba para mag-text.'
          : 'Tap "Start chat" below to send a text.';
      mood = BantayMood.idle;
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(24, 36, 24, 24),
      sliver: SliverToBoxAdapter(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              children: [
                if (widget.settings.showMascot) ...[
                  BantayMascot(mood: mood, size: 96),
                  const SizedBox(height: 14),
                ],
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppTypography.title.copyWith(color: palette.ink),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: AppTypography.meta.copyWith(color: palette.muted),
                ),
                if (_query.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  GhostButton(
                    label: isTl ? 'Burahin ang search' : 'Clear search',
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _query = '');
                    },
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

enum _ThreadMenuAction { open, call, delete }

class _ConversationRow extends StatelessWidget {
  const _ConversationRow({
    required this.thread,
    required this.analysis,
    required this.isTaglish,
    required this.onTap,
    required this.onLongPress,
  });

  final SmsThreadSummary thread;
  final AnalysisResult analysis;
  final bool isTaglish;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final risk = analysis.riskLevel;
    final flagged = risk != RiskLevel.low;
    final rp = RiskPalette.of(risk, palette);
    final unread = thread.unreadCount > 0;
    final avatarColors = _avatarPaletteFor(thread.displayName, palette);
    final badgeInk =
        palette.isDark ? palette.canvas : const Color(0xFFFFFFFF);
    final preview = thread.isIncoming
        ? thread.body
        : '${isTaglish ? 'Ikaw' : 'You'}: ${thread.body}';

    return Material(
      color: palette.surface,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 74),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 46x46 Contact / Scam Avatar
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: flagged ? rp.tint : avatarColors.bg,
                    shape: BoxShape.circle,
                    border: flagged
                        ? Border.all(color: rp.border, width: 1.2)
                        : (palette.id == AppThemeId.araw
                            ? Border.all(
                                color: avatarColors.fg.withValues(alpha: 0.38),
                                width: 1.2,
                              )
                            : null),
                  ),
                  alignment: Alignment.center,
                  child: flagged
                      ? PixelIcon(
                          rp.iconName,
                          size: 21,
                          color: rp.accent,
                        )
                      : Text(
                          _initialsFor(thread.displayName),
                          style: AppTypography.title.copyWith(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: avatarColors.fg,
                          ),
                        ),
                ),
                const SizedBox(width: 12),

                // Center Name + Micro-pill + Preview + Right Time/Badge
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                      final stackHeaderMeta =
                          textScale >= 1.5 || constraints.maxWidth < 210;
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
                        ),
                      );
                      final riskPill = flagged
                          ? Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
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
                                risk == RiskLevel.high ? 'SCAM' : 'SUSPECT',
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

class _InboxFilterPill extends StatelessWidget {
  const _InboxFilterPill({
    required this.label,
    required this.selected,
    required this.hapticsEnabled,
    required this.onTap,
    this.count,
    this.dotColor,
  });

  final String label;
  final bool selected;
  final bool hapticsEnabled;
  final VoidCallback onTap;
  final int? count;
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
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? palette.ctaFill : palette.surface,
            borderRadius: AppRadius.borderPill,
            border: selected
                ? null
                : Border.all(
                    color: palette.showDefaultCardBorder
                        ? palette.line
                        : palette.line.withValues(alpha: 0.7),
                    width: palette.cardBorderWidth,
                  ),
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
              if (count != null && count! > 0) ...[
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: AppTypography.monoSmall.copyWith(
                    fontSize: 11,
                    color: selected
                        ? palette.ctaInk.withValues(alpha: 0.85)
                        : (dotColor ?? palette.muted),
                    fontWeight: FontWeight.w700,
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

class _SheetActionRow extends StatelessWidget {
  const _SheetActionRow({
    required this.iconName,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String iconName;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: AppRadius.borderMd,
      child: InkWell(
        borderRadius: AppRadius.borderMd,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Row(
              children: [
                PixelIcon(iconName, size: 19, color: color),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: AppTypography.label.copyWith(
                      fontSize: 15.5,
                      color: color,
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
