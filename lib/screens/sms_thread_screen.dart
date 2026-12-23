import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../core/rules/scam_analyzer.dart';
import '../theme/app_tokens.dart';
import '../widgets/confirm_modal.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';

/// Full two-way SMS conversation screen with clean modern chat bubbles,
/// date dividers, quiet semantic alerts on flagged incoming messages,
/// long-press message actions, and a real SMS reply composer.
class SmsThreadScreen extends StatefulWidget {
  const SmsThreadScreen({
    super.key,
    required this.address,
    required this.settings,
    required this.analyzer,
    required this.androidBridge,
    required this.onInspectAnalysis,
    this.contactName,
    this.isDefaultSms = false,
    this.onThreadMutated,
  });

  final String address;
  final String? contactName;
  final AppSettings settings;
  final ScamAnalyzer analyzer;
  final AndroidBridge androidBridge;
  final ValueChanged<AnalysisResult> onInspectAnalysis;
  final bool isDefaultSms;
  final VoidCallback? onThreadMutated;

  @override
  State<SmsThreadScreen> createState() => _SmsThreadScreenState();
}

class _ThreadEntry {
  const _ThreadEntry({
    required this.message,
    required this.analysis,
    this.isPending = false,
  });

  final SmsChatMessage message;
  final AnalysisResult? analysis;
  final bool isPending;
}

class _SmsThreadScreenState extends State<SmsThreadScreen> {
  final TextEditingController _replyController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<_ThreadEntry> _entries = const [];
  final List<SmsChatMessage> _recentlySent = [];
  RiskLevel _highestRisk = RiskLevel.low;
  bool _loading = true;
  bool _sending = false;
  int _replyLength = 0;
  StreamSubscription<LiveSmsAlert>? _liveSub;

  String? get _trimmedContactName {
    final raw = widget.contactName?.trim();
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }

  String get _displayName => _trimmedContactName ?? widget.address;

  bool get _hasDraft => _replyController.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _replyController.addListener(_onReplyChanged);
    _markReadAndLoad(initialLoad: true);
    _liveSub = widget.androidBridge.liveSmsEventStream.listen((event) {
      if (_matchesThreadAddress(event.sender, widget.address)) {
        _markReadAndLoad(initialLoad: false);
      }
    });
  }

  void _onReplyChanged() {
    final nextLen = _replyController.text.length;
    if (nextLen != _replyLength) {
      setState(() => _replyLength = nextLen);
    }
  }

  bool _matchesThreadAddress(String incomingSender, String threadAddress) {
    final a = incomingSender.trim().toLowerCase();
    final b = threadAddress.trim().toLowerCase();
    if (a.isEmpty || b.isEmpty) return false;
    if (a == b) return true;
    final digitsA = a.replaceAll(RegExp(r'[^0-9]'), '');
    final digitsB = b.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsA.length >= 10 && digitsB.length >= 10) {
      return digitsA.substring(digitsA.length - 10) ==
          digitsB.substring(digitsB.length - 10);
    }
    return false;
  }

  Future<void> _markReadAndLoad({required bool initialLoad}) async {
    if (widget.isDefaultSms) {
      await widget.androidBridge.markThreadRead(widget.address);
    }
    await _loadMessages(animateScroll: !initialLoad);
  }

  List<_ThreadEntry> _buildEntries(
    List<SmsChatMessage> messages, {
    Set<String> pendingIds = const {},
  }) {
    var highest = RiskLevel.low;
    final built = <_ThreadEntry>[];
    for (final msg in messages) {
      final analysis = msg.isIncoming
          ? widget.analyzer.analyze(
              msg.body,
              source: 'sms',
              now: msg.timestamp,
            )
          : null;
      if (analysis != null) {
        if (analysis.riskLevel == RiskLevel.high) {
          highest = RiskLevel.high;
        } else if (analysis.riskLevel == RiskLevel.medium &&
            highest == RiskLevel.low) {
          highest = RiskLevel.medium;
        }
      }
      built.add(
        _ThreadEntry(
          message: msg,
          analysis: analysis,
          isPending: pendingIds.contains(msg.id),
        ),
      );
    }
    _highestRisk = highest;
    return built;
  }

  Future<void> _loadMessages({bool animateScroll = false}) async {
    final loaded =
        await widget.androidBridge.loadSmsThreadMessages(widget.address);
    if (!mounted) return;

    final now = DateTime.now();
    _recentlySent.removeWhere(
      (sent) => now.difference(sent.timestamp).inSeconds > 10,
    );

    final merged = List<SmsChatMessage>.from(loaded);
    for (final sent in _recentlySent) {
      final alreadyPresent = merged.any(
        (m) =>
            !m.isIncoming &&
            m.body.trim() == sent.body.trim() &&
            m.timestamp.difference(sent.timestamp).inSeconds.abs() <= 15,
      );
      if (!alreadyPresent) {
        merged.add(sent);
      }
    }

    final built = _buildEntries(merged);
    setState(() {
      _entries = built;
      _loading = false;
    });

    _scrollToBottom(animated: animateScroll);
  }

  void _scrollToBottom({required bool animated}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if ((_scrollController.offset - target).abs() < 1.0) return;
      final disableAnimations = MediaQuery.disableAnimationsOf(context);
      if (!animated || disableAnimations) {
        _scrollController.jumpTo(target);
      } else {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _sendReply() async {
    final text = _replyController.text.trim();
    if (text.isEmpty || _sending) return;
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();

    final optimistic = SmsChatMessage(
      id: 'pending_${DateTime.now().microsecondsSinceEpoch}',
      address: widget.address,
      body: text,
      timestamp: DateTime.now(),
      isIncoming: false,
    );

    _replyController.clear();
    setState(() {
      _sending = true;
      _replyLength = 0;
      _entries = [
        ..._entries,
        _ThreadEntry(message: optimistic, analysis: null, isPending: true),
      ];
    });
    _scrollToBottom(animated: true);

    final ok = await widget.androidBridge.sendSms(
      address: widget.address,
      body: text,
    );
    if (!mounted) return;

    if (ok) {
      _recentlySent.add(optimistic);
      setState(() {
        _sending = false;
        _entries = _entries
            .map(
              (entry) => entry.message.id == optimistic.id
                  ? _ThreadEntry(
                      message: entry.message,
                      analysis: entry.analysis,
                      isPending: false,
                    )
                  : entry,
            )
            .toList();
      });
      widget.onThreadMutated?.call();
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (mounted) {
        await _loadMessages(animateScroll: true);
      }
    } else {
      setState(() {
        _sending = false;
        _entries =
            _entries.where((e) => e.message.id != optimistic.id).toList();
      });
      if (_replyController.text.isEmpty) {
        _replyController.text = text;
        _replyController.selection = TextSelection.fromPosition(
          TextPosition(offset: text.length),
        );
      }
      final isTl = widget.settings.language == AppLanguage.taglish;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isTl
                  ? 'Hindi naipadala ang SMS. I-check ang SMS permissions o signal.'
                  : 'Could not send SMS. Make sure SMS permissions are granted.',
            ),
          ),
        );
    }
  }

  Future<void> _deleteConversation() async {
    final isTl = widget.settings.language == AppLanguage.taglish;
    final confirmed = await showConfirmModal(
      context: context,
      title: isTl ? 'Burahin ang usapang ito?' : 'Delete conversation?',
      message: isTl
          ? 'Mabubura ang lahat ng SMS mula kay $_displayName.'
          : 'All SMS messages with $_displayName will be permanently deleted.',
      confirmLabel: isTl ? 'Burahin' : 'Delete',
      cancelLabel: isTl ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    final ok = await widget.androidBridge.deleteSmsThread(widget.address);
    if (!mounted) return;
    if (ok) {
      widget.onThreadMutated?.call();
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isTl
                  ? 'Gawing Default SMS App muna ang Hinto Muna para makabura.'
                  : 'Set Hinto Muna as Default SMS App to delete conversations.',
            ),
          ),
        );
    }
  }

  Future<void> _deleteSingleMessage(_ThreadEntry entry) async {
    final isTl = widget.settings.language == AppLanguage.taglish;
    final id = entry.message.id;
    final isLocalOnly = id.startsWith('pending_');
    final deleted = isLocalOnly
        ? true
        : await widget.androidBridge.deleteSmsMessage(id);
    if (!mounted) return;

    if (deleted) {
      _recentlySent.removeWhere((m) => m.id == id);
      final remaining = _entries
          .where((e) => e.message.id != id)
          .map((e) => e.message)
          .toList();
      final pendingIds = _entries
          .where((e) => e.isPending && e.message.id != id)
          .map((e) => e.message.id)
          .toSet();
      setState(() {
        _entries = _buildEntries(remaining, pendingIds: pendingIds);
      });
      widget.onThreadMutated?.call();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(isTl ? 'Nabura ang mensahe.' : 'Message deleted.'),
          ),
        );
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isTl
                  ? 'Gawing Default SMS App muna ang Hinto Muna para makabura.'
                  : 'Set Hinto Muna as Default SMS App to delete messages.',
            ),
          ),
        );
    }
  }

  Future<void> _showMessageActions(_ThreadEntry entry) async {
    if (widget.settings.hapticsEnabled) HapticFeedback.mediumImpact();
    final palette = context.palette;
    final isTl = widget.settings.language == AppLanguage.taglish;

    final action = await showModalBottomSheet<_MessageAction>(
      context: context,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final sheetPalette = sheetCtx.palette;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: sheetPalette.lineStrong,
                      borderRadius: AppRadius.borderPill,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    entry.message.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta.copyWith(
                      color: sheetPalette.muted,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: sheetPalette.line),
                const SizedBox(height: 6),
                _SheetActionRow(
                  iconName: 'clipboard-copy',
                  label: isTl ? 'Kopyahin ang text' : 'Copy text',
                  color: sheetPalette.ink,
                  onTap: () => Navigator.of(sheetCtx).pop(_MessageAction.copy),
                ),
                _SheetActionRow(
                  iconName: 'shield-check',
                  label: isTl ? 'Suriin sa Hinto Muna' : 'Scan with Hinto Muna',
                  color: sheetPalette.brand,
                  onTap: () => Navigator.of(sheetCtx).pop(_MessageAction.scan),
                ),
                _SheetActionRow(
                  iconName: 'trash',
                  label: isTl ? 'Burahin ang mensahe' : 'Delete message',
                  color: sheetPalette.riskHigh,
                  onTap: () =>
                      Navigator.of(sheetCtx).pop(_MessageAction.delete),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || action == null) return;

    switch (action) {
      case _MessageAction.copy:
        await Clipboard.setData(ClipboardData(text: entry.message.body));
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                isTl ? 'Nakopya ang mensahe.' : 'Copied to clipboard.',
              ),
            ),
          );
      case _MessageAction.scan:
        final analysis = entry.analysis ??
            widget.analyzer.analyze(
              entry.message.body,
              source: 'sms',
              now: entry.message.timestamp,
            );
        widget.onInspectAnalysis(analysis);
      case _MessageAction.delete:
        await _deleteSingleMessage(entry);
    }
  }

  @override
  void dispose() {
    _liveSub?.cancel();
    _replyController.removeListener(_onReplyChanged);
    _replyController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isTl = widget.settings.language == AppLanguage.taglish;
    final hasFlagged = _highestRisk != RiskLevel.low;
    final headerRiskPalette =
        hasFlagged ? RiskPalette.of(_highestRisk, palette) : null;

    return Scaffold(
      backgroundColor: palette.canvas,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(
              palette: palette,
              isTaglish: isTl,
              headerRiskPalette: headerRiskPalette,
            ),
            Expanded(
              child: _loading
                  ? Center(
                      child: CircularProgressIndicator(color: palette.brand),
                    )
                  : _entries.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              isTl
                                  ? 'Wala pang mensahe dito.'
                                  : 'No messages yet.',
                              style: AppTypography.bodyMuted.copyWith(
                                color: palette.muted,
                              ),
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                          itemCount: _entries.length,
                          itemBuilder: (context, index) {
                            final entry = _entries[index];
                            final prev = index > 0 ? _entries[index - 1] : null;
                            final showDateDivider = prev == null ||
                                !_isSameCalendarDay(
                                  prev.message.timestamp,
                                  entry.message.timestamp,
                                );
                            final next = index + 1 < _entries.length
                                ? _entries[index + 1]
                                : null;
                            final isGroupedWithNext = next != null &&
                                next.message.isIncoming ==
                                    entry.message.isIncoming &&
                                _isSameCalendarDay(
                                  entry.message.timestamp,
                                  next.message.timestamp,
                                ) &&
                                next.message.timestamp
                                        .difference(entry.message.timestamp)
                                        .inMinutes
                                        .abs() <=
                                    2;

                            return Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 640),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (showDateDivider)
                                      _DateSectionPill(
                                        label: _formatDateSection(
                                          entry.message.timestamp,
                                          isTaglish: isTl,
                                        ),
                                      ),
                                    _SmsBubble(
                                      entry: entry,
                                      isTaglish: isTl,
                                      bottomSpacing:
                                          isGroupedWithNext ? 8 : 14,
                                      onInspect: entry.analysis == null
                                          ? null
                                          : () => widget
                                              .onInspectAnalysis(entry.analysis!),
                                      onLongPress: () =>
                                          _showMessageActions(entry),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
            _buildComposer(palette: palette, isTaglish: isTl),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader({
    required AppPalette palette,
    required bool isTaglish,
    required RiskPalette? headerRiskPalette,
  }) {
    final hasContactName = _trimmedContactName != null;
    final String subtitle;
    final Color subtitleColor;

    if (hasContactName) {
      subtitle = widget.address;
      subtitleColor = palette.muted;
    } else if (headerRiskPalette != null) {
      subtitle = _highestRisk == RiskLevel.high
          ? (isTaglish ? 'May babala ng scam' : 'Scam warning')
          : (isTaglish ? 'Kahina-hinalang mensahe' : 'Suspicious');
      subtitleColor = headerRiskPalette.accent;
    } else {
      subtitle = 'SMS';
      subtitleColor = palette.muted;
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(6, 8, 12, 8),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.line)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Row(
            children: [
              SpringButton(
                onPressed: () => Navigator.of(context).maybePop(),
                borderRadius: AppRadius.borderPill,
                semanticLabel: isTaglish ? 'Bumalik' : 'Back',
                haptic: widget.settings.hapticsEnabled,
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Center(
                    child: PixelIcon(
                      'arrow-right',
                      size: 20,
                      flipX: true,
                      color: palette.ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              _ThreadAvatar(
                label: _displayName,
                riskPalette: headerRiskPalette,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.title.copyWith(
                        fontSize: 16,
                        color: palette.ink,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.meta.copyWith(
                        fontSize: 12,
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              SpringButton(
                onPressed: () =>
                    widget.androidBridge.openDialer(widget.address),
                borderRadius: AppRadius.borderPill,
                semanticLabel: isTaglish ? 'Tawagan' : 'Call',
                haptic: widget.settings.hapticsEnabled,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: palette.tint,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: PixelIcon(
                    'phone-call',
                    size: 17,
                    color: palette.ink,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SpringButton(
                onPressed: _deleteConversation,
                borderRadius: AppRadius.borderPill,
                semanticLabel:
                    isTaglish ? 'Burahin ang usapan' : 'Delete conversation',
                haptic: widget.settings.hapticsEnabled,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: palette.tint,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: PixelIcon(
                    'trash',
                    size: 17,
                    color: palette.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildComposer({
    required AppPalette palette,
    required bool isTaglish,
  }) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final canSend = _hasDraft && !_sending;
    final showCounter = _replyLength > 120;
    final isMultipart = _replyLength > 160;
    final sendIconColor = canSend || _sending
        ? (palette.isDark ? palette.canvas : palette.surface)
        : palette.disabledInk;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showCounter)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6, right: 4),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isMultipart
                            ? palette.riskMediumTint
                            : palette.tint,
                        borderRadius: AppRadius.borderPill,
                        border: isMultipart
                            ? Border.all(color: palette.riskMediumBorder)
                            : null,
                      ),
                      child: Text(
                        _formatSmsCounter(_replyLength),
                        style: AppTypography.monoSmall.copyWith(
                          color: isMultipart
                              ? palette.riskMedium
                              : palette.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _replyController,
                      minLines: 1,
                      maxLines: 5,
                      keyboardType: TextInputType.multiline,
                      textCapitalization: TextCapitalization.sentences,
                      style: AppTypography.body.copyWith(
                        fontSize: 15,
                        color: palette.ink,
                      ),
                      decoration: InputDecoration(
                        hintText: isTaglish ? 'Mensahe' : 'Text message',
                        hintStyle: AppTypography.bodyMuted.copyWith(
                          fontSize: 15,
                          color: palette.muted,
                        ),
                        filled: true,
                        fillColor: palette.canvas,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(
                            color: palette.line,
                            width: palette.cardBorderWidth,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(
                            color: palette.line,
                            width: palette.cardBorderWidth,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(
                            color: palette.brand,
                            width: 1.6,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SpringButton(
                    onPressed: canSend ? _sendReply : null,
                    enabled: canSend,
                    borderRadius: AppRadius.borderPill,
                    semanticLabel:
                        isTaglish ? 'Ipadala ang SMS' : 'Send SMS',
                    haptic: widget.settings.hapticsEnabled,
                    child: AnimatedContainer(
                      duration: disableAnimations
                          ? Duration.zero
                          : AppDurations.selection,
                      curve: Curves.easeOutCubic,
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: (canSend || _sending)
                            ? palette.brand
                            : palette.disabledFill,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: _sending
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: sendIconColor,
                              ),
                            )
                          : PixelIcon(
                              'arrow-right',
                              size: 20,
                              color: sendIconColor,
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static bool _isSameCalendarDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static String _formatDateSection(DateTime dt, {required bool isTaglish}) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(dt.year, dt.month, dt.day);
    final diffDays = today.difference(date).inDays;

    if (diffDays == 0) return isTaglish ? 'Ngayon' : 'Today';
    if (diffDays == 1) return isTaglish ? 'Kahapon' : 'Yesterday';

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
    final month = months[dt.month - 1];
    if (dt.year == now.year) return '$month ${dt.day}';
    return '$month ${dt.day}, ${dt.year}';
  }

  static String _formatSmsCounter(int length) {
    if (length <= 160) return '$length/160 · 1 SMS';
    final segments = (length / 153).ceil();
    return '$length · $segments SMS';
  }
}

enum _MessageAction { copy, scan, delete }

class _ThreadAvatar extends StatelessWidget {
  const _ThreadAvatar({
    required this.label,
    required this.riskPalette,
  });

  final String label;
  final RiskPalette? riskPalette;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (riskPalette != null) {
      return Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: riskPalette!.tint,
          shape: BoxShape.circle,
          border: Border.all(color: riskPalette!.border, width: 1),
        ),
        alignment: Alignment.center,
        child: PixelIcon(
          riskPalette!.iconName,
          size: 18,
          color: riskPalette!.accent,
        ),
      );
    }

    final tone = _avatarToneFor(label, palette);
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: tone.fill,
        shape: BoxShape.circle,
        border: palette.showDefaultCardBorder
            ? Border.all(color: palette.line, width: 1)
            : null,
      ),
      alignment: Alignment.center,
      child: Text(
        _initialsFor(label),
        style: AppTypography.label.copyWith(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: tone.ink,
        ),
      ),
    );
  }

  static String _initialsFor(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '#';
    final words = trimmed
        .split(RegExp(r'\s+'))
        .where((w) => RegExp(r'[a-zA-Z]').hasMatch(w))
        .toList();
    if (words.length >= 2) {
      return '${words[0][0]}${words[1][0]}'.toUpperCase();
    }
    final letters = trimmed.replaceAll(RegExp(r'[^a-zA-Z]'), '');
    if (letters.length >= 2) return letters.substring(0, 2).toUpperCase();
    if (letters.length == 1) return letters.toUpperCase();
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length >= 2) return digits.substring(digits.length - 2);
    return trimmed[0].toUpperCase();
  }

  static ({Color fill, Color ink}) _avatarToneFor(
    String seed,
    AppPalette palette,
  ) {
    if (palette.id == AppThemeId.araw) {
      return (fill: palette.brandTint, ink: palette.brandDark);
    }

    final lightTones = const [
      (fill: Color(0xFFE4F2EE), ink: Color(0xFF0A5C4B)),
      (fill: Color(0xFFE8ECF7), ink: Color(0xFF2E447A)),
      (fill: Color(0xFFF8EAE4), ink: Color(0xFF8E3B20)),
      (fill: Color(0xFFF3EFE0), ink: Color(0xFF6B5314)),
      (fill: Color(0xFFEDE8F5), ink: Color(0xFF52397A)),
    ];
    final darkTones = const [
      (fill: Color(0xFF17352D), ink: Color(0xFF7BEBD0)),
      (fill: Color(0xFF1D283E), ink: Color(0xFF9BB8F3)),
      (fill: Color(0xFF3A221A), ink: Color(0xFFF3A78E)),
      (fill: Color(0xFF352C17), ink: Color(0xFFEBD08A)),
      (fill: Color(0xFF2A203A), ink: Color(0xFFCBB2F2)),
    ];

    final hash = seed.codeUnits.fold<int>(0, (acc, c) => (acc * 31 + c) & 0x7fffffff);
    final list = palette.isDark ? darkTones : lightTones;
    return list[hash % list.length];
  }
}

class _DateSectionPill extends StatelessWidget {
  const _DateSectionPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 14),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: palette.tint,
            borderRadius: AppRadius.borderPill,
            border: palette.showDefaultCardBorder
                ? Border.all(color: palette.line)
                : null,
          ),
          child: Text(
            label,
            style: AppTypography.meta.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: palette.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _SmsBubble extends StatelessWidget {
  const _SmsBubble({
    required this.entry,
    required this.isTaglish,
    required this.bottomSpacing,
    required this.onLongPress,
    this.onInspect,
  });

  final _ThreadEntry entry;
  final bool isTaglish;
  final double bottomSpacing;
  final VoidCallback onLongPress;
  final VoidCallback? onInspect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final message = entry.message;
    final analysis = entry.analysis;
    final isIncoming = message.isIncoming;
    final flagged =
        isIncoming && analysis != null && analysis.riskLevel != RiskLevel.low;
    final riskPalette =
        flagged ? RiskPalette.of(analysis.riskLevel, palette) : null;

    final maxBubbleWidth =
        (MediaQuery.sizeOf(context).width * 0.80).clamp(180.0, 440.0);
    final bubbleRadius = BorderRadius.only(
      topLeft: const Radius.circular(20),
      topRight: const Radius.circular(20),
      bottomLeft: Radius.circular(isIncoming ? 5 : 20),
      bottomRight: Radius.circular(isIncoming ? 20 : 5),
    );

    final outgoingInk = palette.isDark ? palette.canvas : palette.surface;
    final timeText = _formatTime(message.timestamp);
    final metaLabel = isIncoming
        ? timeText
        : '$timeText · ${entry.isPending ? (isTaglish ? 'Ipinapadala...' : 'Sending...') : 'SMS'}';

    return Padding(
      padding: EdgeInsets.only(bottom: bottomSpacing),
      child: Align(
        alignment: isIncoming ? Alignment.centerLeft : Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxBubbleWidth),
          child: Column(
            crossAxisAlignment:
                isIncoming ? CrossAxisAlignment.start : CrossAxisAlignment.end,
            children: [
              if (!isIncoming)
                Container(
                  decoration: BoxDecoration(
                    color: palette.brand,
                    borderRadius: bubbleRadius,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      onLongPress: onLongPress,
                      borderRadius: bubbleRadius,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Text(
                          message.body,
                          style: AppTypography.body.copyWith(
                            fontSize: 15,
                            height: 1.42,
                            color: outgoingInk,
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else if (!flagged)
                Container(
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: bubbleRadius,
                    border: palette.showDefaultCardBorder
                        ? Border.all(
                            color: palette.line,
                            width: palette.cardBorderWidth,
                          )
                        : null,
                    boxShadow: palette.cardShadows,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      onLongPress: onLongPress,
                      borderRadius: bubbleRadius,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Text(
                          message.body,
                          style: AppTypography.body.copyWith(
                            fontSize: 15,
                            height: 1.42,
                            color: palette.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: riskPalette!.tint,
                    borderRadius: bubbleRadius,
                    border: Border.all(
                      color: riskPalette.border,
                      width: 1.25,
                    ),
                    boxShadow: palette.cardShadows,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        color: riskPalette.accent.withValues(
                          alpha: palette.isDark ? 0.22 : 0.13,
                        ),
                        child: Row(
                          children: [
                            PixelIcon(
                              riskPalette.iconName,
                              size: 14,
                              color: riskPalette.accent,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${analysis.riskLevel == RiskLevel.high ? (isTaglish ? 'MATAAS ANG SCAM RISK' : 'HIGH SCAM RISK') : (isTaglish ? 'KAHINA-HINALA' : 'SUSPICIOUS')} · ${analysis.score}/100',
                                style: AppTypography.monoSmall.copyWith(
                                  color: riskPalette.accent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          onLongPress: onLongPress,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            child: Text(
                              message.body,
                              style: AppTypography.body.copyWith(
                                fontSize: 15,
                                height: 1.42,
                                color: palette.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (onInspect != null)
                        Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            onTap: onInspect,
                            onLongPress: onLongPress,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                border: Border(
                                  top: BorderSide(color: riskPalette.border),
                                ),
                              ),
                              child: Row(
                                children: [
                                  PixelIcon(
                                    'shield-alert',
                                    size: 14,
                                    color: riskPalette.accent,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      isTaglish
                                          ? 'Suriin ang Red Flags at Link X-Ray →'
                                          : 'Inspect Red Flags & Link X-Ray →',
                                      style: AppTypography.label.copyWith(
                                        fontSize: 12.5,
                                        color: riskPalette.accent,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  metaLabel,
                  style: AppTypography.meta.copyWith(
                    fontSize: 11,
                    color: palette.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatTime(DateTime dt) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $ampm';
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
        onTap: onTap,
        borderRadius: AppRadius.borderMd,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Row(
              children: [
                PixelIcon(iconName, size: 19, color: color),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: AppTypography.label.copyWith(
                      fontSize: 15,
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
